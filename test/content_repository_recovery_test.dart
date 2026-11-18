import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/features/content/data/local_content_repository.dart';

/// Builds a valid store by using the repository itself, then returns the raw
/// primary/backup strings so tests can corrupt them selectively.
Future<Map<String, String>> _seedStore() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final repo = LocalContentRepository(prefs: prefs);
  await repo.addVideoSource(
    tupicChannelId: 'ch1',
    originalUrl: 'https://youtu.be/aaaaaaaaaaa',
    youtubeVideoId: 'aaaaaaaaaaa',
    displayName: 'A',
  );
  await repo.addVideoSource(
    tupicChannelId: 'ch1',
    originalUrl: 'https://youtu.be/bbbbbbbbbbb',
    youtubeVideoId: 'bbbbbbbbbbb',
    displayName: 'B',
  );
  return {
    for (final key in [
      sourcesKey,
      videosKey,
      sourcesBackupKey,
      videosBackupKey,
    ])
      key: prefs.getString(key)!,
  };
}

Iterable<String> _quarantineKeys(SharedPreferences prefs, String base) =>
    prefs.getKeys().where((k) => k.startsWith('${base}_corrupt_'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'corrupt videos store restores from valid backup and keeps original',
    () async {
      final seed = await _seedStore();
      SharedPreferences.setMockInitialValues({...seed, videosKey: '{broken'});
      final prefs = await SharedPreferences.getInstance();
      final repo = LocalContentRepository(prefs: prefs);

      // Backup holds the state before the last write: only video A.
      final videos = await repo.getVideos(tupicChannelId: 'ch1');
      expect(videos.map((v) => v.youtubeVideoId), ['aaaaaaaaaaa']);
      expect(repo.recoveredFromBackupKeys, contains(videosKey));

      // Original corrupt bytes are quarantined, never discarded.
      final quarantined = _quarantineKeys(prefs, videosKey).toList();
      expect(quarantined, hasLength(1));
      expect(prefs.getString(quarantined.single), '{broken');
      expect(prefs.getString(videosKey), seed[videosBackupKey]);

      // Writes work again after recovery.
      await repo.setVideoExcluded(
        tupicChannelId: 'ch1',
        youtubeVideoId: 'aaaaaaaaaaa',
        excluded: true,
      );
      expect(await repo.countActiveVideos('ch1'), 0);
    },
  );

  test('corrupt sources store restores from valid backup', () async {
    final seed = await _seedStore();
    SharedPreferences.setMockInitialValues({...seed, sourcesKey: 'not json'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalContentRepository(prefs: prefs);

    final sources = await repo.getSources(tupicChannelId: 'ch1');
    expect(sources, hasLength(1));
    expect(repo.recoveredFromBackupKeys, contains(sourcesKey));
    expect(_quarantineKeys(prefs, sourcesKey), hasLength(1));
  });

  test(
    'primary and backup both corrupt: empty read, writes refused, bytes kept',
    () async {
      SharedPreferences.setMockInitialValues({
        videosKey: '{broken',
        videosBackupKey: '{also-broken',
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = LocalContentRepository(prefs: prefs);

      expect(await repo.getVideos(), isEmpty);
      expect(repo.recoveredFromBackupKeys, isEmpty);
      await expectLater(
        repo.addVideoSource(
          tupicChannelId: 'ch1',
          originalUrl: 'https://youtu.be/ccccccccccc',
          youtubeVideoId: 'ccccccccccc',
          displayName: 'C',
        ),
        throwsA(isA<StateError>()),
      );
      expect(prefs.getString(videosKey), '{broken');
      expect(prefs.getString(videosBackupKey), '{also-broken');
      expect(_quarantineKeys(prefs, videosKey), isEmpty);
    },
  );

  test('backup that is valid JSON but not a list is not used', () async {
    SharedPreferences.setMockInitialValues({
      sourcesKey: '{broken',
      sourcesBackupKey: '{"id":"x"}',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalContentRepository(prefs: prefs);

    expect(await repo.getSources(), isEmpty);
    expect(prefs.getString(sourcesKey), '{broken');
    await expectLater(
      repo.addPlaylistSource(
        tupicChannelId: 'ch1',
        originalUrl: 'https://www.youtube.com/playlist?list=PLx',
        youtubePlaylistId: 'PLx',
        displayName: 'X',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('corrupt primary without any backup stays protected', () async {
    SharedPreferences.setMockInitialValues({videosKey: '[{'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalContentRepository(prefs: prefs);

    expect(await repo.getVideos(), isEmpty);
    await expectLater(
      repo.deleteAllForChannel('ch1'),
      throwsA(isA<StateError>()),
    );
    expect(prefs.getString(videosKey), '[{');
  });

  test('unparseable rows mixed with valid rows survive writes', () async {
    final seed = await _seedStore();
    final videos = jsonDecode(seed[videosKey]!) as List;
    final broken = {'youtubeVideoId': 7, 'note': 'future-format'};
    SharedPreferences.setMockInitialValues({
      ...seed,
      videosKey: jsonEncode([...videos, broken]),
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalContentRepository(prefs: prefs);

    expect(await repo.getVideos(tupicChannelId: 'ch1'), hasLength(2));
    await repo.setVideoExcluded(
      tupicChannelId: 'ch1',
      youtubeVideoId: 'bbbbbbbbbbb',
      excluded: true,
    );
    final stored = jsonDecode(prefs.getString(videosKey)!) as List;
    expect(stored, hasLength(3));
    expect(stored, contains(equals(broken)));
    expect(repo.recoveredFromBackupKeys, isEmpty);
  });

  test(
    'healthy store reads and writes without touching recovery keys',
    () async {
      final seed = await _seedStore();
      SharedPreferences.setMockInitialValues(seed);
      final prefs = await SharedPreferences.getInstance();
      final repo = LocalContentRepository(prefs: prefs);

      expect(await repo.countActiveVideos('ch1'), 2);
      await repo.deleteVideo(
        tupicChannelId: 'ch1',
        youtubeVideoId: 'aaaaaaaaaaa',
      );
      expect(await repo.countActiveVideos('ch1'), 1);
      expect(prefs.getString(videosBackupKey), seed[videosKey]);
      expect(repo.recoveredFromBackupKeys, isEmpty);
      expect(prefs.getKeys().where((k) => k.contains('_corrupt_')), isEmpty);
    },
  );

  test('getVideos without a channel filter works on an empty store', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalContentRepository();
    expect(await repo.getVideos(), isEmpty);
  });
}
