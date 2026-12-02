# Implementation Status

Legend: **완료** / **Mock** / **미구현** / **검증 필요**

| Area | Status | Notes |
| --- | --- | --- |
| Flutter project bootstrap | 완료 | `tupic`, android/ios/web |
| Design tokens / dark theme | 완료 | Confirmed palette |
| Space hero illustration | 완료 | STEP 5A-2: 2D `SpacePatternPainter` (cell 320px, seed); no 3D banner |
| Home responsive layout | 완료 | Mobile/tablet/web widths |
| Right hamburger + end drawer | 완료 | Channel list expandable |
| Menu navigation | 완료 | Detail hub / create / import placeholder / settings |
| My channel cards | 완료 | Local user channels |
| Channel create / manage / delete | 완료 | Free 1-channel limit; settings via detail AppBar |
| Parental gate | 완료 | STEP 6A: kids→general playback switch only |
| Locale ko/en | 완료 | ARB + SharedPreferences |
| YouTube URL parser | 완료 | Video / playlist / creator / ambiguous |
| ContentSource + ChannelVideo models | 완료 | Source ≠ playback list |
| Local content persistence | 완료 | `tupic_content_sources_v1`, `tupic_channel_videos_v1` |
| Add content UI | 완료 | Paste / analyze / register |
| Individual video register | 완료 | STEP 5D: proxy validate before save |
| Age-restricted video block | 완료 | STEP 5D-2: kids only; general may register |
| Playlist / creator source register | 완료 | pendingFetch; playlist age filter via proxy |
| Content manage (exclude/reorder/delete) | 완료 | Multi-source safe delete |
| Playback queue builder | 완료 | Pure logic + unit tests |
| Free video limit 100 | 완료 | Unique active IDs |
| YouTube IFrame player | 완료 | `youtube_player_iframe` 6.0.2 |
| Landscape player UI | 완료 | Overlay / queue strip / lock |
| Orientation lock (player only) | 완료 | Portrait app chrome, landscape player |
| Sequential / shuffle playback | 완료 | Via `PlaybackQueueBuilder` + session |
| Home/drawer direct play | 완료 | Card/drawer play vs open separated |
| First-video auto start | 완료 | `fromVideoId` + Ready-queued load |
| Per-channel resume progress | 완료 | `tupic_playback_progress_v1` |
| Auto sync toggle | Mock | Premium-locked, not scheduled |
| Recommended / Explore | Mock | Demo only; not auto-added |
| YouTube Data API (playlist fetch) | 완료(운영) | Cloudflare Worker + Firebase Bearer; Hosting/release 연동 |
| Local Node YouTube proxy | 완료(개발) | `server/` debug-only; creator resolve/validate 유지 |
| Cloudflare Workers playlist API | 완료 | Free tier D1/KV; entitlements + idempotency + max 50 |
| Creator upload fetch | 미구현 | Worker 미지원; Hosting에서는 미지원 안내 |
| Terms of Service / Privacy Policy | 완료 | STEP 5B: KO drafts + settings links; TODO business fields |
| Consent UI + local records | 완료 | `ConsentPanel` / `ConsentFlow` for STEP 5C; no forced popup |
| Firebase Auth + Google sign-in (Android) | 완료 | STEP 5C-2: `tupic-project`, no Firestore/Functions |
| Firebase Auth + Google sign-in (Web) | 완료 | STEP 6W: `signInWithPopup`; same project |
| Firebase | Auth + Hosting | Spark 유지; no Blaze; channel data stays local |
| Firebase Hosting (web release) | 완료 | `https://tupic-project.web.app` → Worker API |
| Monthly playlist import entitlements | 완료 | FREE 월 2회(서버 권위); PREMIUM/PRO 결제 미연결 |
| Premium billing | 미구현 | Upsell only; plan not client-mutable |
| Developer Premium test (debug) | 완료 | STEP 5D-3: UID allow-list via dart-define; release off |
| Share import / ads / AI classify | 미구현 | — |

## STEP 3B notes

- Package: `youtube_player_iframe: ^6.0.2` (official IFrame Player API)
- Android: `INTERNET` permission added; portrait default, landscape on player enter
- Web: IFrame playback supported; forced orientation not available — landscape layout + hint
- Titles remain provisional until STEP 4 metadata API
- Playlist/creator sources still contribute no videos until API fetch

## Workers backend (2026-12-02)

- Worker: `https://tupic-youtube-api.dltmfrl4150.workers.dev` (Cloudflare Workers Free)
- Auth: Firebase ID Token (`tupic-project`); no YouTube API key in Flutter
- Limits: first-ship max 50 videos/import; FREE 2 playlist imports/month (Asia/Seoul)
- Flutter: `DevApiConfig` debug→local Node, release→Worker; Idempotency-Key on preview
- Tests: Flutter **277** passed; Worker vitest **26** passed; browser E2E still pending
- Next: creator sync / PREMIUM·PRO billing / auto-update — not started
