export interface Env {
  DB: D1Database;
  CACHE: KVNamespace;
  YOUTUBE_API_KEY?: string;
  FIREBASE_PROJECT_ID: string;
  USAGE_TIMEZONE: string;
  YOUTUBE_QUOTA_TIMEZONE: string;
  YOUTUBE_DAILY_SOFT_LIMIT: string;
  FIRST_SHIP_MAX_VIDEOS: string;
  PLAYLIST_CACHE_TTL_SECONDS: string;
  ALLOWED_WEB_ORIGINS: string;
  RATE_LIMIT_PER_MINUTE: string;
}

export function parseIntEnv(value: string | undefined, fallback: number): number {
  const n = Number.parseInt(value ?? '', 10);
  return Number.isFinite(n) && n >= 0 ? n : fallback;
}
