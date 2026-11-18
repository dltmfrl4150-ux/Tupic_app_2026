import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/features/channels/presentation/channels_controller.dart';
import 'package:tupic/features/content/data/local_content_repository.dart';
import 'package:tupic/features/content/presentation/content_controller.dart';
import 'package:tupic/shared/models/channel_video.dart';
import 'package:tupic/shared/models/tupic_channel.dart';

class _FailingChannelRepo extends LocalChannelRepository {
  _FailingChannelRepo({super.prefs}) : super(freeMaxChannels: 5);
  bool failDelete = false;

  @override
  Future<void> deleteChannel(String id) {
    if (failDelete) return Future.error(StateError('inject: channel'));
    return super.deleteChannel(id);
  }
}

/// Content repo whose reads can be held open to simulate an in-flight load.
class _GatedContentRepo extends LocalContentRepository {
  _GatedContentRepo({super.prefs});
  bool failDeleteAll = false;
  Completer<void>? readGate;

  @override
  Future<List<ChannelVideo>> getVideos({String? tupicChannelId}) async {
    final gate = readGate;
    if (gate != null) await gate.future;
    return super.getVideos(tupicChannelId: tupicChannelId);
  }

  @override
  Future<void> deleteAllForChannel(String tupicChannelId) {
    if (failDeleteAll) return Future.error(StateError('inject: content'));
    return super.deleteAllForChannel(tupicChannelId);
  }
}

class _Fixture {
  _Fixture(this.channelRepo, this.contentRepo, this.channels, this.content);
  final _FailingChannelRepo channelRepo;
  final _GatedContentRepo contentRepo;
  final ChannelsController channels;
  final ContentController content;
}

Future<_Fixture> _setUp() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final channelRepo = _FailingChannelRepo(prefs: prefs);
  final contentRepo = _GatedContentRepo(prefs: prefs);
  final channels = ChannelsController(
    repository: channelRepo,
    contentRepository: contentRepo,
  );
  final content = ContentController(
    contentRepository: contentRepo,
    channelRepository: channelRepo,
    channelsController: channels,
  );
  await channels.load();
  return _Fixture(channelRepo, contentRepo, channels, content);
}

Future<TupicChannel> _channelWithVideo(
  _Fixture f,
  String name,
  String vid,
) async {
  final channel = await f.channels.createChannel(
    name: name,
    isKidsChannel: true,
  );
  await f.contentRepo.addVideoSource(
    tupicChannelId: channel.id,
    originalUrl: 'https://youtu.be/$vid',
    youtubeVideoId: vid,
    displayName: vid,
  );
  await f.content.loadChannel(channel.id);
  return channel;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('deleted channel leaves no cached videos, sources or count', () async {
    final f = await _setUp();
    final channel = await _channelWithVideo(f, 'A', 'aaaaaaaaaaa');
    expect(f.content.videosFor(channel.id), hasLength(1));

    await f.channels.deleteChannel(channel.id);
    expect(f.content.videosFor(channel.id), isEmpty);
    expect(f.content.sourcesFor(channel.id), isEmpty);
    expect(f.content.activeCountFor(channel.id), 0);
    expect(
      f.content.buildQueue(channelId: channel.id, playOrder: channel.playOrder),
      isEmpty,
    );
  });

  test('other channels keep their cache when one is deleted', () async {
    final f = await _setUp();
    final a = await _channelWithVideo(f, 'A', 'aaaaaaaaaaa');
    final b = await _channelWithVideo(f, 'B', 'bbbbbbbbbbb');

    await f.channels.deleteChannel(a.id);
    expect(f.content.videosFor(b.id).map((v) => v.youtubeVideoId), [
      'bbbbbbbbbbb',
    ]);
    expect(f.content.activeCountFor(b.id), 1);
  });

  test('failed channel delete keeps cached and stored content', () async {
    final f = await _setUp();
    final channel = await _channelWithVideo(f, 'A', 'aaaaaaaaaaa');
    f.channelRepo.failDelete = true;

    await expectLater(f.channels.deleteChannel(channel.id), throwsStateError);
    expect(f.content.videosFor(channel.id), hasLength(1));
    expect(f.content.activeCountFor(channel.id), 1);
    expect(
      await f.contentRepo.getVideos(tupicChannelId: channel.id),
      hasLength(1),
    );
  });

  test('cleanup failure: cache evicted, stored orphan rows kept', () async {
    final f = await _setUp();
    final channel = await _channelWithVideo(f, 'A', 'aaaaaaaaaaa');
    f.contentRepo.failDeleteAll = true;

    await f.channels.deleteChannel(channel.id);
    expect(f.content.videosFor(channel.id), isEmpty);
    expect(
      await f.contentRepo.getVideos(tupicChannelId: channel.id),
      hasLength(1),
    );
  });

  test(
    'in-flight load finishing after delete does not repopulate cache',
    () async {
      final f = await _setUp();
      final channel = await _channelWithVideo(f, 'A', 'aaaaaaaaaaa');
      f.contentRepo.failDeleteAll = true; // keep rows so a late read finds them

      final gate = Completer<void>();
      f.contentRepo.readGate = gate;
      final pendingLoad = f.content.loadChannel(channel.id);
      await Future<void>.delayed(Duration.zero);

      await f.channels.deleteChannel(channel.id);
      gate.complete();
      await pendingLoad;

      expect(f.content.videosFor(channel.id), isEmpty);
      expect(f.content.activeCountFor(channel.id), 0);
    },
  );

  test(
    'channel list load error does not discard caches of live channels',
    () async {
      final f = await _setUp();
      final channel = await _channelWithVideo(f, 'A', 'aaaaaaaaaaa');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('tupic_user_channels_v1', '{bad');
      await prefs.remove('tupic_user_channels_v1_backup');

      await f.channels.load(); // corrupt → empty list, store protected
      expect(f.channels.channels, isEmpty);
      expect(
        f.content.videosFor(channel.id),
        hasLength(1),
        reason: 'an unreadable list is not a deletion',
      );
    },
  );
}
