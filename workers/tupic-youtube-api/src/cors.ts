/**
 * CORS is browser convenience only — never used as authentication.
 * Android native clients typically omit Origin; those requests still require Firebase Bearer tokens.
 */

function patternToRegex(pattern: string): RegExp {
  const escaped = pattern
    .trim()
    .replace(/[.+?^${}()|[\]\\]/g, '\\$&')
    .replace(/\*/g, '.*');
  return new RegExp(`^${escaped}$`, 'i');
}

export function parseAllowedOrigins(raw: string): string[] {
  return raw
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

export function isOriginAllowed(
  origin: string | null,
  allowedPatterns: string[],
): boolean {
  if (!origin) return false;
  return allowedPatterns.some((p) => patternToRegex(p).test(origin));
}

export function corsHeadersForRequest(
  request: Request,
  allowedOriginsRaw: string,
): HeadersInit {
  const origin = request.headers.get('Origin');
  const allowed = parseAllowedOrigins(allowedOriginsRaw);
  if (origin && isOriginAllowed(origin, allowed)) {
    return {
      'Access-Control-Allow-Origin': origin,
      'Access-Control-Allow-Methods': 'GET, OPTIONS',
      'Access-Control-Allow-Headers':
        'Authorization, Content-Type, Idempotency-Key',
      'Access-Control-Max-Age': '86400',
      Vary: 'Origin',
    };
  }
  // No ACAO for disallowed / missing Origin (native clients don't need CORS).
  return {
    Vary: 'Origin',
  };
}

export function handleOptions(
  request: Request,
  allowedOriginsRaw: string,
): Response {
  const headers = corsHeadersForRequest(request, allowedOriginsRaw);
  return new Response(null, { status: 204, headers });
}
