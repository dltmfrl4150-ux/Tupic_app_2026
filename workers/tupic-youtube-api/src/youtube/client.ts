import { ApiError } from '../errors';

const YT_API_ORIGIN = 'https://www.googleapis.com';
const YT_API_PREFIX = '/youtube/v3/';

export type FetchLike = typeof fetch;

const ALLOWED_PATHS = new Set(['playlistItems', 'videos']);

/**
 * Strict YouTube Data API GET — only googleapis youtube/v3 allowlisted paths.
 * Never accepts arbitrary URLs from clients.
 */
export async function youtubeGet(params: {
  apiKey: string;
  path: string;
  query: Record<string, string | number | undefined | null>;
  fetchImpl?: FetchLike;
  onAttempt?: () => void;
}): Promise<Record<string, unknown>> {
  if (!ALLOWED_PATHS.has(params.path)) {
    throw new ApiError(500, 'internal', 'Disallowed YouTube API path');
  }
  if (!params.apiKey) {
    throw new ApiError(503, 'internal', 'YouTube API key not configured');
  }

  const url = new URL(`${YT_API_ORIGIN}${YT_API_PREFIX}${params.path}`);
  for (const [key, value] of Object.entries(params.query)) {
    if (value != null && value !== '') url.searchParams.set(key, String(value));
  }
  url.searchParams.set('key', params.apiKey);

  params.onAttempt?.();

  const fetchImpl = params.fetchImpl ?? fetch;
  const response = await fetchImpl(url.toString(), {
    method: 'GET',
    headers: { Accept: 'application/json' },
  });

  const body = (await response.json().catch(() => ({}))) as Record<
    string,
    unknown
  >;

  if (!response.ok) {
    const errObj = body.error as
      | {
          message?: string;
          errors?: Array<{ reason?: string }>;
          status?: string;
        }
      | undefined;
    const reason =
      errObj?.errors?.[0]?.reason ||
      errObj?.status ||
      `http_${response.status}`;
    const message =
      errObj?.message || `YouTube API request failed (${response.status})`;

    if (reason === 'quotaExceeded') {
      throw new ApiError(503, 'quota_exhausted', message, { reason });
    }
    if (response.status === 404) {
      throw new ApiError(404, 'not_found', message, { reason });
    }
    if (response.status === 403) {
      throw new ApiError(403, 'forbidden', message, { reason });
    }
    throw new ApiError(502, 'youtube_error', message, { reason });
  }

  return body;
}
