import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tupic/features/channels/data/local_channel_repository.dart';
import 'package:tupic/shared/repositories/channel_repository.dart';

const _key = 'tupic_user_channels_v1';
const _backupKey = 'tupic_user_channels_v1_backup';

Iterable<String> _quarantineKeys(SharedPreferences prefs) =>
    prefs.getKeys().where((k) => k.startsWith('${_key}_corrupt_'));

Future<SharedPreferences> _prefsWith(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// Creates two channels through the repository so primary and backup hold
/// real, previously-valid payloads.
Future<Map<String, String>> _seed() async {
  final prefs = await _prefsWith({});
  final repo = LocalChannelRepository(prefs: prefs, freeMaxChannels: 5);
  await repo.createChannel(name: 'A', isKidsChannel: true);
  await repo.createChannel(name: 'B', isKidsChannel: false);
  return {
    _key: prefs.getString(_key)!,
    _backupKey: prefs.getString(_backupKey)!,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each write keeps the previous valid payload as backup', () async {
    final prefs = await _prefsWith({});
    final repo = LocalChannelRepository(prefs: prefs, freeMaxChannels: 5);
    await repo.createChannel(name: 'A', isKidsChannel: true);
    expect(prefs.getString(_backupKey), isNull);

    final afterFirst = prefs.getString(_key);
    await repo.createChannel(name: 'B', isKidsChannel: true);
    expect(prefs.getString(_backupKey), afterFirst);

    // The backup is a restorable channel list, not just any string.
    final restored = LocalChannelRepository(
      prefs: await _prefsWith({_key: prefs.getString(_backupKey)!}),
    );
    expect((await restored.getChannels()).map((c) => c.name), ['A']);
  });

  test(
    'corrupt primary restores from valid backup and quarantines original',
    () async {
      final seed = await _seed();
      final prefs = await _prefsWith({...seed, _key: '{broken'});
      final repo = LocalChannelRepository(prefs: prefs, freeMaxChannels: 5);

      expect((await repo.getChannels()).map((c) => c.name), ['A']);
      expect(repo.recoveredFromBackup, isTrue);
      final quarantined = _quarantineKeys(prefs).single;
      expect(prefs.getString(quarantined), '{broken');
      expect(prefs.getString(_key), seed[_backupKey]);
      expect(prefs.getString(_backupKey), seed[_backupKey]);

      await repo.createChannel(name: 'C', isKidsChannel: true);
      expect((await repo.getChannels()).map((c) => c.name), ['A', 'C']);
    },
  );

  test('primary and backup both corrupt: writes refused, both kept', () async {
    final prefs = await _prefsWith({
      _key: '{broken',
      _backupKey: 'also broken',
    });
    final repo = LocalChannelRepository(prefs: prefs);

    expect(await repo.getChannels(), isEmpty);
    expect(repo.recoveredFromBackup, isFalse);
    await expectLater(
      repo.createChannel(name: 'X', isKidsChannel: true),
      throwsA(isA<ChannelStoreCorruptException>()),
    );
    expect(prefs.getString(_key), '{broken');
    expect(prefs.getString(_backupKey), 'also broken');
    expect(_quarantineKeys(prefs), isEmpty);
  });

  test('both valid: primary wins and backup is left untouched', () async {
    final seed = await _seed();
    final prefs = await _prefsWith(seed);
    final repo = LocalChannelRepository(prefs: prefs, freeMaxChannels: 5);

    expect((await repo.getChannels()).map((c) => c.name), ['A', 'B']);
    expect(repo.recoveredFromBackup, isFalse);
    expect(prefs.getString(_backupKey), seed[_backupKey]);
    expect(_quarantineKeys(prefs), isEmpty);
  });

  test('backup that is not a list is not used', () async {
    final prefs = await _prefsWith({_key: '{broken', _backupKey: '{"id":"x"}'});
    final repo = LocalChannelRepository(prefs: prefs);

    expect(await repo.getChannels(), isEmpty);
    await expectLater(
      repo.createChannel(name: 'X', isKidsChannel: true),
      throwsA(isA<ChannelStoreCorruptException>()),
    );
    expect(prefs.getString(_key), '{broken');
  });

  test('backup with unparseable rows restores those rows too', () async {
    final seed = await _seed();
    final backupRows = jsonDecode(seed[_backupKey]!) as List;
    final odd = {'id': 9, 'legacy': true};
    final prefs = await _prefsWith({
      _key: '{broken',
      _backupKey: jsonEncode([...backupRows, odd]),
    });
    final repo = LocalChannelRepository(prefs: prefs, freeMaxChannels: 5);

    expect(await repo.getChannels(), hasLength(1));
    await repo.renameChannel(
      id: (await repo.getChannels()).single.id,
      name: 'A2',
    );
    final stored = jsonDecode(prefs.getString(_key)!) as List;
    expect(stored, contains(equals(odd)));
  });

  test('legacy store without backup key keeps working', () async {
    final seed = await _seed();
    final prefs = await _prefsWith({_key: seed[_key]!});
    final repo = LocalChannelRepository(prefs: prefs, freeMaxChannels: 5);

    final channels = await repo.getChannels();
    await repo.renameChannel(id: channels.first.id, name: 'A2');
    expect(prefs.getString(_backupKey), seed[_key]);
    expect((await repo.getChannels()).first.name, 'A2');
  });
}
