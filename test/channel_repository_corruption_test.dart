import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/shared/repositories/channel_repository.dart';

const _key = 'tupic_user_channels_v1';

Map<String, dynamic> _channelJson(String id, String name, {int day = 1}) => {
  'id': id,
  'name': name,
  'isKidsChannel': true,
  'videoCount': 0,
  'accentColor': 0xFF6B4C9A,
  'createdAt': '2026-11-${day.toString().padLeft(2, '0')}T00:00:00.000',
  'playOrder': 'oldestAdded',
  'coverLabel': 'KIDS',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'corrupt payload: read survives, write refuses and keeps original',
    () async {
      SharedPreferences.setMockInitialValues({_key: '{not-json'});
      final prefs = await SharedPreferences.getInstance();
      final repo = LocalChannelRepository(prefs: prefs);

      expect(await repo.getChannels(), isEmpty);
      await expectLater(
        repo.createChannel(name: '새 채널', isKidsChannel: true),
        throwsA(isA<ChannelStoreCorruptException>()),
      );
      expect(prefs.getString(_key), '{not-json');
    },
  );

  test('non-list JSON payload is treated as corrupt, not empty', () async {
    SharedPreferences.setMockInitialValues({_key: '{"id":"x"}'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalChannelRepository(prefs: prefs);

    expect(await repo.getChannels(), isEmpty);
    await expectLater(
      repo.createChannel(name: '새 채널', isKidsChannel: true),
      throwsA(isA<ChannelStoreCorruptException>()),
    );
    expect(prefs.getString(_key), '{"id":"x"}');
  });

  test(
    'mixed valid and unparseable items: unparseable rows survive writes',
    () async {
      final broken = {'id': 42, 'name': null, 'future': 'keep-me'};
      SharedPreferences.setMockInitialValues({
        _key: jsonEncode([
          _channelJson('ch_a', '정상 채널'),
          broken,
          'stray-string',
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = LocalChannelRepository(prefs: prefs);

      final channels = await repo.getChannels();
      expect(channels.map((c) => c.id), ['ch_a']);

      await repo.renameChannel(id: 'ch_a', name: '이름 변경');

      final stored = jsonDecode(prefs.getString(_key)!) as List;
      expect(stored, hasLength(3));
      expect(stored, contains(equals(broken)));
      expect(stored, contains('stray-string'));
      expect(
        (await LocalChannelRepository(prefs: prefs).getChannels()).single.name,
        '이름 변경',
      );
    },
  );

  test('unparseable rows do not count toward the channel limit', () async {
    SharedPreferences.setMockInitialValues({
      _key: jsonEncode([
        {'id': 1},
      ]),
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalChannelRepository(prefs: prefs, freeMaxChannels: 1);

    final created = await repo.createChannel(name: '첫 채널', isKidsChannel: true);
    final stored = jsonDecode(prefs.getString(_key)!) as List;
    expect(stored, hasLength(2));
    expect((await repo.getChannels()).single.id, created.id);
  });

  test('legacy valid payload round-trips unchanged in shape', () async {
    final legacy = [
      _channelJson('ch_a', 'A', day: 1),
      _channelJson('ch_b', 'B', day: 2),
    ];
    SharedPreferences.setMockInitialValues({_key: jsonEncode(legacy)});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalChannelRepository(prefs: prefs);

    await repo.updateVideoCount(id: 'ch_b', videoCount: 3);
    final stored = (jsonDecode(prefs.getString(_key)!) as List)
        .cast<Map<String, dynamic>>();
    expect(stored.map((e) => e['id']), ['ch_a', 'ch_b']);
    expect(stored[1]['videoCount'], 3);
    expect(stored[0].keys.toSet(), legacy[0].keys.toSet());
  });

  test('store recovers write ability once payload is valid again', () async {
    SharedPreferences.setMockInitialValues({_key: '{bad'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalChannelRepository(prefs: prefs);
    await repo.getChannels();

    await prefs.setString(_key, jsonEncode([_channelJson('ch_a', 'A')]));
    await repo.renameChannel(id: 'ch_a', name: 'AA');
    expect((await repo.getChannels()).single.name, 'AA');
  });
}
