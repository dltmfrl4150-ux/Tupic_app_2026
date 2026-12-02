-- TUPICK YouTube API — D1 schema (Workers Free).
-- Plans and counters are server-authoritative; clients cannot mutate these tables.

CREATE TABLE IF NOT EXISTS entitlements (
  uid TEXT PRIMARY KEY NOT NULL,
  plan TEXT NOT NULL DEFAULT 'FREE' CHECK (plan IN ('FREE', 'PREMIUM', 'PRO')),
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS monthly_usage (
  uid TEXT NOT NULL,
  month_key TEXT NOT NULL,
  playlist_imports INTEGER NOT NULL DEFAULT 0,
  reserved_imports INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (uid, month_key)
);

CREATE TABLE IF NOT EXISTS import_reservations (
  idempotency_key TEXT PRIMARY KEY NOT NULL,
  uid TEXT NOT NULL,
  month_key TEXT NOT NULL,
  playlist_id TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('reserved', 'committed', 'released')),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_import_reservations_uid_month
  ON import_reservations (uid, month_key);

CREATE TABLE IF NOT EXISTS youtube_daily_quota (
  day_key TEXT PRIMARY KEY NOT NULL,
  used_units INTEGER NOT NULL DEFAULT 0,
  reserved_units INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS fetch_locks (
  lock_key TEXT PRIMARY KEY NOT NULL,
  owner TEXT NOT NULL,
  expires_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS rate_limits (
  uid TEXT NOT NULL,
  window_key TEXT NOT NULL,
  count INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (uid, window_key)
);
