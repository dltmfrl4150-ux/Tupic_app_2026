import { verifyFirebaseIdToken } from './auth/firebase';
import { corsHeadersForRequest, handleOptions } from './cors';
import { assertRateLimit } from './db/rate_limit';
import type { Env } from './env';
import { parseIntEnv } from './env';
import { ApiError, jsonError } from './errors';
import { handleEntitlements } from './routes/entitlements';
import { handleHealth } from './routes/health';
import { handlePlaylistVideos } from './routes/playlist';

const PLAYLIST_PATH =
  /^\/api\/youtube\/playlists\/([^/]+)\/videos\/?$/;

/** Duck-type check — Wrangler bundling can break `instanceof` across modules. */
function asApiError(err: unknown): ApiError | null {
  if (err instanceof ApiError) return err;
  if (
    typeof err === 'object' &&
    err !== null &&
    (err as { name?: string }).name === 'ApiError' &&
    typeof (err as { status?: unknown }).status === 'number' &&
    typeof (err as { code?: unknown }).code === 'string' &&
    typeof (err as { message?: unknown }).message === 'string'
  ) {
    const e = err as {
      status: number;
      code: ApiError['code'];
      message: string;
      details?: Record<string, unknown>;
    };
    return new ApiError(e.status, e.code, e.message, e.details);
  }
  return null;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const corsHeaders = corsHeadersForRequest(
      request,
      env.ALLOWED_WEB_ORIGINS || '',
    );

    try {
      if (request.method === 'OPTIONS') {
        return handleOptions(request, env.ALLOWED_WEB_ORIGINS || '');
      }

      const url = new URL(request.url);

      if (request.method === 'GET' && url.pathname === '/health') {
        return handleHealth(corsHeaders);
      }

      if (request.method !== 'GET') {
        throw new ApiError(405, 'bad_request', 'Method not allowed');
      }

      // All API routes below require Firebase Auth (CORS is not auth).
      const user = await verifyFirebaseIdToken({
        authorizationHeader: request.headers.get('Authorization'),
        projectId: env.FIREBASE_PROJECT_ID || 'tupic-project',
        kv: env.CACHE,
      });

      await assertRateLimit({
        db: env.DB,
        uid: user.uid,
        limitPerMinute: parseIntEnv(env.RATE_LIMIT_PER_MINUTE, 30),
      });

      if (url.pathname === '/api/me/entitlements') {
        // Must await so try/catch receives async rejections.
        return await handleEntitlements({
          env,
          uid: user.uid,
          corsHeaders,
        });
      }

      const playlistMatch = url.pathname.match(PLAYLIST_PATH);
      if (playlistMatch) {
        const playlistId = decodeURIComponent(playlistMatch[1]);
        return await handlePlaylistVideos({
          env,
          uid: user.uid,
          playlistId,
          url,
          request,
          corsHeaders,
        });
      }

      throw new ApiError(404, 'not_found', 'Not found');
    } catch (err) {
      const apiErr = asApiError(err);
      if (apiErr) return jsonError(apiErr, corsHeaders);
      // Never log Authorization / tokens / API keys.
      return jsonError(
        new ApiError(500, 'internal', 'Internal error'),
        corsHeaders,
      );
    }
  },
} satisfies ExportedHandler<Env>;
