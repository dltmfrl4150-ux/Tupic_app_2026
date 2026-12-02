/**
 * Local/remote live verification against the Worker.
 * Reads .firebase_id_token (never prints it). Uses BASE_URL env (default local).
 *
 * Usage:
 *   node scripts/live_verify.mjs
 *   BASE_URL=https://….workers.dev node scripts/live_verify.mjs
 */
import { readFileSync, existsSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const base = (process.env.BASE_URL || 'http://127.0.0.1:8787').replace(/\/$/, '');
const tokenPath = join(root, '.firebase_id_token');
const reportPath = join(root, 'scripts', '.live_verify_report.json');

/** Verified public playlists (playlistItems.list returns items). */
const PLAYLIST_A = 'PLMC9KNkIncKtPzgY-5rmhvj7fax8fdxoj';
const PLAYLIST_B = 'PLBCF2DAC6FFB574DE';

function loadToken() {
  if (!existsSync(tokenPath)) {
    throw new Error(
      'Missing .firebase_id_token — open scripts/firebase_token_helper.html, sign in, save token to that file.',
    );
  }
  const token = readFileSync(tokenPath, 'utf8').trim();
  if (token.split('.').length !== 3) {
    throw new Error('.firebase_id_token does not look like a JWT');
  }
  return token;
}

async function req(path, { token, idempotencyKey, origin } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (idempotencyKey) headers['Idempotency-Key'] = idempotencyKey;
  if (origin) headers.Origin = origin;
  const t0 = Date.now();
  const res = await fetch(`${base}${path}`, { headers });
  const ms = Date.now() - t0;
  const text = await res.text();
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    json = { raw: text.slice(0, 200) };
  }
  return {
    status: res.status,
    ms,
    json,
    fromCache: json?.fromCache === true,
    cacheControl: res.headers.get('cache-control'),
    acao: res.headers.get('access-control-allow-origin'),
    cpuHint: res.headers.get('cf-ray') ? 'remote' : 'local',
  };
}

function assert(cond, msg) {
  if (!cond) throw new Error(msg);
}

const report = { base, steps: [], ok: false };

try {
  const health = await req('/health');
  report.steps.push({ name: 'health', status: health.status, body: health.json });
  assert(health.status === 200 && health.json?.ok === true, 'health failed');

  const noAuth = await req('/api/me/entitlements');
  report.steps.push({ name: 'no_auth', status: noAuth.status, code: noAuth.json?.error?.code });
  assert(noAuth.status === 401, 'expected 401 without auth');

  const forged = await req('/api/me/entitlements', {
    token: 'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.e30.fake',
  });
  report.steps.push({ name: 'forged', status: forged.status, code: forged.json?.error?.code });
  assert(forged.status === 401, 'expected 401 forged');

  const corsOk = await req('/health', { origin: 'https://tupic-project.web.app' });
  report.steps.push({ name: 'cors_allow', acao: corsOk.acao });
  assert(corsOk.acao === 'https://tupic-project.web.app', 'CORS allow failed');

  const corsDeny = await req('/health', { origin: 'https://evil.example' });
  report.steps.push({ name: 'cors_deny', acao: corsDeny.acao || null });
  assert(!corsDeny.acao, 'CORS deny leaked ACAO');

  const token = loadToken();

  const me1 = await req('/api/me/entitlements', { token });
  report.steps.push({
    name: 'entitlements',
    status: me1.status,
    plan: me1.json?.plan,
    remaining: me1.json?.usage?.playlistImportsRemaining,
    used: me1.json?.usage?.playlistImportsUsed,
  });
  assert(me1.status === 200, `entitlements failed: ${JSON.stringify(me1.json)}`);
  assert(me1.json.planMutableByClient === false, 'plan must not be client-mutable');

  // Avoid previously warmed KV buckets (cache key includes maxVideos).
  const tried = new Set();
  let maxVideos = 0;
  let idemp = '';
  let pathA = '';
  let pathB = '';
  let fetch1 = null;
  for (let attempt = 0; attempt < 10; attempt++) {
    do {
      maxVideos = 12 + Math.floor(Math.random() * 38); // 12..49
    } while (tried.has(maxVideos));
    tried.add(maxVideos);
    idemp = `live-verify-${Date.now()}-${attempt}`;
    pathA = `/api/youtube/playlists/${PLAYLIST_A}/videos?maxVideos=${maxVideos}`;
    pathB = `/api/youtube/playlists/${PLAYLIST_B}/videos?maxVideos=${maxVideos}`;
    fetch1 = await req(pathA, { token, idempotencyKey: idemp });
    if (fetch1.status !== 200 || fetch1.fromCache !== true) break;
  }
  report.steps.push({
    name: 'playlist_fetch_1',
    status: fetch1.status,
    ms: fetch1.ms,
    fromCache: fetch1.fromCache,
    maxVideos,
    videoCount: fetch1.json?.videos?.length,
    fetchedCount: fetch1.json?.fetchedCount,
    sample: fetch1.json?.videos?.[0]
      ? {
          youtubeVideoId: fetch1.json.videos[0].youtubeVideoId,
          hasTitle: Boolean(fetch1.json.videos[0].title),
          hasThumb: Boolean(fetch1.json.videos[0].thumbnailUrl),
        }
      : null,
    error: fetch1.json?.error || null,
  });
  assert(fetch1.status === 200, `playlist fetch failed: ${JSON.stringify(fetch1.json?.error || fetch1.json)}`);
  assert(Array.isArray(fetch1.json.videos), 'videos array missing');
  assert(fetch1.json.videos.length <= maxVideos, `exceeded ${maxVideos} videos`);
  assert(fetch1.json.videos[0]?.youtubeVideoId, 'missing video id');
  assert(fetch1.json.fromCache === false, 'first fetch should not be cache');

  const usedBefore = me1.json?.usage?.playlistImportsUsed ?? 0;
  const me2 = await req('/api/me/entitlements', { token });
  report.steps.push({
    name: 'usage_after_fetch',
    used: me2.json?.usage?.playlistImportsUsed,
    remaining: me2.json?.usage?.playlistImportsRemaining,
  });
  assert(
    (me2.json?.usage?.playlistImportsUsed ?? 0) === usedBefore + 1,
    'monthly usage should increase by 1 after import',
  );

  // Same Idempotency-Key: must not double-charge; should hit KV cache.
  const idempReuse = await req(pathA, { token, idempotencyKey: idemp });
  report.steps.push({
    name: 'idempotency_reuse_same_playlist',
    status: idempReuse.status,
    fromCache: idempReuse.json?.fromCache,
    error: idempReuse.json?.error || null,
  });
  assert(idempReuse.status === 200, 'idempotent reuse should succeed');
  assert(idempReuse.json.fromCache === true, 'expected KV cache hit on reuse');

  const meReuse = await req('/api/me/entitlements', { token });
  report.steps.push({
    name: 'usage_after_idempotent_reuse',
    used: meReuse.json?.usage?.playlistImportsUsed,
    remaining: meReuse.json?.usage?.playlistImportsRemaining,
  });
  assert(
    meReuse.json?.usage?.playlistImportsUsed === me2.json?.usage?.playlistImportsUsed,
    'idempotent reuse must not double-charge',
  );

  const idempConflict = await req(pathB, { token, idempotencyKey: idemp });
  report.steps.push({
    name: 'idempotency_different_playlist',
    status: idempConflict.status,
    code: idempConflict.json?.error?.code,
    message: idempConflict.json?.error?.message,
  });
  assert(idempConflict.status === 409, 'expected 409 for idempotency playlist mismatch');
  assert(idempConflict.json?.error?.code === 'conflict', 'expected conflict code');

  // Second distinct import (cache still counts) then FREE limit should block a third.
  const fetch2 = await req(pathA, {
    token,
    idempotencyKey: `${idemp}-second`,
  });
  report.steps.push({
    name: 'playlist_fetch_second_counts_cache',
    status: fetch2.status,
    ms: fetch2.ms,
    fromCache: fetch2.fromCache,
    videoCount: fetch2.json?.videos?.length,
    error: fetch2.json?.error || null,
  });
  assert(fetch2.status === 200, 'second import failed');
  assert(fetch2.json.fromCache === true, 'second import should still be cache hit');

  const limited = await req(pathB, {
    token,
    idempotencyKey: `${idemp}-third`,
  });
  report.steps.push({
    name: 'free_limit_block',
    status: limited.status,
    code: limited.json?.error?.code,
  });
  assert(limited.status === 429, 'expected FREE monthly limit 429');
  assert(limited.json?.error?.code === 'plan_limit_exceeded', 'expected plan_limit_exceeded');

  const me3 = await req('/api/me/entitlements', { token });
  report.steps.push({
    name: 'usage_final',
    used: me3.json?.usage?.playlistImportsUsed,
    remaining: me3.json?.usage?.playlistImportsRemaining,
    plan: me3.json?.plan,
  });
  assert(me3.json?.usage?.playlistImportsUsed === 2, 'FREE should end at 2 used');
  assert(me3.json?.usage?.playlistImportsRemaining === 0, 'FREE remaining should be 0');

  report.ok = true;
} catch (err) {
  report.ok = false;
  report.error = String(err?.message || err);
}

writeFileSync(reportPath, JSON.stringify(report, null, 2));
console.log(JSON.stringify({ ok: report.ok, error: report.error || null, reportPath }, null, 2));
for (const step of report.steps) {
  console.log(`- ${step.name}: ${JSON.stringify(step)}`);
}
process.exit(report.ok ? 0 : 1);
