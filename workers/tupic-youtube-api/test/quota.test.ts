import { describe, expect, it } from 'vitest';
import {
  estimatePlaylistFetchUnits,
  releaseYoutubeQuota,
  reserveYoutubeQuota,
} from '../src/db/quota';
import { ApiError } from '../src/errors';
import { asD1, MemoryD1 } from './helpers/memory_d1';

describe('youtube daily quota', () => {
  it('blocks when soft limit would be exceeded', async () => {
    const db = new MemoryD1();
    await reserveYoutubeQuota({
      db: asD1(db),
      units: 7990,
      softLimit: 8000,
      quotaTimezone: 'America/Los_Angeles',
      now: new Date('2026-03-15T20:00:00Z'),
    });

    await expect(
      reserveYoutubeQuota({
        db: asD1(db),
        units: 20,
        softLimit: 8000,
        quotaTimezone: 'America/Los_Angeles',
        now: new Date('2026-03-15T20:00:00Z'),
      }),
    ).rejects.toMatchObject({ code: 'quota_exhausted' });
  });

  it('releases unused reservation when call never starts', async () => {
    const db = new MemoryD1();
    const { dayKey, reserved } = await reserveYoutubeQuota({
      db: asD1(db),
      units: 10,
      softLimit: 8000,
      quotaTimezone: 'America/Los_Angeles',
      now: new Date('2026-03-15T20:00:00Z'),
    });
    await releaseYoutubeQuota({ db: asD1(db), dayKey, units: reserved });
    const row = db.youtubeDailyQuota.get(dayKey);
    expect(row?.reserved_units).toBe(0);
    expect(row?.used_units).toBe(0);
  });

  it('estimates units without using KV counters', () => {
    expect(estimatePlaylistFetchUnits(50)).toBe(2);
    expect(estimatePlaylistFetchUnits(51)).toBe(4);
  });

  it('surfaces ApiError on exhaustion', async () => {
    const db = new MemoryD1();
    await reserveYoutubeQuota({
      db: asD1(db),
      units: 8000,
      softLimit: 8000,
      quotaTimezone: 'America/Los_Angeles',
      now: new Date('2026-03-15T20:00:00Z'),
    });
    try {
      await reserveYoutubeQuota({
        db: asD1(db),
        units: 1,
        softLimit: 8000,
        quotaTimezone: 'America/Los_Angeles',
        now: new Date('2026-03-15T20:00:00Z'),
      });
      expect.fail('should throw');
    } catch (e) {
      expect(e).toBeInstanceOf(ApiError);
    }
  });
});
