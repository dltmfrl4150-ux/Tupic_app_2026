/** YouTube playlist IDs are typically PL… / UU… / LL… / OL… etc. */
const PLAYLIST_ID_RE = /^[\w-]{10,64}$/;
const VIDEO_ID_RE = /^[\w-]{11}$/;

export function isValidPlaylistId(id: string): boolean {
  return typeof id === 'string' && PLAYLIST_ID_RE.test(id);
}

export function isValidVideoId(id: unknown): id is string {
  return typeof id === 'string' && VIDEO_ID_RE.test(id);
}

export function isPlaceholderTitle(title: unknown): boolean {
  if (typeof title !== 'string') return false;
  const t = title.trim().toLowerCase();
  return t === 'private video' || t === 'deleted video';
}
