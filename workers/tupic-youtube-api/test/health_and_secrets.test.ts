import { describe, expect, it } from 'vitest';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, sep } from 'node:path';
import { handleHealth } from '../src/routes/health';

const ROOT = join(import.meta.dirname, '..');

function walk(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(dir)) {
    if (name === 'node_modules' || name === '.wrangler') continue;
    const p = join(dir, name);
    if (statSync(p).isDirectory()) walk(p, out);
    else out.push(p);
  }
  return out;
}

describe('health', () => {
  it('returns ok without leaking config', async () => {
    const res = handleHealth({});
    const body = await res.json();
    expect(body).toEqual({ ok: true });
    const text = JSON.stringify(body);
    expect(text).not.toMatch(/YOUTUBE|API_KEY|firebase|uid|secret/i);
  });
});

describe('secret leakage scan', () => {
  it('does not commit YouTube API keys; .dev.vars stays gitignored', () => {
    const gitignore = readFileSync(join(ROOT, '.gitignore'), 'utf8');
    expect(gitignore.split(/\r?\n/)).toContain('.dev.vars');

    const files = walk(ROOT).filter(
      (f) => !f.endsWith('.dev.vars') && !f.includes(`${sep}.wrangler${sep}`),
    );

    for (const file of files) {
      if (!/\.(ts|toml|json|md|sql|example)$/.test(file)) continue;
      const text = readFileSync(file, 'utf8');
      expect(text).not.toMatch(/AIza[0-9A-Za-z_-]{20,}/);
      // Allow documented placeholders only in *.example
      if (!file.endsWith('.example')) {
        expect(text).not.toMatch(/YOUTUBE_API_KEY\s*=\s*["'][^"']+["']/);
      }
    }
  });
});
