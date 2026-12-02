import { ApiError } from '../errors';
import type { PlaylistFetchPayload } from '../youtube/types';

/** Bump when playability filter rules change (invalidates playlist cache). */
export const FILTER_VERSION = 4;

export function playlistCacheKey(playlistId: string, maxVideos: number): string {
  return `playlist:v${FILTER_VERSION}:${playlistId}:${maxVideos}`;
}

/**
 * Public playlist metadata cache only — never stores per-user entitlements.
 */
export async function getPlaylistCache(params: {
  kv: KVNamespace;
  playlistId: string;
  maxVideos: number;
}): Promise<PlaylistFetchPayload | null> {
  try {
    const key = playlistCacheKey(params.playlistId, params.maxVideos);
    const raw = await params.kv.get(key, 'json');
    if (!raw || typeof raw !== 'object') return null;
    return { ...(raw as PlaylistFetchPayload), fromCache: true };
  } catch {
    throw new ApiError(503, 'cache_error', 'Failed to read playlist cache');
  }
}

export async function setPlaylistCache(params: {
  kv: KVNamespace;
  playlistId: string;
  maxVideos: number;
  payload: PlaylistFetchPayload;
  ttlSeconds: number;
}): Promise<void> {
  try {
    const key = playlistCacheKey(params.playlistId, params.maxVideos);
    const toStore = { ...params.payload, fromCache: false };
    await params.kv.put(key, JSON.stringify(toStore), {
      expirationTtl: Math.max(60, params.ttlSeconds),
    });
  } catch {
    throw new ApiError(503, 'cache_error', 'Failed to write playlist cache');
  }
}
