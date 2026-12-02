import {
  createLocalJWKSet,
  createRemoteJWKSet,
  jwtVerify,
  errors as JoseErrors,
  type JSONWebKeySet,
  type JWTVerifyGetKey,
} from 'jose';
import { ApiError } from '../errors';

const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

/** Soft-cache JWKS JSON in KV to reduce Google fetches (not a security boundary). */
const JWKS_KV_KEY = 'firebase:jwks:v1';
const JWKS_TTL_SECONDS = 60 * 60; // 1h

export interface VerifiedFirebaseUser {
  uid: string;
  authTime: number;
}

type FetchLike = typeof fetch;

/**
 * Verify Firebase ID Token per Google requirements:
 * RS256, kid in JWKS, aud=projectId, iss=https://securetoken.google.com/<projectId>,
 * exp/iat/auth_time/sub present and valid. No service-account private key.
 *
 * Never log the token or Authorization header.
 */
export async function verifyFirebaseIdToken(params: {
  authorizationHeader: string | null;
  projectId: string;
  kv: KVNamespace;
  fetchImpl?: FetchLike;
  now?: Date;
}): Promise<VerifiedFirebaseUser> {
  const header = params.authorizationHeader;
  if (!header || !header.startsWith('Bearer ')) {
    throw new ApiError(401, 'unauthorized', 'Missing Bearer token');
  }
  const token = header.slice('Bearer '.length).trim();
  if (!token || token.split('.').length !== 3) {
    throw new ApiError(401, 'unauthorized', 'Malformed Bearer token');
  }

  const projectId = params.projectId;
  const issuer = `https://securetoken.google.com/${projectId}`;
  const fetchImpl = params.fetchImpl ?? fetch;

  const jwks = await getJwks(params.kv, fetchImpl);

  try {
    const { payload, protectedHeader } = await jwtVerify(token, jwks, {
      algorithms: ['RS256'],
      audience: projectId,
      issuer,
      clockTolerance: 5,
      currentDate: params.now,
    });

    if (protectedHeader.alg !== 'RS256') {
      throw new ApiError(401, 'unauthorized', 'Invalid token algorithm');
    }
    if (!protectedHeader.kid) {
      throw new ApiError(401, 'unauthorized', 'Missing token kid');
    }

    const sub = payload.sub;
    if (typeof sub !== 'string' || sub.length === 0 || sub.length > 128) {
      throw new ApiError(401, 'unauthorized', 'Invalid token subject');
    }

    const authTime = payload.auth_time;
    if (typeof authTime !== 'number') {
      throw new ApiError(401, 'unauthorized', 'Missing auth_time');
    }

    if (typeof payload.iat !== 'number') {
      throw new ApiError(401, 'unauthorized', 'Missing iat');
    }
    if (typeof payload.exp !== 'number') {
      throw new ApiError(401, 'unauthorized', 'Missing exp');
    }

    return { uid: sub, authTime };
  } catch (err) {
    if (err instanceof ApiError) throw err;
    if (err instanceof JoseErrors.JWTExpired) {
      throw new ApiError(401, 'unauthorized', 'Token expired');
    }
    if (err instanceof JoseErrors.JWTClaimValidationFailed) {
      throw new ApiError(401, 'unauthorized', 'Token claim validation failed');
    }
    if (err instanceof JoseErrors.JWSSignatureVerificationFailed) {
      throw new ApiError(401, 'unauthorized', 'Invalid token signature');
    }
    // Key rotation: clear cached JWKS once and surface as unauthorized
    try {
      await params.kv.delete(JWKS_KV_KEY);
    } catch {
      // ignore cache clear failure
    }
    throw new ApiError(401, 'unauthorized', 'Token verification failed');
  }
}

async function getJwks(
  kv: KVNamespace,
  fetchImpl: FetchLike,
): Promise<JWTVerifyGetKey> {
  const cached = await kv.get(JWKS_KV_KEY, 'text');
  if (cached) {
    try {
      const jwks = JSON.parse(cached) as JSONWebKeySet;
      if (jwks && Array.isArray(jwks.keys)) {
        return createLocalJWKSet(jwks);
      }
    } catch {
      try {
        await kv.delete(JWKS_KV_KEY);
      } catch {
        // ignore
      }
    }
  }

  try {
    const res = await fetchImpl(FIREBASE_JWKS_URL, {
      headers: { Accept: 'application/json' },
    });
    if (res.ok) {
      const text = await res.text();
      try {
        await kv.put(JWKS_KV_KEY, text, { expirationTtl: JWKS_TTL_SECONDS });
      } catch {
        // ignore KV write failures
      }
      const jwks = JSON.parse(text) as JSONWebKeySet;
      return createLocalJWKSet(jwks);
    }
  } catch {
    // Fall through to live remote JWKS
  }

  return createRemoteJWKSet(new URL(FIREBASE_JWKS_URL));
}

/** Test helper: verify claims shape without network (caller supplies key). */
export function assertFirebaseClaimsShape(
  payload: Record<string, unknown>,
): void {
  if (typeof payload.sub !== 'string' || !payload.sub) {
    throw new ApiError(401, 'unauthorized', 'Invalid token subject');
  }
  if (typeof payload.auth_time !== 'number') {
    throw new ApiError(401, 'unauthorized', 'Missing auth_time');
  }
  if (typeof payload.iat !== 'number') {
    throw new ApiError(401, 'unauthorized', 'Missing iat');
  }
  if (typeof payload.exp !== 'number') {
    throw new ApiError(401, 'unauthorized', 'Missing exp');
  }
}
