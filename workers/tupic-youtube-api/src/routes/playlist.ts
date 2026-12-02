import { getPlaylistCache, setPlaylistCache } from '../cache/playlist_cache';
import { resolveMaxVideos } from '../config/plans';
import {
  commitMonthlyImport,
  getEntitlementSnapshot,
  releaseMonthlyImport,
  reserveMonthlyImport,
} from '../db/entitlements';
import {
  acquireFetchLock,
  releaseFetchLock,
  throwBusy,
} from '../db/fetch_lock';
import {
  commitYoutubeQuota,
  estimatePlaylistFetchUnits,
  releaseYoutubeQuota,
  reserveYoutubeQuota,
} from '../db/quota';
import type { Env } from '../env';
import { parseIntEnv } from '../env';
import { ApiError, jsonOk } from '../errors';
import { isValidPlaylistId } from '../youtube/ids';
import { fetchPlaylistVideos } from '../youtube/playlist';

function buildIdempotencyKey(
  headerValue: string | null,
  uid: string,
  playlistId: string,
  maxVideos: number,
): string {
  if (headerValue && /^[\w.:-]{8,128}$/.test(headerValue.trim())) {
    return `idemp:${uid}:${headerValue.trim()}`;
  }
  const hour = new Date().toISOString().slice(0, 13);
  return `auto:${uid}:${playlistId}:${maxVideos}:${hour}`;
}

export async function handlePlaylistVideos(params: {
  env: Env;
  uid: string;
  playlistId: string;
  url: URL;
  request: Request;
  corsHeaders: HeadersInit;
}): Promise<Response> {
  if (!isValidPlaylistId(params.playlistId)) {
    throw new ApiError(400, 'bad_request', 'Invalid playlistId');
  }

  const firstShipMax = parseIntEnv(params.env.FIRST_SHIP_MAX_VIDEOS, 50);
  const softLimit = parseIntEnv(params.env.YOUTUBE_DAILY_SOFT_LIMIT, 8000);
  const cacheTtl = parseIntEnv(params.env.PLAYLIST_CACHE_TTL_SECONDS, 21600);
  const requestedRaw = params.url.searchParams.get('maxVideos');
  const requested = requestedRaw
    ? Number.parseInt(requestedRaw, 10)
    : undefined;

  const snap = await getEntitlementSnapshot({
    db: params.env.DB,
    uid: params.uid,
    usageTimezone: params.env.USAGE_TIMEZONE || 'Asia/Seoul',
  });

  const maxVideos = resolveMaxVideos({
    plan: snap.plan,
    requested: Number.isFinite(requested) ? requested : undefined,
    firstShipMax,
  });

  const idempotencyKey = buildIdempotencyKey(
    params.request.headers.get('Idempotency-Key'),
    params.uid,
    params.playlistId,
    maxVideos,
  );

  const reservation = await reserveMonthlyImport({
    db: params.env.DB,
    uid: params.uid,
    monthKey: snap.monthKey,
    plan: snap.plan,
    playlistId: params.playlistId,
    idempotencyKey,
  });

  try {
    const cached = await getPlaylistCache({
      kv: params.env.CACHE,
      playlistId: params.playlistId,
      maxVideos,
    });
    if (cached) {
      if (reservation.status !== 'committed') {
        await commitMonthlyImport({
          db: params.env.DB,
          uid: params.uid,
          monthKey: snap.monthKey,
          idempotencyKey,
        });
      }
      return jsonOk(cached, 200, params.corsHeaders);
    }
  } catch (err) {
    if (reservation.status === 'reserved') {
      await releaseMonthlyImport({
        db: params.env.DB,
        uid: params.uid,
        monthKey: snap.monthKey,
        idempotencyKey,
      });
    }
    throw err;
  }

  if (reservation.status === 'committed') {
    throwBusy();
  }

  const lockKey = `playlist-fetch:${params.playlistId}:${maxVideos}`;
  const owner = `${params.uid}:${idempotencyKey}`;
  const gotLock = await acquireFetchLock({
    db: params.env.DB,
    lockKey,
    owner,
    ttlMs: 120_000,
  });
  if (!gotLock) {
    await releaseMonthlyImport({
      db: params.env.DB,
      uid: params.uid,
      monthKey: snap.monthKey,
      idempotencyKey,
    });
    throwBusy();
  }

  const estimate = estimatePlaylistFetchUnits(maxVideos);
  let dayKey = '';
  let reservedUnits = 0;
  let attemptedUnits = 0;
  let youtubeStarted = false;

  try {
    const quota = await reserveYoutubeQuota({
      db: params.env.DB,
      units: estimate,
      softLimit,
      quotaTimezone: params.env.YOUTUBE_QUOTA_TIMEZONE || 'America/Los_Angeles',
    });
    dayKey = quota.dayKey;
    reservedUnits = quota.reserved;

    const apiKey = params.env.YOUTUBE_API_KEY;
    if (!apiKey) {
      await releaseYoutubeQuota({
        db: params.env.DB,
        dayKey,
        units: reservedUnits,
      });
      throw new ApiError(503, 'internal', 'Service temporarily unavailable');
    }

    youtubeStarted = true;
    const payload = await fetchPlaylistVideos({
      apiKey,
      playlistId: params.playlistId,
      maxVideos,
      onApiAttempt: () => {
        attemptedUnits += 1;
      },
    });

    const charge = Math.max(attemptedUnits, 1);
    await commitYoutubeQuota({
      db: params.env.DB,
      dayKey,
      units: Math.min(charge, reservedUnits),
    });
    if (reservedUnits > charge) {
      await releaseYoutubeQuota({
        db: params.env.DB,
        dayKey,
        units: reservedUnits - charge,
      });
    }

    try {
      await setPlaylistCache({
        kv: params.env.CACHE,
        playlistId: params.playlistId,
        maxVideos,
        payload,
        ttlSeconds: cacheTtl,
      });
    } catch {
      // Cache write failure: still return payload.
    }

    await commitMonthlyImport({
      db: params.env.DB,
      uid: params.uid,
      monthKey: snap.monthKey,
      idempotencyKey,
    });

    return jsonOk(payload, 200, params.corsHeaders);
  } catch (err) {
    if (youtubeStarted && dayKey) {
      const charge = Math.max(attemptedUnits, reservedUnits > 0 ? 1 : 0);
      if (charge > 0) {
        await commitYoutubeQuota({
          db: params.env.DB,
          dayKey,
          units: Math.min(charge, reservedUnits || charge),
        });
      }
    } else if (dayKey && reservedUnits > 0) {
      await releaseYoutubeQuota({
        db: params.env.DB,
        dayKey,
        units: reservedUnits,
      });
    }

    await releaseMonthlyImport({
      db: params.env.DB,
      uid: params.uid,
      monthKey: snap.monthKey,
      idempotencyKey,
    });
    throw err;
  } finally {
    await releaseFetchLock({ db: params.env.DB, lockKey, owner });
  }
}
