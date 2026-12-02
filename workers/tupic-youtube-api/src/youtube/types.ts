/** Flutter-compatible playlist fetch payload (PlaylistFetchResult.fromJson). */
export interface PlaylistVideoItem {
  youtubeVideoId: string;
  title: string;
  thumbnailUrl: string | null;
  position: number;
  publishedAt: string | null;
  playlistId: string;
  channelTitle?: string | null;
}

export interface PlaylistFetchPayload {
  playlistId: string;
  videos: PlaylistVideoItem[];
  ageRestrictedVideos: PlaylistVideoItem[];
  ageRestrictedIds: string[];
  fetchedCount: number;
  hasMore: boolean;
  truncatedByLimit: boolean;
  skippedInvalid: number;
  excludedPrivateDeleted: number;
  excludedNotEmbeddable: number;
  excludedMissing: number;
  excludedAgeRestricted: number;
  excludedVerificationFailed: number;
  excludedVideoIds: string[];
  fromCache: boolean;
}
