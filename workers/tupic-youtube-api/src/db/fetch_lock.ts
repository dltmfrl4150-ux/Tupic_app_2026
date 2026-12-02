import { ApiError } from '../errors';

/**
 * Best-effort cross-isolate lock via D1. Not perfect under extreme races,
 * but stronger than KV TTL or in-process Promise maps alone.
 */
export async function acquireFetchLock(params: {
  db: D1Database;
  lockKey: string;
  owner: string;
  ttlMs: number;
  now?: Date;
}): Promise<boolean> {
  const now = params.now ?? new Date();
  const expiresAt = now.getTime() + params.ttlMs;

  await params.db
    .prepare(`DELETE FROM fetch_locks WHERE expires_at < ?`)
    .bind(now.getTime())
    .run();

  try {
    await params.db
      .prepare(
        `INSERT INTO fetch_locks (lock_key, owner, expires_at) VALUES (?, ?, ?)`,
      )
      .bind(params.lockKey, params.owner, expiresAt)
      .run();
    return true;
  } catch {
    const row = await params.db
      .prepare(`SELECT owner, expires_at FROM fetch_locks WHERE lock_key = ?`)
      .bind(params.lockKey)
      .first<{ owner: string; expires_at: number }>();

    if (row && row.expires_at < now.getTime()) {
      await params.db
        .prepare(`DELETE FROM fetch_locks WHERE lock_key = ?`)
        .bind(params.lockKey)
        .run();
      try {
        await params.db
          .prepare(
            `INSERT INTO fetch_locks (lock_key, owner, expires_at) VALUES (?, ?, ?)`,
          )
          .bind(params.lockKey, params.owner, expiresAt)
          .run();
        return true;
      } catch {
        return false;
      }
    }
    return false;
  }
}

export async function releaseFetchLock(params: {
  db: D1Database;
  lockKey: string;
  owner: string;
}): Promise<void> {
  await params.db
    .prepare(`DELETE FROM fetch_locks WHERE lock_key = ? AND owner = ?`)
    .bind(params.lockKey, params.owner)
    .run();
}

export function throwBusy(): never {
  throw new ApiError(
    409,
    'conflict',
    'Playlist fetch already in progress; retry shortly',
  );
}
