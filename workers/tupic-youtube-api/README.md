# tupic-youtube-api (Cloudflare Workers)

TUPICK YouTube playlist import backend for **Workers Free** + **D1** + **KV**.

Phase 1 is **local code + unit tests only**. Do not create Cloudflare resources or deploy without explicit approval.

## Endpoints

| Method | Path | Auth |
|--------|------|------|
| GET | `/health` | Public (`{ "ok": true }` only) |
| GET | `/api/me/entitlements` | Firebase Bearer ID token |
| GET | `/api/youtube/playlists/:id/videos` | Firebase Bearer ID token |

Optional query: `maxVideos` (clamped by plan + `FIRST_SHIP_MAX_VIDEOS`).  
Optional header: `Idempotency-Key` (retry-safe monthly usage).

## Local development

```bash
cd workers/tupic-youtube-api
npm install
npm test
npm run check
# After real D1/KV IDs + secret (approved later):
# npx wrangler d1 migrations apply tupic-youtube-api --local
# echo "YOUTUBE_API_KEY=..." > .dev.vars   # gitignored
# npm run dev
```

## Timezones (explicit)

- Monthly entitlements: `USAGE_TIMEZONE=Asia/Seoul`
- YouTube daily soft quota (8000): `YOUTUBE_QUOTA_TIMEZONE=America/Los_Angeles`

## Secrets

Never commit `YOUTUBE_API_KEY`. Use `wrangler secret put YOUTUBE_API_KEY` (prod) or `.dev.vars` (local).
