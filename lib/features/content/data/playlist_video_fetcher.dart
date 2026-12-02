import '../../../shared/models/entitlements_models.dart';
import '../../../shared/models/playlist_fetch_models.dart';

/// Fetches playlist videos for STEP 4A (local proxy / Cloudflare Worker / test doubles).
abstract class PlaylistVideoFetcher {
  Future<PlaylistFetchResult> fetchPlaylist({
    required String playlistId,
    required int maxVideos,
    bool forceRefresh = false,
    String? idempotencyKey,
  });

  /// Server-authoritative plan + monthly usage (Worker only).
  Future<EntitlementsSnapshot> fetchEntitlements();

  /// Re-validates existing local video IDs via the proxy `videos.list` path.
  Future<VideoValidationResult> validateVideoIds(List<String> youtubeVideoIds);

  /// Resolves a creator channel to its uploads playlist (channels.list).
  Future<ResolvedYoutubeChannel> resolveChannel({
    String? channelId,
    String? handle,
    String? username,
    String? customName,
  });
}
