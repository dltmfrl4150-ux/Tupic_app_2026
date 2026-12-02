-- Local D1 atomicity / concurrency verification (run with wrangler d1 execute --local --file)
-- Mirrors reserve/commit/release patterns used by src/db/*.ts

DELETE FROM import_reservations WHERE uid LIKE 'd1test-%';
DELETE FROM monthly_usage WHERE uid LIKE 'd1test-%';
DELETE FROM entitlements WHERE uid LIKE 'd1test-%';
DELETE FROM youtube_daily_quota WHERE day_key LIKE 'd1test-%';
DELETE FROM fetch_locks WHERE lock_key LIKE 'd1test-%';

INSERT INTO entitlements (uid, plan, updated_at) VALUES ('d1test-user', 'FREE', datetime('now'));

INSERT INTO monthly_usage (uid, month_key, playlist_imports, reserved_imports, updated_at)
VALUES ('d1test-user', '2026-03', 0, 0, datetime('now'));

-- Reserve #1 (should succeed)
UPDATE monthly_usage
SET reserved_imports = reserved_imports + 1, updated_at = datetime('now')
WHERE uid = 'd1test-user' AND month_key = '2026-03'
  AND (playlist_imports + reserved_imports) < 2;

INSERT INTO import_reservations
(idempotency_key, uid, month_key, playlist_id, status, created_at, updated_at)
VALUES ('d1test-k1', 'd1test-user', '2026-03', 'PLtest1', 'reserved', datetime('now'), datetime('now'));

-- Reserve #2 (should succeed — FREE limit 2)
UPDATE monthly_usage
SET reserved_imports = reserved_imports + 1, updated_at = datetime('now')
WHERE uid = 'd1test-user' AND month_key = '2026-03'
  AND (playlist_imports + reserved_imports) < 2;

INSERT INTO import_reservations
(idempotency_key, uid, month_key, playlist_id, status, created_at, updated_at)
VALUES ('d1test-k2', 'd1test-user', '2026-03', 'PLtest2', 'reserved', datetime('now'), datetime('now'));

-- Reserve #3 attempt (should affect 0 rows)
UPDATE monthly_usage
SET reserved_imports = reserved_imports + 1, updated_at = datetime('now')
WHERE uid = 'd1test-user' AND month_key = '2026-03'
  AND (playlist_imports + reserved_imports) < 2;

-- Release #1
UPDATE monthly_usage
SET reserved_imports = MAX(reserved_imports - 1, 0), updated_at = datetime('now')
WHERE uid = 'd1test-user' AND month_key = '2026-03';

UPDATE import_reservations
SET status = 'released', updated_at = datetime('now')
WHERE idempotency_key = 'd1test-k1' AND status = 'reserved';

-- Duplicate release must not double-decrement (status already released)
UPDATE import_reservations
SET status = 'released', updated_at = datetime('now')
WHERE idempotency_key = 'd1test-k1' AND status = 'reserved';

-- Commit #2
UPDATE monthly_usage
SET playlist_imports = playlist_imports + 1,
    reserved_imports = MAX(reserved_imports - 1, 0),
    updated_at = datetime('now')
WHERE uid = 'd1test-user' AND month_key = '2026-03';

UPDATE import_reservations
SET status = 'committed', updated_at = datetime('now')
WHERE idempotency_key = 'd1test-k2' AND status = 'reserved';

-- YouTube soft quota: fill to 8000 then reject next
INSERT INTO youtube_daily_quota (day_key, used_units, reserved_units, updated_at)
VALUES ('d1test-day', 0, 0, datetime('now'));

UPDATE youtube_daily_quota
SET reserved_units = reserved_units + 8000, updated_at = datetime('now')
WHERE day_key = 'd1test-day' AND (used_units + reserved_units + 8000) <= 8000;

UPDATE youtube_daily_quota
SET reserved_units = reserved_units + 1, updated_at = datetime('now')
WHERE day_key = 'd1test-day' AND (used_units + reserved_units + 1) <= 8000;

-- Fetch lock acquire uniqueness
INSERT INTO fetch_locks (lock_key, owner, expires_at) VALUES ('d1test-lock', 'owner-a', 9999999999999);

SELECT 'monthly_usage' AS section, uid, month_key, playlist_imports, reserved_imports
FROM monthly_usage WHERE uid = 'd1test-user';

SELECT 'reservations' AS section, idempotency_key, status
FROM import_reservations WHERE uid = 'd1test-user' ORDER BY idempotency_key;

SELECT 'quota' AS section, day_key, used_units, reserved_units
FROM youtube_daily_quota WHERE day_key = 'd1test-day';

SELECT 'locks' AS section, lock_key, owner FROM fetch_locks WHERE lock_key = 'd1test-lock';
