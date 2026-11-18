import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/features/channels/presentation/channels_controller.dart';
import 'package:tupic/features/content/data/local_content_repository.dart';
import 'package:tupic/features/player/data/local_playback_progress_repository.dart';
import 'package:tupic/shared/models/channel_playback_progress.dart';

/// Failure injection: each fake wraps the real local repository (mock prefs)
/// and throws from one deletion step without touching stored data.
class _FailingChannelRepo extends LocalChannelRepository {
  _FailingChannelRepo({super.prefs}) : super(freeMaxChannels: 5);
  bool failDelete = false;

  @override
  Future<void> deleteChannel(String id) {
    if (failDelete) return Future.error(StateError('inject: channel'));
    return super.deleteChannel(id);
  }
}

class _FailingContentRepo extends LocalContentRepository {
  _FailingContentRepo({super.prefs});
  bool failDeleteAll = false;

  @override
  Future<void> deleteAllForChannel(String tupicChannelId) {
    if (failDeleteAll) return Future.error(StateError('inject: content'));
    return super.deleteAllForChannel(tupicChannelId);
  }
}

class _FailingProgressRepo extends LocalPlaybackProgressRepository {
  _FailingProgressRepo({super.prefs});
  bool failClear = false;

  @override
  Future<void> clearProgress(String tupicChannelId) {
    if (failClear) return Future.error(StateError('inject: progress'));
    return super.clearProgress(tupicChannelId);
  }
}

class _Fixture {
  _Fixture(
    this.channels,
    this.content,
    this.progress,
    this.controller,
    this.id,
  );
  final _FailingChannelRepo channels;
  final _FailingContentRepo content;
  final _FailingProgressRepo progress;
  final ChannelsController controller;
  final String id;

  Future<bool> channelExists() async =>
      (await channels.getChannels()).any((c) => c.id == id);
  Future<int> videoCount() async =>
      (await content.getVideos(tupicChannelId: id)).length;
  Future<bool> hasProgress() async => await progress.getProgress(id) != null;
}

Future<_Fixture> _setUp() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final channels = _FailingChannelRepo(prefs: prefs);
  final content = _FailingContentRepo(prefs: prefs);
  final progress = _FailingProgressRepo(prefs: prefs);
  final controller = ChannelsController(
    repository: channels,
    contentRepository: content,
    progressRepository: progress,
  );
  final channel = await controller.createChannel(
    name: '채널',
    isKidsChannel: true,
  );
  await content.addVideoSource(
    tupicChannelId: channel.id,
    originalUrl: 'https://youtu.be/aaaaaaaaaaa',
    youtubeVideoId: 'aaaaaaaaaaa',
    displayName: 'A',
  );
  await progress.saveProgress(
    ChannelPlaybackProgress(
      tupicChannelId: channel.id,
      youtubeVideoId: 'aaaaaaaaaaa',
      positionSeconds: 12,
      updatedAt: DateTime(2026, 11, 1),
    ),
  );
  return _Fixture(channels, content, progress, controller, channel.id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('channel record delete fails: nothing is removed', () async {
    final f = await _setUp();
    f.channels.failDelete = true;

    await expectLater(f.controller.deleteChannel(f.id), throwsStateError);
    expect(await f.channelExists(), isTrue);
    expect(await f.videoCount(), 1, reason: 'content must survive');
    expect(await f.hasProgress(), isTrue, reason: 'progress must survive');
    expect(f.controller.channels.map((c) => c.id), contains(f.id));
  });

  test(
    'content cleanup fails: channel is gone, content left as orphan',
    () async {
      final f = await _setUp();
      f.content.failDeleteAll = true;

      await f.controller.deleteChannel(f.id);
      expect(await f.channelExists(), isFalse);
      expect(f.controller.channels, isEmpty, reason: 'UI list reflects delete');
      // Orphaned rows are kept (no silent data loss), not visible to the user.
      expect(await f.videoCount(), 1);
    },
  );

  test('progress cleanup fails: channel and content still removed', () async {
    final f = await _setUp();
    f.progress.failClear = true;

    await f.controller.deleteChannel(f.id);
    expect(await f.channelExists(), isFalse);
    expect(await f.videoCount(), 0);
    expect(f.controller.channels, isEmpty);
  });

  test('all steps succeed: channel, content and progress removed', () async {
    final f = await _setUp();
    await f.controller.deleteChannel(f.id);
    expect(await f.channelExists(), isFalse);
    expect(await f.videoCount(), 0);
    expect(await f.hasProgress(), isFalse);
  });

  test(
    'corrupt content store does not leave a half-deleted visible channel',
    () async {
      final f = await _setUp();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(videosKey, '{bad');
      await prefs.remove(videosBackupKey);

      await f.controller.deleteChannel(f.id);
      expect(await f.channelExists(), isFalse);
      expect(prefs.getString(videosKey), '{bad', reason: 'corrupt bytes kept');
    },
  );
}
