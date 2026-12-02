/**
 * Smoke-test YouTube Data API key from .dev.vars without printing the key.
 * Calls playlistItems once (quota ~1) against a public playlist.
 */
import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const raw = readFileSync(join(root, '.dev.vars'), 'utf8');
const match = raw.match(/^YOUTUBE_API_KEY=(.+)$/m);
if (!match) {
  console.error('YOUTUBE_API_KEY missing in .dev.vars');
  process.exit(1);
}
const apiKey = match[1].trim().replace(/^["']|["']$/g, '');
const playlistId = 'PLMC9KNkIncKtPzgY-5rmhvj7fax8fdxoj';
const url = new URL('https://www.googleapis.com/youtube/v3/playlistItems');
url.searchParams.set('part', 'snippet');
url.searchParams.set('playlistId', playlistId);
url.searchParams.set('maxResults', '3');
url.searchParams.set('key', apiKey);

const res = await fetch(url);
const body = await res.json();
const items = Array.isArray(body.items) ? body.items.length : 0;
console.log(
  JSON.stringify({
    ok: res.ok,
    status: res.status,
    itemCount: items,
    hasError: Boolean(body.error),
    reason: body.error?.errors?.[0]?.reason || null,
    estimatedQuotaUnits: 1,
  }),
);
process.exit(res.ok && items > 0 ? 0 : 1);
