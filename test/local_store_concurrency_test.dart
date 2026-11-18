import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/features/content/data/local_content_repository.dart';
import 'package:tupic/shared/models/play_order.dart';
import 'package:tupic/shared/repositories/content_repository.dart';

Future<LocalContentRepository> _seeded() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final repo = LocalContentRepository(prefs: prefs);
  for (final id in ['aaaaaaaaaaa', 'bbbbbbbbbbb']) {
    await repo.addVideoSource(
      tupicChannelId: 'ch1',
      originalUrl: 'https://youtu.be/$id',
      youtubeVideoId: id,
      displayName: id,
    );
  }
  return repo;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('two concurrent video edits are both persisted', () async {
    final repo = await _seeded();
    await Future.wait([
      repo.setVideoExcluded(
        tupicChannelId: 'ch1',
        youtubeVideoId: 'aaaaaaaaaaa',
        excluded: true,
      ),
      repo.updateVideoCustomTitle(
        tupicChannelId: 'ch1',
        youtubeVideoId: 'bbbbbbbbbbb',
        customTitle: '새 제목',
      ),
    ]);

    final fresh = LocalContentRepository(
      prefs: await SharedPreferences.getInstance(),
    );
    final videos = {
      for (final v in await fresh.getVideos(tupicChannelId: 'ch1'))
        v.youtubeVideoId: v,
    };
    expect(videos['aaaaaaaaaaa']!.isExcluded, isTrue);
    expect(videos['bbbbbbbbbbb']!.customTitle, '새 제목');
  });

  test(
    'concurrent adds of different videos keep both videos and sources',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repo = LocalContentRepository();
      await Future.wait([
        for (final id in ['ccccccccccc', 'ddddddddddd', 'eeeeeeeeeee'])
          repo.addVideoSource(
            tupicChannelId: 'ch1',
            originalUrl: 'https://youtu.be/$id',
            youtubeVideoId: id,
            displayName: id,
          ),
      ]);
      expect(await repo.getVideos(tupicChannelId: 'ch1'), hasLength(3));
      expect(await repo.getSources(tupicChannelId: 'ch1'), hasLength(3));
    },
  );

  test('concurrent adds of the same video store it once', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalContentRepository();
    final results = await Future.wait([
      for (var i = 0; i < 2; i++)
        repo
            .addVideoSource(
              tupicChannelId: 'ch1',
              originalUrl: 'https://youtu.be/fffffffffff',
              youtubeVideoId: 'fffffffffff',
              displayName: 'F',
            )
            .then<Object>((s) => s)
            .catchError((Object e) => e),
    ]);
    expect(results.whereType<DuplicateVideoException>(), hasLength(1));
    expect(await repo.getVideos(tupicChannelId: 'ch1'), hasLength(1));
    expect(await repo.getSources(tupicChannelId: 'ch1'), hasLength(1));
  });

  test('a failing write does not block later writes', () async {
    final repo = await _seeded();
    final failing = repo.setVideoExcluded(
      tupicChannelId: 'ch1',
      youtubeVideoId: 'missing0000',
      excluded: true,
    );
    final next = repo.setVideoExcluded(
      tupicChannelId: 'ch1',
      youtubeVideoId: 'aaaaaaaaaaa',
      excluded: true,
    );
    await expectLater(failing, throwsA(isA<ContentSourceNotFoundException>()));
    await next;
    expect(await repo.countActiveVideos('ch1'), 1);
  });

  test('concurrent channel edits are both persisted', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalChannelRepository(prefs: prefs);
    final channel = await repo.createChannel(name: '채널', isKidsChannel: true);

    await Future.wait([
      repo.renameChannel(id: channel.id, name: '바뀐 이름'),
      repo.updatePlayOrder(id: channel.id, playOrder: PlayOrder.shuffle),
      repo.updateVideoCount(id: channel.id, videoCount: 7),
    ]);

    final stored = (await LocalChannelRepository(
      prefs: prefs,
    ).getChannels()).single;
    expect(stored.name, '바뀐 이름');
    expect(stored.playOrder, PlayOrder.shuffle);
    expect(stored.videoCount, 7);
  });

  test('concurrent channel creates respect the channel limit', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalChannelRepository(freeMaxChannels: 1);
    final results = await Future.wait([
      for (var i = 0; i < 2; i++)
        repo
            .createChannel(name: '채널 $i', isKidsChannel: true)
            .then<Object>((c) => c)
            .catchError((Object e) => e),
    ]);
    expect(results.whereType<Exception>(), hasLength(1));
    expect(await repo.getChannels(), hasLength(1));
  });
}
