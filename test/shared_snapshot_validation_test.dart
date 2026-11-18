import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tupic/features/explore/domain/shared_playback_queue.dart';
import 'package:tupic/features/explore/presentation/shared_catalog_freshness.dart';
import 'package:tupic/features/explore/presentation/shared_catalog_scope.dart';
import 'package:tupic/features/explore/presentation/shared_channel_preview_page.dart';
import 'package:tupic/features/player/presentation/widgets/player_queue_strip.dart';
import 'package:tupic/l10n/app_localizations.dart';
import 'package:tupic/shared/models/share_models.dart';
import 'package:tupic/shared/models/shared_channel_category.dart';
import 'package:tupic/shared/repositories/shared_channel_catalog_repository.dart';

const _validA = 'aaaaaaaaaa1';
const _validB = 'bbbb-bbb_b2';
const _thumbA = 'https://i.ytimg.com/vi/$_validA/hqdefault.jpg';

Map<String, dynamic> _video(Object? id, {Object? thumb, Object? order = 0}) =>
    {
      'youtubeVideoId': id,
      'title': 'Video $id',
      'thumbnailUrl': ?thumb,
      'manualOrder': order,
    };

/// Parses a raw Firestore-shaped snapshot map — the untrusted boundary.
ShareSnapshot _parse(List<Object?> videos, {bool kids = false}) {
  return ShareSnapshot.fromMap({
    'channelName': 'Forged',
    'isKidsChannel': kids,
    'playOrder': 'oldestAdded',
    'videos': videos,
  })!;
}

SharePost _post(ShareSnapshot snapshot, {int? videoCount}) => SharePost(
  id: 'p1',
  groupId: 'u1__ch',
  ownerUid: 'u1',
  version: 1,
  title: 'Forged',
  category: SharedChannelCategory.music,
  isKids: snapshot.isKidsChannel,
  videoCount: videoCount ?? snapshot.videos.length,
  snapshot: snapshot,
  createdAt: DateTime.utc(2026, 11, 1),
  status: SharePostStatus.published,
);

Future<void> _pumpPreview(WidgetTester tester, SharePost post) async {
  await tester.pumpWidget(
    SharedCatalogScope(
      catalog: MemorySharedChannelCatalogRepository(posts: [post]),
      freshness: SharedCatalogFreshness(),
      child: MaterialApp(
        locale: const Locale('ko'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SharedChannelPreviewPage(postId: 'p1'),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('youtubeVideoId validation', () {
    final bad = <Object?>[
      '',
      'short',
      'aaaaaaaaaa12', // 12 chars
      'aaaaaaaaa!1',
      "aaaa'aaaaa1", // quote
      'aaaa aaaaa1', // space
      'javascript:', // 11 chars, contains ':'
      '../../etc/p', // 11 chars, path traversal shape
      'ａaaaaaaaaa1', // full-width letter
      42,
      null,
    ];
    for (var i = 0; i < bad.length; i++) {
      test('rejects invalid id #$i (${bad[i]})', () {
        expect(_parse([_video(bad[i])]).videos, isEmpty);
      });
    }

    test('accepts letters, digits, "-" and "_"', () {
      final ids = _parse([
        _video(_validA),
        _video(_validB),
      ]).videos.map((v) => v.youtubeVideoId);
      expect(ids, [_validA, _validB]);
    });
  });

  group('thumbnailUrl never points outside YouTube image hosts', () {
    final evil = [
      'https://tracker.example/p.gif',
      'http://i.ytimg.com/vi/$_validA/hqdefault.jpg', // not https
      'https://user:pw@i.ytimg.com/vi/$_validA/hqdefault.jpg',
      'https://i.ytimg.com.evil.example/vi/$_validA/0.jpg',
      'https://i.ytimg.com:8443/vi/$_validA/0.jpg',
      'javascript:alert(1)',
      'data:image/gif;base64,R0lGODlhAQABAAAAACw=',
      'file:///etc/passwd',
      '//evil.example/x.png',
      'https://i.ytimg.com/vi/OTHERVIDEO1/hqdefault.jpg', // other video
    ];
    for (final url in evil) {
      test('replaces "$url"', () {
        final video = _parse([_video(_validA, thumb: url)]).videos.single;
        expect(video.thumbnailUrl, _thumbA);
      });
    }

    test('normal YouTube thumbnail resolves to the official URL', () {
      final video = _parse([_video(_validA, thumb: _thumbA)]).videos.single;
      expect(video.thumbnailUrl, _thumbA);
    });

    test('missing thumbnail is built from the video id', () {
      final video = _parse([_video(_validA)]).videos.single;
      expect(video.thumbnailUrl, _thumbA);
    });
  });

  group('partially / fully invalid snapshots', () {
    test('only invalid videos are dropped from playback', () {
      final snapshot = _parse([
        _video(_validA, order: 0),
        _video('bad', order: 1),
        'not-a-map',
        _video(_validB, thumb: 'https://tracker.example/x', order: 2),
      ]);
      final plan = SharedPlaybackQueue.build(_post(snapshot, videoCount: 4))!;
      expect(plan.queue.map((v) => v.youtubeVideoId), [_validA, _validB]);
      for (final v in plan.queue) {
        expect(Uri.parse(v.thumbnailUrl!).host, 'i.ytimg.com');
      }
    });

    test('all-invalid snapshot yields no playback plan', () {
      final snapshot = _parse([_video('bad'), _video(7), 'x']);
      expect(snapshot.videos, isEmpty);
      expect(SharedPlaybackQueue.build(_post(snapshot, videoCount: 3)), isNull);
    });

    test('forged huge manualOrder does not throw', () {
      final snapshot = _parse([
        _video(_validA, order: 9007199254740991),
        _video(_validB, order: -9007199254740991),
      ]);
      expect(() => SharedPlaybackQueue.build(_post(snapshot)), returnsNormally);
      expect(SharedPlaybackQueue.build(_post(snapshot))!.queue, hasLength(2));
    });
  });

  group('UI boundary', () {
    testWidgets('queue strip only requests YouTube image hosts', (
      tester,
    ) async {
      final snapshot = _parse([
        _video(_validA, thumb: 'https://tracker.example/a.gif'),
        _video(_validB, thumb: 'https://user:pw@evil.example/b.gif'),
      ]);
      final plan = SharedPlaybackQueue.build(_post(snapshot))!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 160,
              child: PlayerQueueStrip(
                videos: plan.queue,
                currentIndex: 0,
                enabled: true,
                onSelect: (_) {},
              ),
            ),
          ),
        ),
      );
      final hosts = tester
          .widgetList<Image>(find.byType(Image))
          .map((img) => img.image)
          .whereType<NetworkImage>()
          .map((n) => Uri.parse(n.url).host)
          .toSet();
      expect(hosts, {'i.ytimg.com'});
    });

    testWidgets('preview with mixed data renders and counts valid videos', (
      tester,
    ) async {
      final snapshot = _parse([
        _video(_validA, order: 0),
        _video('bad!', order: 1),
        _video(_validB, order: 9007199254740991),
      ]);
      await _pumpPreview(tester, _post(snapshot, videoCount: 3));
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('share_preview_video_$_validA')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('share_preview_video_$_validB')),
        findsOneWidget,
      );
      expect(
        find.textContaining('영상 2개'),
        findsOneWidget,
        reason: 'count shows playable videos, not the stored videoCount (3)',
      );
    });

    testWidgets('preview with all-invalid data renders with play disabled', (
      tester,
    ) async {
      final snapshot = _parse([_video('bad'), _video(null)]);
      await _pumpPreview(tester, _post(snapshot, videoCount: 2));
      expect(tester.takeException(), isNull);
      final playAll = tester.widget<ElevatedButton>(
        find.byKey(const Key('share_preview_play_all')),
      );
      expect(playAll.onPressed, isNull);
    });
  });
}
