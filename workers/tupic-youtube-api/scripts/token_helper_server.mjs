/**
 * Serves firebase_token_helper.html and accepts POST /save-token
 * to write ../.firebase_id_token (never logs the token).
 */
import { createServer } from 'node:http';
import { readFileSync, writeFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..');
const htmlPath = join(here, 'firebase_token_helper.html');
const tokenPath = join(root, '.firebase_id_token');
const port = 8790;

const server = createServer(async (req, res) => {
  const url = new URL(req.url || '/', `http://localhost:${port}`);

  if (
    req.method === 'GET' &&
    (url.pathname === '/' || url.pathname.startsWith('/firebase_token_helper'))
  ) {
    const html = readFileSync(htmlPath, 'utf8');
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
    res.end(html);
    return;
  }

  if (req.method === 'POST' && url.pathname === '/save-token') {
    const chunks = [];
    for await (const c of req) chunks.push(c);
    const body = Buffer.concat(chunks).toString('utf8').trim();
    if (!body || body.split('.').length !== 3) {
      res.writeHead(400, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ ok: false, error: 'invalid_token' }));
      return;
    }
    writeFileSync(tokenPath, body + '\n', 'utf8');
    console.log(`saved .firebase_id_token (${body.length} chars)`);
    res.writeHead(200, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ ok: true, path: tokenPath }));
    return;
  }

  res.writeHead(404);
  res.end('not found');
});

server.listen(port, '0.0.0.0', () => {
  console.log(`Token helper: http://localhost:${port}/firebase_token_helper`);
});
