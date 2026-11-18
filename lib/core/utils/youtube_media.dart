// Validation helpers for YouTube identifiers that arrive from untrusted
// sources (e.g. shared snapshots read from Firestore).
//
// Thumbnail URLs from untrusted input are never used: they are rebuilt from a
// validated video id, so the app can only request official YouTube images.

final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// Upper bound for untrusted ordering values (keeps DateTime math in range).
const int maxUntrustedManualOrder = 1 << 31;

/// True only for an 11-character YouTube video id (`[A-Za-z0-9_-]`).
bool isValidYoutubeVideoId(Object? value) =>
    value is String && _videoIdPattern.hasMatch(value);

/// Official thumbnail URL built from a video id. Never derived from input URLs.
String youtubeThumbnailUrlFor(String videoId) =>
    'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

/// Clamps an untrusted ordering value into `[0, maxUntrustedManualOrder]`.
int clampUntrustedOrder(Object? value) {
  if (value is! int) return 0;
  if (value < 0) return 0;
  return value > maxUntrustedManualOrder ? maxUntrustedManualOrder : value;
}
