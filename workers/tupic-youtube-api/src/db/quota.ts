import { ApiError } from '../errors';
import { dayKeyInTimezone, nowIso } from '../time';

/** playlistItems.list / videos.list cost 1 unit each (YouTube Data API v3). */
export const YT_LIST_COST = 1;

export async function reserveYoutubeQuota(params: {
  db: D1Database;
  units: number;
  softLimit: number;
  quotaTimezone: string;
  now?: Date;
}): Promise<{ dayKey: string; reserved: number }> {
  if (params.units <= 0) {
    return {
      dayKey: dayKeyInTimezone(params.now ?? new Date(), params.quotaTimezone),
      reserved: 0,
    };
  }

  const now = params.now ?? new Date();
  const dayKey = dayKeyInTimezone(now, params.quotaTimezone);
  const ts = nowIso(now);

  try {
    await params.db
      .prepare(
        `INSERT INTO youtube_daily_quota (day_key, used_units, reserved_units, updated_at)
         VALUES (?, 0, 0, ?)
         ON CONFLICT(day_key) DO NOTHING`,
      )
      .bind(dayKey, ts)
      .run();

    const updated = await params.db
      .prepare(
        `UPDATE youtube_daily_quota
         SET reserved_units = reserved_units + ?,
             updated_at = ?
         WHERE day_key = ?
           AND (used_units + reserved_units + ?) <= ?`,
      )
      .bind(params.units, ts, dayKey, params.units, params.softLimit)
      .run();

    if ((updated.meta?.changes ?? 0) === 0) {
      throw new ApiError(
        503,
        'quota_exhausted',
        'Daily YouTube API soft quota exhausted',
        { dayKey, softLimit: params.softLimit },
      );
    }

    return { dayKey, reserved: params.units };
  } catch (err) {
    if (err instanceof ApiError) throw err;
    throw new ApiError(
      503,
      'quota_exhausted',
      'Unable to verify YouTube quota; blocking external API call',
    );
  }
}

/**
 * Commit reserved units into used. On failure after a possible YouTube call,
 * still commit (actual spend may have occurred).
 */
export async function commitYoutubeQuota(params: {
  db: D1Database;
  dayKey: string;
  units: number;
  now?: Date;
}): Promise<void> {
  if (params.units <= 0) return;
  const ts = nowIso(params.now);
  await params.db
    .prepare(
      `UPDATE youtube_daily_quota
       SET used_units = used_units + ?,
           reserved_units = MAX(reserved_units - ?, 0),
           updated_at = ?
       WHERE day_key = ?`,
    )
    .bind(params.units, params.units, ts, params.dayKey)
    .run();
}

/** Release reservation when we never attempted the external call. */
export async function releaseYoutubeQuota(params: {
  db: D1Database;
  dayKey: string;
  units: number;
  now?: Date;
}): Promise<void> {
  if (params.units <= 0) return;
  const ts = nowIso(params.now);
  await params.db
    .prepare(
      `UPDATE youtube_daily_quota
       SET reserved_units = MAX(reserved_units - ?, 0),
           updated_at = ?
       WHERE day_key = ?`,
    )
    .bind(params.units, ts, params.dayKey)
    .run();
}

export function estimatePlaylistFetchUnits(maxVideos: number): number {
  const pages = Math.max(1, Math.ceil(maxVideos / 50));
  return pages * YT_LIST_COST + pages * YT_LIST_COST;
}
