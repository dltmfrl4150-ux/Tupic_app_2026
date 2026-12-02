import { describe, expect, it } from 'vitest';
import {
  commitMonthlyImport,
  getEntitlementSnapshot,
  releaseMonthlyImport,
  reserveMonthlyImport,
} from '../src/db/entitlements';
import { ApiError } from '../src/errors';
import { asD1, MemoryD1 } from './helpers/memory_d1';

describe('entitlements + monthly usage', () => {
  it('defaults new users to FREE', async () => {
    const db = new MemoryD1();
    const snap = await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });
    expect(snap.plan).toBe('FREE');
    expect(snap.playlistImportsRemaining).toBe(2);
    expect(snap.monthKey).toBe('2026-03');
  });

  it('blocks concurrent reserves beyond FREE monthly limit', async () => {
    const db = new MemoryD1();
    await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });

    await reserveMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      plan: 'FREE',
      playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1',
      idempotencyKey: 'k1',
    });
    await reserveMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      plan: 'FREE',
      playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa2',
      idempotencyKey: 'k2',
    });

    await expect(
      reserveMonthlyImport({
        db: asD1(db),
        uid: 'user-a',
        monthKey: '2026-03',
        plan: 'FREE',
        playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa3',
        idempotencyKey: 'k3',
      }),
    ).rejects.toBeInstanceOf(ApiError);
  });

  it('does not double-charge on idempotent retry', async () => {
    const db = new MemoryD1();
    await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });

    const first = await reserveMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      plan: 'FREE',
      playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1',
      idempotencyKey: 'same-key',
    });
    expect(first.reused).toBe(false);

    const second = await reserveMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      plan: 'FREE',
      playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1',
      idempotencyKey: 'same-key',
    });
    expect(second.reused).toBe(true);

    const usage = db.monthlyUsage.get('user-a|2026-03');
    expect(usage?.reserved_imports).toBe(1);
  });

  it('returns usage on failure release', async () => {
    const db = new MemoryD1();
    await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });

    await reserveMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      plan: 'FREE',
      playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1',
      idempotencyKey: 'fail-key',
    });

    await releaseMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      idempotencyKey: 'fail-key',
    });

    const snap = await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });
    expect(snap.playlistImportsUsed).toBe(0);
    expect(snap.playlistImportsReserved).toBe(0);
    expect(snap.playlistImportsRemaining).toBe(2);
  });

  it('rejects same Idempotency-Key for a different playlist', async () => {
    const db = new MemoryD1();
    await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });
    await reserveMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      plan: 'FREE',
      playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1',
      idempotencyKey: 'shared-key',
    });
    await expect(
      reserveMonthlyImport({
        db: asD1(db),
        uid: 'user-a',
        monthKey: '2026-03',
        plan: 'FREE',
        playlistId: 'PLbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb2',
        idempotencyKey: 'shared-key',
      }),
    ).rejects.toMatchObject({ status: 409, code: 'conflict' });
  });

  it('commits successful import', async () => {
    const db = new MemoryD1();
    await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });
    await reserveMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      plan: 'FREE',
      playlistId: 'PLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1',
      idempotencyKey: 'ok-key',
    });
    await commitMonthlyImport({
      db: asD1(db),
      uid: 'user-a',
      monthKey: '2026-03',
      idempotencyKey: 'ok-key',
    });
    const snap = await getEntitlementSnapshot({
      db: asD1(db),
      uid: 'user-a',
      usageTimezone: 'Asia/Seoul',
      now: new Date('2026-03-15T12:00:00Z'),
    });
    expect(snap.playlistImportsUsed).toBe(1);
    expect(snap.playlistImportsRemaining).toBe(1);
  });
});
