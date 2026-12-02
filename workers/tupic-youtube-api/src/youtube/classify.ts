import { isPlaceholderTitle } from './ids';

export type ClassifyVerdict =
  | { verdict: 'verificationFailed' }
  | {
      verdict: 'unavailable';
      reason: 'private_or_deleted' | 'not_embeddable';
      title?: string;
    }
  | {
      verdict: 'ageRestricted';
      title: string;
      thumbnailUrl: string | null;
      channelTitle: string | null;
    }
  | {
      verdict: 'allowed';
      title: string;
      thumbnailUrl: string | null;
      channelTitle: string | null;
    };

function pickThumbnail(
  snippet: Record<string, unknown> | undefined,
): string | null {
  const thumbs =
    (snippet?.thumbnails as Record<string, { url?: string }> | undefined) || {};
  return (
    thumbs.medium?.url || thumbs.high?.url || thumbs.default?.url || null
  );
}

/**
 * Port of server/src/youtube.js classifyVideoItem.
 * madeForKids is intentionally ignored.
 */
export function classifyVideoItem(
  item: Record<string, unknown> | null | undefined,
  fallbackTitle: string,
): ClassifyVerdict {
  if (!item || typeof item !== 'object') {
    return { verdict: 'verificationFailed' };
  }

  const status = item.status as Record<string, unknown> | undefined;
  if (!status || typeof status !== 'object') {
    return { verdict: 'verificationFailed' };
  }
  if (typeof status.privacyStatus !== 'string') {
    return { verdict: 'verificationFailed' };
  }
  if (typeof status.embeddable !== 'boolean') {
    return { verdict: 'verificationFailed' };
  }

  const contentDetails = item.contentDetails as
    | Record<string, unknown>
    | undefined;
  if (!contentDetails || typeof contentDetails !== 'object') {
    return { verdict: 'verificationFailed' };
  }

  const snippet = item.snippet as Record<string, unknown> | undefined;
  const title =
    typeof snippet?.title === 'string' && snippet.title
      ? snippet.title
      : fallbackTitle;

  if (isPlaceholderTitle(title) || status.privacyStatus !== 'public') {
    return { verdict: 'unavailable', reason: 'private_or_deleted', title };
  }
  if (status.embeddable !== true) {
    return { verdict: 'unavailable', reason: 'not_embeddable', title };
  }

  const contentRating = contentDetails.contentRating as
    | { ytRating?: string }
    | undefined;
  const ytRating = contentRating?.ytRating;
  const channelTitle =
    typeof snippet?.channelTitle === 'string' && snippet.channelTitle
      ? snippet.channelTitle
      : null;

  if (ytRating === 'ytAgeRestricted') {
    return {
      verdict: 'ageRestricted',
      title,
      thumbnailUrl: pickThumbnail(snippet),
      channelTitle,
    };
  }

  return {
    verdict: 'allowed',
    title,
    thumbnailUrl: pickThumbnail(snippet),
    channelTitle,
  };
}

export { pickThumbnail };
