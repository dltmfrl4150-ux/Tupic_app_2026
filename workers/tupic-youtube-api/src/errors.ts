export type ErrorCode =
  | 'unauthorized'
  | 'forbidden'
  | 'bad_request'
  | 'not_found'
  | 'rate_limited'
  | 'plan_limit_exceeded'
  | 'quota_exhausted'
  | 'youtube_error'
  | 'cache_error'
  | 'conflict'
  | 'internal';

export class ApiError extends Error {
  readonly status: number;
  readonly code: ErrorCode;
  readonly details?: Record<string, unknown>;

  constructor(
    status: number,
    code: ErrorCode,
    message: string,
    details?: Record<string, unknown>,
  ) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

/** Avoid browser/proxy caching of auth and usage-mutating GET responses. */
const NO_STORE = {
  'Cache-Control': 'private, no-store',
  Pragma: 'no-cache',
} as const;

export function jsonError(
  err: ApiError,
  corsHeaders: HeadersInit = {},
): Response {
  return new Response(
    JSON.stringify({
      error: {
        code: err.code,
        message: err.message,
        ...(err.details ? { details: err.details } : {}),
      },
    }),
    {
      status: err.status,
      headers: {
        'content-type': 'application/json; charset=utf-8',
        ...NO_STORE,
        ...corsHeaders,
      },
    },
  );
}

export function jsonOk(
  body: unknown,
  status = 200,
  corsHeaders: HeadersInit = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      ...NO_STORE,
      ...corsHeaders,
    },
  });
}
