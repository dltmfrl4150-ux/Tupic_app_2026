import { classifyVideoItem, pickThumbnail } from './classify';
import { youtubeGet, type FetchLike } from './client';
import { isPlaceholderTitle, isValidVideoId } from './ids';
import type { PlaylistFetchPayload, PlaylistVideoItem } from './types';

function chunk<T>(arr: T[], size: number): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < arr.length; i += size) out.push(arr.slice(i, i + size));
  return out;
}

interface Candidate {
  youtubeVideoId: string;
  title: string;
  thumbnailUrl: string | null;
  position: number;
  publishedAt: string | null;
  playlistId: string;
}

async function validatePlayableVideos(params: {
  apiKey: string;
  candidates: Candidate[];
  fetchImpl?: FetchLike;
  onApiAttempt?: () => void;
}): Promise<{
  playable: PlaylistVideoItem[];
  ageRestricted: PlaylistVideoItem[];
  excludedPrivateDeleted: number;
  excludedNotEmbeddable: number;
  excludedMissing: number;
  excludedAgeRestricted: number;
  excludedVerificationFailed: number;
}> {
  const playable: PlaylistVideoItem[] = [];
  const ageRestricted: PlaylistVideoItem[] = [];
  let excludedPrivateDeleted = 0;
  let excludedNotEmbeddable = 0;
  let excludedMissing = 0;
  let excludedAgeRestricted = 0;
  let excludedVerificationFailed = 0;

  const byId = new Map(params.candidates.map((c) => [c.youtubeVideoId, c]));

  for (const group of chunk(params.candidates, 50)) {
    const ids = group.map((c) => c.youtubeVideoId).join(',');
    const body = await youtubeGet({
      apiKey: params.apiKey,
      path: 'videos',
      query: {
        part: 'snippet,status,contentDetails',
        id: ids,
      },
      fetchImpl: params.fetchImpl,
      onAttempt: params.onApiAttempt,
    });

    const items = Array.isArray(body.items) ? body.items : [];
    const returned = new Set<string>();

    for (const raw of items) {
      const item = raw as Record<string, unknown>;
      const id = typeof item.id === 'string' ? item.id : '';
      returned.add(id);
      const fallback = byId.get(id);
      const classified = classifyVideoItem(
        item,
        fallback?.title ?? `YouTube video · ${id}`,
      );

      if (classified.verdict === 'allowed') {
        playable.push({
          youtubeVideoId: id,
          title: classified.title,
          thumbnailUrl: classified.thumbnailUrl ?? fallback?.thumbnailUrl ?? null,
          position: fallback?.position ?? 0,
          publishedAt: fallback?.publishedAt ?? null,
          playlistId: fallback?.playlistId ?? '',
          channelTitle: classified.channelTitle,
        });
      } else if (classified.verdict === 'ageRestricted') {
        excludedAgeRestricted += 1;
        ageRestricted.push({
          youtubeVideoId: id,
          title: classified.title,
          thumbnailUrl: classified.thumbnailUrl ?? fallback?.thumbnailUrl ?? null,
          position: fallback?.position ?? 0,
          publishedAt: fallback?.publishedAt ?? null,
          playlistId: fallback?.playlistId ?? '',
          channelTitle: classified.channelTitle,
        });
      } else if (classified.verdict === 'unavailable') {
        if (classified.reason === 'not_embeddable') excludedNotEmbeddable += 1;
        else excludedPrivateDeleted += 1;
      } else {
        excludedVerificationFailed += 1;
      }
    }

    for (const c of group) {
      if (!returned.has(c.youtubeVideoId)) {
        excludedMissing += 1;
      }
    }
  }

  return {
    playable,
    ageRestricted,
    excludedPrivateDeleted,
    excludedNotEmbeddable,
    excludedMissing,
    excludedAgeRestricted,
    excludedVerificationFailed,
  };
}

/**
 * Port of server/src/youtube.js fetchPlaylistVideos (public playlists only).
 * Tracks actual YouTube API attempt count via onApiAttempt.
 */
export async function fetchPlaylistVideos(params: {
  apiKey: string;
  playlistId: string;
  maxVideos: number;
  fetchImpl?: FetchLike;
  onApiAttempt?: () => void;
}): Promise<PlaylistFetchPayload> {
  const playable: PlaylistVideoItem[] = [];
  const ageRestrictedVideos: PlaylistVideoItem[] = [];
  const seen = new Set<string>();
  const seenAgeRestricted = new Set<string>();
  const excludedVideoIds = new Set<string>();
  let skippedInvalid = 0;
  let excludedPrivateDeleted = 0;
  let excludedNotEmbeddable = 0;
  let excludedMissing = 0;
  let excludedAgeRestricted = 0;
  let excludedVerificationFailed = 0;
  let pageToken: string | undefined;
  let hasMore = false;
  let truncatedByLimit = false;

  do {
    const body = await youtubeGet({
      apiKey: params.apiKey,
      path: 'playlistItems',
      query: {
        part: 'snippet,contentDetails',
        playlistId: params.playlistId,
        maxResults: 50,
        pageToken,
      },
      fetchImpl: params.fetchImpl,
      onAttempt: params.onApiAttempt,
    });

    const items = Array.isArray(body.items) ? body.items : [];
    const pageCandidates: Candidate[] = [];

    for (const raw of items) {
      const item = raw as Record<string, unknown>;
      const contentDetails = item.contentDetails as
        | Record<string, unknown>
        | undefined;
      const snippet = item.snippet as Record<string, unknown> | undefined;
      const resourceId = snippet?.resourceId as
        | Record<string, unknown>
        | undefined;
      const videoId =
        (typeof contentDetails?.videoId === 'string'
          ? contentDetails.videoId
          : null) ||
        (typeof resourceId?.videoId === 'string' ? resourceId.videoId : null);

      if (!isValidVideoId(videoId)) {
        skippedInvalid += 1;
        continue;
      }
      if (seen.has(videoId)) {
        skippedInvalid += 1;
        continue;
      }
      seen.add(videoId);

      const title =
        typeof snippet?.title === 'string' && snippet.title
          ? snippet.title
          : `YouTube video · ${videoId}`;

      if (isPlaceholderTitle(title)) {
        excludedPrivateDeleted += 1;
        excludedVideoIds.add(videoId);
        continue;
      }

      pageCandidates.push({
        youtubeVideoId: videoId,
        title,
        thumbnailUrl: pickThumbnail(snippet),
        position:
          typeof snippet?.position === 'number'
            ? snippet.position
            : seen.size - 1,
        publishedAt:
          typeof snippet?.publishedAt === 'string' ? snippet.publishedAt : null,
        playlistId: params.playlistId,
      });
    }

    if (pageCandidates.length > 0) {
      const validated = await validatePlayableVideos({
        apiKey: params.apiKey,
        candidates: pageCandidates,
        fetchImpl: params.fetchImpl,
        onApiAttempt: params.onApiAttempt,
      });
      excludedPrivateDeleted += validated.excludedPrivateDeleted;
      excludedNotEmbeddable += validated.excludedNotEmbeddable;
      excludedMissing += validated.excludedMissing;
      excludedAgeRestricted += validated.excludedAgeRestricted;
      excludedVerificationFailed += validated.excludedVerificationFailed;

      const playableIds = new Set(
        validated.playable.map((v) => v.youtubeVideoId),
      );
      for (const candidate of pageCandidates) {
        if (!playableIds.has(candidate.youtubeVideoId)) {
          excludedVideoIds.add(candidate.youtubeVideoId);
        }
      }

      for (const video of validated.ageRestricted) {
        if (seenAgeRestricted.has(video.youtubeVideoId)) continue;
        seenAgeRestricted.add(video.youtubeVideoId);
        ageRestrictedVideos.push(video);
      }

      for (const video of validated.playable) {
        if (playable.length >= params.maxVideos) {
          truncatedByLimit = true;
          break;
        }
        playable.push(video);
      }
    }

    pageToken =
      typeof body.nextPageToken === 'string' ? body.nextPageToken : undefined;
    if (playable.length >= params.maxVideos) {
      truncatedByLimit = truncatedByLimit || Boolean(pageToken);
      hasMore = Boolean(pageToken);
      break;
    }
    hasMore = Boolean(pageToken);
  } while (pageToken);

  return {
    playlistId: params.playlistId,
    videos: playable,
    ageRestrictedVideos,
    ageRestrictedIds: [...seenAgeRestricted],
    fetchedCount: playable.length,
    hasMore,
    truncatedByLimit,
    skippedInvalid,
    excludedPrivateDeleted,
    excludedNotEmbeddable,
    excludedMissing,
    excludedAgeRestricted,
    excludedVerificationFailed,
    excludedVideoIds: [...excludedVideoIds],
    fromCache: false,
  };
}
