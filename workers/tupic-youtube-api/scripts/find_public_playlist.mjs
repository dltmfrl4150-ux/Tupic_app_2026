import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const raw = readFileSync(join(root, '.dev.vars'), 'utf8');
const apiKey = raw
  .match(/^YOUTUBE_API_KEY=(.+)$/m)[1]
  .trim()
  .replace(/^["']|["']$/g, '');

const ids = [
  'PLMC9KNkIncKtPzgY-5rmhvj7fax8fdxoj',
  'PLOU2XLYxmsII_RMRxkjU6Y00K9gHyQRzg',
  'PL8dPuuaLjXtNlUrzyH5r6jN9ulIgZBpdo',
  'PLBCF2DAC6FFB574DE',
  'PLrAXtmRdnEQy6nuLMTO1W_ASQ_i2e2Ms',
  'PL4o29bINVT4EG_y-k5jGoOu3-Am8Nvi10',
];

for (const id of ids) {
  const u = new URL('https://www.googleapis.com/youtube/v3/playlistItems');
  u.searchParams.set('part', 'snippet');
  u.searchParams.set('playlistId', id);
  u.searchParams.set('maxResults', '1');
  u.searchParams.set('key', apiKey);
  const r = await fetch(u);
  const b = await r.json();
  console.log(
    JSON.stringify({
      id,
      status: r.status,
      items: b.items?.length || 0,
      reason: b.error?.errors?.[0]?.reason || null,
    }),
  );
}
