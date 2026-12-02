import { getPlanLimits, isPlanId, type PlanId, type PlanLimits } from '../config/plans';
import { ApiError } from '../errors';
import { monthKeyInTimezone, nowIso } from '../time';

export interface EntitlementSnapshot {
  uid: string;
  plan: PlanId;
  limits: PlanLimits;
  monthKey: string;
  playlistImportsUsed: number;
  playlistImportsReserved: number;
  playlistImportsRemaining: number;
  usageTimezone: string;
}

const STALE_RESERVATION_MS = 15 * 60 * 1000;

export async function getOrCreateEntitlement(
  db: D1Database,
  uid: string,
): Promise<PlanId> {
  const row = await db
    .prepare('SELECT plan FROM entitlements WHERE uid = ?')
    .bind(uid)
    .first<{ plan: string }>();
  if (row && isPlanId(row.plan)) return row.plan;

  const ts = nowIso();
  await db
    .prepare(
      `INSERT INTO entitlements (uid, plan, updated_at)
       VALUES (?, 'FREE', ?)
       ON CONFLICT(uid) DO NOTHING`,
    )
    .bind(uid, ts)
    .run();

  const again = await db
    .prepare('SELECT plan FROM entitlements WHERE uid = ?')
    .bind(uid)
    .first<{ plan: string }>();
  if (again && isPlanId(again.plan)) return again.plan;
  return 'FREE';
}

export async function getEntitlementSnapshot(params: {
  db: D1Database;
  uid: string;
  usageTimezone: string;
  now?: Date;
}): Promise<EntitlementSnapshot> {
  const now = params.now ?? new Date();
  const monthKey = monthKeyInTimezone(now, params.usageTimezone);
  const plan = await getOrCreateEntitlement(params.db, params.uid);
  const limits = getPlanLimits(plan);

  await recoverStaleReservations(params.db, params.uid, monthKey, now);

  const usage = await params.db
    .prepare(
      `SELECT playlist_imports, reserved_imports
       FROM monthly_usage WHERE uid = ? AND month_key = ?`,
    )
    .bind(params.uid, monthKey)
    .first<{ playlist_imports: number; reserved_imports: number }>();

  const used = usage?.playlist_imports ?? 0;
  const reserved = usage?.reserved_imports ?? 0;
  const remaining = Math.max(0, limits.playlistImportsPerMonth - used - reserved);

  return {
    uid: params.uid,
    plan,
    limits,
    monthKey,
    playlistImportsUsed: used,
    playlistImportsReserved: reserved,
    playlistImportsRemaining: remaining,
    usageTimezone: params.usageTimezone,
  };
}

/**
 * Reserve one monthly playlist import atomically.
 * Idempotent on idempotencyKey: reuses prior reserved/committed outcome.
 */
export async function reserveMonthlyImport(params: {
  db: D1Database;
  uid: string;
  monthKey: string;
  plan: PlanId;
  playlistId: string;
  idempotencyKey: string;
  now?: Date;
}): Promise<{ reused: boolean; status: 'reserved' | 'committed' }> {
  const now = params.now ?? new Date();
  const ts = nowIso(now);
  const limit = getPlanLimits(params.plan).playlistImportsPerMonth;

  await recoverStaleReservations(params.db, params.uid, params.monthKey, now);

  const existing = await params.db
    .prepare(
      `SELECT status, playlist_id FROM import_reservations WHERE idempotency_key = ?`,
    )
    .bind(params.idempotencyKey)
    .first<{ status: string; playlist_id: string }>();

  if (existing) {
    if (existing.playlist_id !== params.playlistId) {
      throw new ApiError(
        409,
        'conflict',
        'Idempotency-Key already used for a different playlist',
        { idempotencyKey: params.idempotencyKey },
      );
    }
    if (existing.status === 'committed') {
      return { reused: true, status: 'committed' };
    }
    if (existing.status === 'reserved') {
      return { reused: true, status: 'reserved' };
    }
    if (existing.status === 'released') {
      await params.db
        .prepare(`DELETE FROM import_reservations WHERE idempotency_key = ?`)
        .bind(params.idempotencyKey)
        .run();
    }
  }

  await params.db
    .prepare(
      `INSERT INTO monthly_usage (uid, month_key, playlist_imports, reserved_imports, updated_at)
       VALUES (?, ?, 0, 0, ?)
       ON CONFLICT(uid, month_key) DO NOTHING`,
    )
    .bind(params.uid, params.monthKey, ts)
    .run();

  const updated = await params.db
    .prepare(
      `UPDATE monthly_usage
       SET reserved_imports = reserved_imports + 1,
           updated_at = ?
       WHERE uid = ? AND month_key = ?
         AND (playlist_imports + reserved_imports) < ?`,
    )
    .bind(ts, params.uid, params.monthKey, limit)
    .run();

  if ((updated.meta?.changes ?? 0) === 0) {
    throw new ApiError(429, 'plan_limit_exceeded', 'Monthly playlist import limit reached', {
      plan: params.plan,
      limit,
    });
  }

  try {
    await params.db
      .prepare(
        `INSERT INTO import_reservations
         (idempotency_key, uid, month_key, playlist_id, status, created_at, updated_at)
         VALUES (?, ?, ?, ?, 'reserved', ?, ?)`,
      )
      .bind(
        params.idempotencyKey,
        params.uid,
        params.monthKey,
        params.playlistId,
        ts,
        ts,
      )
      .run();
  } catch (err) {
    await params.db
      .prepare(
        `UPDATE monthly_usage
         SET reserved_imports = MAX(reserved_imports - 1, 0), updated_at = ?
         WHERE uid = ? AND month_key = ?`,
      )
      .bind(ts, params.uid, params.monthKey)
      .run();
    const again = await params.db
      .prepare(`SELECT status FROM import_reservations WHERE idempotency_key = ?`)
      .bind(params.idempotencyKey)
      .first<{ status: string }>();
    if (again?.status === 'committed') return { reused: true, status: 'committed' };
    if (again?.status === 'reserved') return { reused: true, status: 'reserved' };
    throw err;
  }

  return { reused: false, status: 'reserved' };
}

export async function commitMonthlyImport(params: {
  db: D1Database;
  uid: string;
  monthKey: string;
  idempotencyKey: string;
  now?: Date;
}): Promise<void> {
  const ts = nowIso(params.now);
  const row = await params.db
    .prepare(`SELECT status FROM import_reservations WHERE idempotency_key = ?`)
    .bind(params.idempotencyKey)
    .first<{ status: string }>();

  if (!row || row.status === 'committed') return;
  if (row.status === 'released') return;

  await params.db.batch([
    params.db
      .prepare(
        `UPDATE monthly_usage
         SET playlist_imports = playlist_imports + 1,
             reserved_imports = MAX(reserved_imports - 1, 0),
             updated_at = ?
         WHERE uid = ? AND month_key = ?`,
      )
      .bind(ts, params.uid, params.monthKey),
    params.db
      .prepare(
        `UPDATE import_reservations
         SET status = 'committed', updated_at = ?
         WHERE idempotency_key = ? AND status = 'reserved'`,
      )
      .bind(ts, params.idempotencyKey),
  ]);
}

export async function releaseMonthlyImport(params: {
  db: D1Database;
  uid: string;
  monthKey: string;
  idempotencyKey: string;
  now?: Date;
}): Promise<void> {
  const ts = nowIso(params.now);
  const row = await params.db
    .prepare(`SELECT status FROM import_reservations WHERE idempotency_key = ?`)
    .bind(params.idempotencyKey)
    .first<{ status: string }>();

  if (!row || row.status !== 'reserved') return;

  await params.db.batch([
    params.db
      .prepare(
        `UPDATE monthly_usage
         SET reserved_imports = MAX(reserved_imports - 1, 0),
             updated_at = ?
         WHERE uid = ? AND month_key = ?`,
      )
      .bind(ts, params.uid, params.monthKey),
    params.db
      .prepare(
        `UPDATE import_reservations
         SET status = 'released', updated_at = ?
         WHERE idempotency_key = ? AND status = 'reserved'`,
      )
      .bind(ts, params.idempotencyKey),
  ]);
}

async function recoverStaleReservations(
  db: D1Database,
  uid: string,
  monthKey: string,
  now: Date,
): Promise<void> {
  const cutoff = new Date(now.getTime() - STALE_RESERVATION_MS).toISOString();
  const stale = await db
    .prepare(
      `SELECT idempotency_key FROM import_reservations
       WHERE uid = ? AND month_key = ? AND status = 'reserved' AND created_at < ?`,
    )
    .bind(uid, monthKey, cutoff)
    .all<{ idempotency_key: string }>();

  for (const row of stale.results ?? []) {
    await releaseMonthlyImport({
      db,
      uid,
      monthKey,
      idempotencyKey: row.idempotency_key,
      now,
    });
  }
}
