import { describe, expect, it } from 'vitest';
import { corsHeadersForRequest, isOriginAllowed } from '../src/cors';

const ALLOWED =
  'https://tupic-project.web.app,https://tupic-project.firebaseapp.com,http://localhost:*,http://127.0.0.1:*';

describe('cors', () => {
  it('allows Firebase Hosting origins', () => {
    expect(
      isOriginAllowed('https://tupic-project.web.app', ALLOWED.split(',')),
    ).toBe(true);
  });

  it('allows localhost with port wildcard', () => {
    expect(
      isOriginAllowed('http://localhost:5173', [
        'http://localhost:*',
        'http://127.0.0.1:*',
      ]),
    ).toBe(true);
  });

  it('rejects unknown origins', () => {
    expect(isOriginAllowed('https://evil.example', ALLOWED.split(','))).toBe(
      false,
    );
  });

  it('does not set ACAO without Origin (native clients)', () => {
    const req = new Request('https://worker.example/health');
    const headers = corsHeadersForRequest(req, ALLOWED) as Record<
      string,
      string
    >;
    expect(headers['Access-Control-Allow-Origin']).toBeUndefined();
  });
});
