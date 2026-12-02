import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/features/content/data/local_content_repository.dart';
import 'package:tupic/features/content/data/playlist_video_fetcher.dart';
import 'package:tupic/features/content/presentation/content_controller.dart';
import 'package:tupic/shared/models/channel_video.dart';
import 'package:tupic/shared/models/content_enums.dart';
import 'package:tupic/shared/models/entitlements_models.dart';
import 'package:tupic/shared/models/playlist_fetch_models.dart';
import 'package:tupic/shared/models/youtube_url_parse_result.dart';

/// Module: kids/general age-restriction paths. Existing: this file. §10 tests.
class _FakeFetcher implements PlaylistVideoFetcher {
  _FakeFetcher({
    required this.validation,
    this.playlistResult,
  });

  final VideoValidationResult validation;
  final PlaylistFetchResult? playlistResult;
  int validateCalls = 0;

  @override
  Future<PlaylistFetchResult> fetchPlaylist({
    required String playlistId,
    required int maxVideos,
    bool forceRefresh = false,
    String? idempotencyKey,
  }) async {
    return playlistResult ??
        PlaylistFetchResult(
          playlistId: playlistId,
          videos: const [],
          hasMore: false,
          truncatedByLimit: false,
          skippedInvalid: 0,
        );
  }

  @override
  Future<EntitlementsSnapshot> fetchEntitlements() async {
    return const EntitlementsSnapshot(
      uid: 'test',
      plan: 'FREE',
      monthKey: '2026-04',
      usageTimezone: 'Asia/Seoul',
      playlistImportsPerMonth: 2,
      maxVideosPerImport: 50,
      playlistImportsUsed: 0,
      playlistImportsRemaining: 2,
    );
  }

  @override
  Future<VideoValidationResult> validateVideoIds(
    List<String> youtubeVideoIds,
  ) async {
    validateCalls += 1;
    return validation;
  }

  @override
  Future<ResolvedYoutubeChannel> resolveChannel({
    String? channelId,
    String? handle,
    String? username,
    String? customName,
  }) async {
    return ResolvedYoutubeChannel(
      channelId: channelId ?? 'UCxxxxxxxxxxxxxxxxxxxxxx',
      title: 'Fake Channel',
      uploadsPlaylistId: 'UUxxxxxxxxxxxxxxxxxxxxxx',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<(LocalContentRepository, LocalChannelRepository, String)> channel({
    required bool kids,
  }) async {
    final contentRepo = LocalContentRepository();
    final channelRepo = LocalChannelRepository();
    final created = await channelRepo.createChannel(
      name: kids ? 'Kids' : 'General',
      isKidsChannel: kids,
    );
    return (contentRepo, channelRepo, created.id);
  }

  test('kids + single video registers without proxy validate', () async {
    final (contentRepo, channelRepo, channelId) = await channel(kids: true);
    final fetcher = _FakeFetcher(
      validation: const VideoValidationResult(
        playableIds: [],
        unplayableIds: [],
      ),
    );
    final controller = ContentController(
      contentRepository: contentRepo,
      channelRepository: channelRepo,
      playlistFetcher: fetcher,
    );

    await controller.addParsedContent(
      channelId: channelId,
      parsed: const YoutubeParsedVideo(
        videoId: 'abcdefghijk',
        originalUrl: 'https://youtu.be/abcdefghijk',
      ),
      displayName: 'OK',
    );

    expect(fetcher.validateCalls, 0);
    final videos = await contentRepo.getVideos(tupicChannelId: channelId);
    expect(videos, hasLength(1));
    expect(videos.single.thumbnailUrl, ChannelVideo.defaultThumbnailUrl('abcdefghijk'));
    expect(videos.single.metadataStatus, MetadataStatus.unresolved);
    controller.dispose();
  });

  test('kids + age-restricted single video allowed (no TUPICK age gate)', () async {
    final (contentRepo, channelRepo, channelId) = await channel(kids: true);
    final fetcher = _FakeFetcher(
      validation: const VideoValidationResult(
        playableIds: [],
        unplayableIds: ['abcdefghijk'],
        ageRestrictedIds: ['abcdefghijk'],
        excludedAgeRestricted: 1,
      ),
    );
    final controller = ContentController(
      contentRepository: contentRepo,
      channelRepository: channelRepo,
      playlistFetcher: fetcher,
    );

    await controller.addParsedContent(
      channelId: channelId,
      parsed: const YoutubeParsedVideo(
        videoId: 'abcdefghijk',
        originalUrl: 'https://youtu.be/abcdefghijk',
      ),
      displayName: 'Restricted',
    );
    expect(fetcher.validateCalls, 0);
    expect(await contentRepo.getVideos(tupicChannelId: channelId), hasLength(1));
    controller.dispose();
  });

  test('general + single video registers', () async {
    final (contentRepo, channelRepo, channelId) = await channel(kids: false);
    final fetcher = _FakeFetcher(
      validation: const VideoValidationResult(
        playableIds: [],
        unplayableIds: [],
      ),
    );
    final controller = ContentController(
      contentRepository: contentRepo,
      channelRepository: channelRepo,
      playlistFetcher: fetcher,
    );

    await controller.addParsedContent(
      channelId: channelId,
      parsed: const YoutubeParsedVideo(
        videoId: 'abcdefghijk',
        originalUrl: 'https://youtu.be/abcdefghijk',
      ),
      displayName: 'OK',
    );
    expect(await contentRepo.getVideos(tupicChannelId: channelId), hasLength(1));
    controller.dispose();
  });

  test('previewSingleVideo is local provisional (no validate)', () async {
    final (contentRepo, channelRepo, channelId) = await channel(kids: true);
    final fetcher = _FakeFetcher(
      validation: const VideoValidationResult(
        playableIds: [],
        unplayableIds: [],
      ),
    );
    final controller = ContentController(
      contentRepository: contentRepo,
      channelRepository: channelRepo,
      playlistFetcher: fetcher,
    );

    final meta = await controller.previewSingleVideo(
      channelId: channelId,
      youtubeVideoId: 'pEx5entLOF0',
    );
    expect(fetcher.validateCalls, 0);
    expect(meta.youtubeVideoId, 'pEx5entLOF0');
    expect(meta.title, ChannelVideo.provisionalTitle('pEx5entLOF0'));
    expect(meta.thumbnailUrl, ChannelVideo.defaultThumbnailUrl('pEx5entLOF0'));
    controller.dispose();
  });

  test('kids playlist includes age-restricted when proxy returns them', () async {
    final (contentRepo, channelRepo, channelId) = await channel(kids: true);
    final playlist = await contentRepo.addPlaylistSource(
      tupicChannelId: channelId,
      originalUrl: 'https://www.youtube.com/playlist?list=PLmix',
      youtubePlaylistId: 'PLmix',
      displayName: 'Mix',
    );

    final fetcher = _FakeFetcher(
      validation: const VideoValidationResult(
        playableIds: [],
        unplayableIds: [],
      ),
      playlistResult: PlaylistFetchResult(
        playlistId: 'PLmix',
        videos: const [
          PlaylistVideoItem(
            youtubeVideoId: 'allowed00001',
            title: 'Allowed',
            position: 0,
          ),
        ],
        hasMore: false,
        truncatedByLimit: false,
        skippedInvalid: 0,
        excludedAgeRestricted: 2,
        ageRestrictedIds: const ['age00000001', 'age00000002'],
        ageRestrictedVideos: const [
          PlaylistVideoItem(
            youtubeVideoId: 'age00000001',
            title: 'Age 1',
            position: 1,
          ),
          PlaylistVideoItem(
            youtubeVideoId: 'age00000002',
            title: 'Age 2',
            position: 2,
          ),
        ],
        excludedVideoIds: const ['age00000001', 'age00000002'],
      ),
    );

    final controller = ContentController(
      contentRepository: contentRepo,
      channelRepository: channelRepo,
      playlistFetcher: fetcher,
    );

    final report = await controller.fetchPlaylistVideos(
      channelId: channelId,
      sourceId: playlist.id,
    );

    expect(report.importedCount, 3);
    expect(report.excludedAgeRestricted, 0);
    final videos = await contentRepo.getVideos(tupicChannelId: channelId);
    expect(
      videos.map((v) => v.youtubeVideoId).toSet(),
      {'allowed00001', 'age00000001', 'age00000002'},
    );
    controller.dispose();
  });

  test('general playlist includes age-restricted', () async {
    final (contentRepo, channelRepo, channelId) = await channel(kids: false);
    final playlist = await contentRepo.addPlaylistSource(
      tupicChannelId: channelId,
      originalUrl: 'https://www.youtube.com/playlist?list=PLmix',
      youtubePlaylistId: 'PLmix',
      displayName: 'Mix',
    );

    final fetcher = _FakeFetcher(
      validation: const VideoValidationResult(
        playableIds: [],
        unplayableIds: [],
      ),
      playlistResult: PlaylistFetchResult(
        playlistId: 'PLmix',
        videos: const [
          PlaylistVideoItem(
            youtubeVideoId: 'allowed00001',
            title: 'Allowed',
            position: 0,
          ),
        ],
        hasMore: false,
        truncatedByLimit: false,
        skippedInvalid: 0,
        excludedAgeRestricted: 1,
        ageRestrictedIds: const ['age00000001'],
        ageRestrictedVideos: const [
          PlaylistVideoItem(
            youtubeVideoId: 'age00000001',
            title: 'Age 1',
            position: 1,
          ),
        ],
        excludedVideoIds: const ['age00000001'],
      ),
    );

    final controller = ContentController(
      contentRepository: contentRepo,
      channelRepository: channelRepo,
      playlistFetcher: fetcher,
    );

    final report = await controller.fetchPlaylistVideos(
      channelId: channelId,
      sourceId: playlist.id,
    );

    expect(report.importedCount, 2);
    expect(report.excludedAgeRestricted, 0);
    final videos = await contentRepo.getVideos(tupicChannelId: channelId);
    expect(
      videos.map((v) => v.youtubeVideoId).toSet(),
      {'allowed00001', 'age00000001'},
    );
    controller.dispose();
  });
}
