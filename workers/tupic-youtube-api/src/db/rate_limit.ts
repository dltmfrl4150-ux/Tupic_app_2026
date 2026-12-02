import { ApiError } from '../errors';
import { minuteWindowKey } from '../time';

export async function assertRateLimit(params: {
  db: D1Database;
  uid: string;
  limitPerMinute: number;
  now?: Date;
}): Promise<void> {
  const now = params.now ?? new Date();
  const windowKey = minuteWindowKey(now);

  await params.db
    .prepare(
      `INSERT INTO rate_limits (uid, window_key, count)
       VALUES (?, ?, 0)
       ON CONFLICT(uid, window_key) DO NOTHING`,
    )
    .bind(params.uid, windowKey)
    .run();

  const updated = await params.db
    .prepare(
      `UPDATE rate_limits
       SET count = count + 1
       WHERE uid = ? AND window_key = ? AND count < ?`,
    )
    .bind(params.uid, windowKey, params.limitPerMinute)
    .run();

  if ((updated.meta?.changes ?? 0) === 0) {
    throw new ApiError(429, 'rate_limited', 'Too many requests', {
      windowKey,
      limit: params.limitPerMinute,
    });
  }

  try {
    const old = new Date(now.getTime() - 5 * 60 * 1000).toISOString().slice(0, 16);
    await params.db
      .prepare(`DELETE FROM rate_limits WHERE window_key < ?`)
      .bind(old)
      .run();
  } catch {
    // ignore prune failures
  }
}
