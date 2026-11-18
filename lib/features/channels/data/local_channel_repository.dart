import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/plan_limits.dart';
import '../../../core/storage/recoverable_json_list.dart';
import '../../../core/storage/storage_health.dart';
import '../../../core/utils/serial_task_queue.dart';
import '../../../shared/models/play_order.dart';
import '../../../shared/models/tupic_channel.dart';
import '../../../shared/models/video_item.dart';
import '../../../shared/repositories/channel_repository.dart';

const _channelsKey = 'tupic_user_channels_v1';

/// Previous valid channel payload, kept for recovery (same policy as content).
const channelsBackupKey = 'tupic_user_channels_v1_backup';
const _lastSelectedKey = 'tupic_last_selected_channel_id';

const _accentPalette = <int>[
  0xFF6B4C9A,
  0xFF4A6FA5,
  0xFF3D5A4C,
  0xFF8A5A4A,
  0xFF5A4A6A,
  0xFF3A6A8A,
];

/// Persists user channels in SharedPreferences as JSON.
/// A corrupt payload is restored from the backup key when possible; otherwise
/// reads return empty and writes are refused so the original is preserved.
class LocalChannelRepository implements ChannelRepository {
  LocalChannelRepository({
    SharedPreferences? prefs,
    this.freeMaxChannels = PlanLimits.freeMaxChannels,
    Random? random,
    StorageHealth? storageHealth,
  }) : _prefsOverride = prefs,
       _random = random ?? Random(),
       _storageHealth = storageHealth;

  final SharedPreferences? _prefsOverride;
  final StorageHealth? _storageHealth;
  final int freeMaxChannels;
  final Random _random;
  SharedPreferences? _cachedPrefs;

  /// Serializes every read-modify-write so concurrent calls cannot lose
  /// updates or bypass the duplicate / limit checks.
  final SerialTaskQueue _queue = SerialTaskQueue();

  Future<SharedPreferences> _prefs() async {
    return _cachedPrefs ??=
        _prefsOverride ?? await SharedPreferences.getInstance();
  }

  /// True when the last read could not decode the payload at all.
  /// While set, [_save] refuses to write so the original bytes are kept.
  bool _corrupt = false;

  /// Raw list entries that could not be parsed into [TupicChannel] on the last
  /// read. They are written back unchanged so a save never drops them.
  List<Object?> _unparsedItems = const [];

  bool _recoveredFromBackup = false;

  /// True once the channel store was restored from its backup this session.
  bool get recoveredFromBackup => _recoveredFromBackup;

  @override
  Future<List<TupicChannel>> getChannels() => _queue.run(_readChannels);

  Future<List<TupicChannel>> _readChannels() async {
    final prefs = await _prefs();
    final result = await readJsonListWithRecovery(
      prefs,
      key: _channelsKey,
      backupKey: channelsBackupKey,
      logTag: 'LocalChannelRepository',
    );
    final decoded = result.items;
    if (result.restoredFromBackup) {
      _recoveredFromBackup = true;
      _storageHealth?.reportRestored(_channelsKey);
    } else if (decoded == null) {
      _storageHealth?.reportBlocked(_channelsKey);
    } else {
      _storageHealth?.reportHealthy(_channelsKey);
    }
    if (decoded == null) {
      _markCorrupt();
      return const [];
    }

    final channels = <TupicChannel>[];
    final unparsed = <Object?>[];
    for (final item in decoded) {
      TupicChannel? channel;
      if (item is Map) {
        channel = TupicChannel.fromJson(
          item.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
      if (channel != null) {
        channels.add(channel);
      } else {
        unparsed.add(item);
      }
    }
    _corrupt = false;
    _unparsedItems = List.unmodifiable(unparsed);
    if (unparsed.isNotEmpty) {
      debugPrint(
        'LocalChannelRepository: preserving ${unparsed.length} '
        'unparseable channel entries',
      );
    }
    channels.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return channels;
  }

  void _markCorrupt() {
    _corrupt = true;
    _unparsedItems = const [];
    debugPrint(
      'LocalChannelRepository: channel store is corrupt; '
      'writes are disabled to preserve the original payload',
    );
  }

  @override
  Future<TupicChannel?> getChannel(String id) => _queue.run(() async {
    final channels = await _readChannels();
    for (final channel in channels) {
      if (channel.id == id) return channel;
    }
    return null;
  });

  @override
  Future<String?> getLastSelectedChannelId() async {
    final prefs = await _prefs();
    return prefs.getString(_lastSelectedKey);
  }

  @override
  Future<void> setLastSelectedChannelId(String? id) =>
      _queue.run(() => _writeLastSelected(id));

  Future<void> _writeLastSelected(String? id) async {
    final prefs = await _prefs();
    if (id == null || id.isEmpty) {
      await prefs.remove(_lastSelectedKey);
    } else {
      await prefs.setString(_lastSelectedKey, id);
    }
  }

  @override
  Future<TupicChannel> createChannel({
    required String name,
    required bool isKidsChannel,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const InvalidChannelNameException();
    }
    return _queue.run(() => _create(trimmed, isKidsChannel));
  }

  Future<TupicChannel> _create(String trimmed, bool isKidsChannel) async {
    final existing = await _readChannels();
    final maxChannels = PlanLimits.isPremium
        ? PlanLimits.maxChannels(premium: true)
        : freeMaxChannels;
    if (existing.length >= maxChannels) {
      throw ChannelLimitExceededException(maxChannels);
    }

    final channel = TupicChannel(
      id: 'ch_${DateTime.now().microsecondsSinceEpoch}_${_random.nextInt(9999)}',
      name: trimmed,
      isKidsChannel: isKidsChannel,
      videoCount: 0,
      accentColor: ColorSeed(
        _accentPalette[existing.length % _accentPalette.length],
      ),
      createdAt: DateTime.now(),
      playOrder: PlayOrder.oldestAdded,
      coverLabel: isKidsChannel ? 'KIDS' : 'CH',
    );

    final next = [...existing, channel];
    await _save(next);
    await _writeLastSelected(channel.id);
    return channel;
  }

  @override
  Future<TupicChannel> renameChannel({
    required String id,
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const InvalidChannelNameException();
    }
    return _update(id, (channel) => channel.copyWith(name: trimmed));
  }

  @override
  Future<TupicChannel> updatePlayOrder({
    required String id,
    required PlayOrder playOrder,
  }) {
    return _update(id, (channel) => channel.copyWith(playOrder: playOrder));
  }

  @override
  Future<TupicChannel> updateVideoCount({
    required String id,
    required int videoCount,
  }) {
    return _update(
      id,
      (channel) =>
          channel.copyWith(videoCount: videoCount < 0 ? 0 : videoCount),
    );
  }

  @override
  Future<void> deleteChannel(String id) => _queue.run(() async {
    final existing = await _readChannels();
    final next = existing.where((channel) => channel.id != id).toList();
    await _save(next);

    final lastSelected = await getLastSelectedChannelId();
    if (lastSelected == id) {
      await _writeLastSelected(next.isEmpty ? null : next.last.id);
    }
  });

  Future<TupicChannel> _update(
    String id,
    TupicChannel Function(TupicChannel channel) transform,
  ) => _queue.run(() async {
    final existing = await _readChannels();
    final index = existing.indexWhere((channel) => channel.id == id);
    if (index < 0) {
      throw ChannelNotFoundException(id);
    }
    final updated = transform(existing[index]);
    final next = [...existing];
    next[index] = updated;
    await _save(next);
    return updated;
  });

  Future<void> _save(List<TupicChannel> channels) async {
    if (_corrupt) {
      throw const ChannelStoreCorruptException();
    }
    final prefs = await _prefs();
    final payload = jsonEncode([
      ...channels.map((channel) => channel.toJson()),
      ..._unparsedItems,
    ]);
    await writeJsonListWithBackup(
      prefs,
      key: _channelsKey,
      backupKey: channelsBackupKey,
      payload: payload,
    );
  }
}
