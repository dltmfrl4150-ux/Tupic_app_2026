import '../../../shared/models/entitlements_models.dart';
import '../../../shared/models/playlist_fetch_models.dart';
import '../../../shared/repositories/content_repository.dart';
import 'local_youtube_api_client.dart';
import 'playlist_video_fetcher.dart';
import 'stub_youtube_providers.dart';

/// Playlist provider backed by local Node proxy (debug) or Cloudflare Worker (release).
class HttpYoutubePlaylistProvider
    implements YoutubePlaylistProvider, PlaylistVideoFetcher {
  HttpYoutubePlaylistProvider({LocalYoutubeApiClient? client})
    : _client = client ?? LocalYoutubeApiClient();

  final LocalYoutubeApiClient _client;

  /// Factory used by app wiring so creation is never an implicit null path.
  factory HttpYoutubePlaylistProvider.create({
    IdTokenProvider? idTokenProvider,
  }) {
    return HttpYoutubePlaylistProvider(
      client: LocalYoutubeApiClient(idTokenProvider: idTokenProvider),
    );
  }

  @override
  Future<YoutubeProviderStatus> fetchPlaylistItems(String playlistId) async {
    try {
      await fetchPlaylist(playlistId: playlistId, maxVideos: 1);
      return const YoutubeProviderStatus(
        state: YoutubeProviderConnectionState.ready,
        message: 'Connected via YouTube API backend',
      );
    } on YoutubeApiException catch (e) {
      return YoutubeProviderStatus(
        state: YoutubeProviderConnectionState.unavailable,
        message: e.message,
      );
    }
  }

  @override
  Future<PlaylistFetchResult> fetchPlaylist({
    required String playlistId,
    required int maxVideos,
    bool forceRefresh = false,
    String? idempotencyKey,
  }) {
    return _client.fetchPlaylistVideos(
      playlistId: playlistId,
      maxVideos: maxVideos,
      forceRefresh: forceRefresh,
      idempotencyKey: idempotencyKey,
    );
  }

  @override
  Future<EntitlementsSnapshot> fetchEntitlements() {
    return _client.fetchEntitlements();
  }

  @override
  Future<VideoValidationResult> validateVideoIds(List<String> youtubeVideoIds) {
    return _client.validateVideos(youtubeVideoIds);
  }

  @override
  Future<ResolvedYoutubeChannel> resolveChannel({
    String? channelId,
    String? handle,
    String? username,
    String? customName,
  }) {
    return _client.resolveChannel(
      channelId: channelId,
      handle: handle,
      username: username,
      customName: customName,
    );
  }
}

/// Keeps stub available when proxy is disabled (release / tests without network).
class FallbackYoutubePlaylistProvider implements YoutubePlaylistProvider {
  const FallbackYoutubePlaylistProvider();

  @override
  Future<YoutubeProviderStatus> fetchPlaylistItems(String playlistId) async {
    return const StubYoutubePlaylistProvider().fetchPlaylistItems(playlistId);
  }
}
