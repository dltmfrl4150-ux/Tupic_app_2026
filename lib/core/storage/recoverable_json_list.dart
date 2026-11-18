import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Outcome of [readJsonListWithRecovery].
class JsonListReadResult {
  const JsonListReadResult._(this.items, {this.restoredFromBackup = false});

  /// Decoded list entries (raw JSON values). Null when the stored payload is
  /// unusable and no valid backup exists; callers must refuse writes.
  final List<Object?>? items;

  /// True when [items] came from the backup key because the primary was corrupt.
  final bool restoredFromBackup;

  bool get isCorrupt => items == null;
}

/// Suffix for keys holding quarantined corrupt payloads:
/// `<primaryKey>_corrupt_<microseconds>`. Never overwritten or removed.
String quarantineKeyFor(String primaryKey, DateTime now) =>
    '${primaryKey}_corrupt_${now.microsecondsSinceEpoch}';

List<Object?>? tryDecodeJsonList(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    return decoded is List ? decoded : null;
  } catch (_) {
    return null;
  }
}

/// Reads a JSON list from [key] with the shared local recovery policy:
///
/// * primary missing or empty string → empty list (nothing to recover).
/// * primary decodes to a list → used as-is; the backup is ignored and left
///   untouched, even when it is also valid.
/// * primary corrupt, backup decodes to a list → the corrupt primary is copied
///   to a quarantine key first, then the backup payload is written to [key].
///   If the quarantine copy cannot be written, nothing is changed and the
///   store is reported corrupt.
/// * primary corrupt and backup missing or corrupt → corrupt; nothing written.
Future<JsonListReadResult> readJsonListWithRecovery(
  SharedPreferences prefs, {
  required String key,
  required String backupKey,
  required String logTag,
}) async {
  final raw = prefs.getString(key);
  if (raw == null || raw.isEmpty) return const JsonListReadResult._([]);

  final primary = tryDecodeJsonList(raw);
  if (primary != null) return JsonListReadResult._(primary);

  final backupRaw = prefs.getString(backupKey);
  final backup = tryDecodeJsonList(backupRaw);
  if (backup == null) {
    debugPrint(
      '$logTag: $key is corrupt and no usable backup exists; '
      'writes are disabled to preserve the original payload',
    );
    return const JsonListReadResult._(null);
  }

  // Clock resolution can repeat a timestamp; never overwrite an earlier
  // quarantined payload.
  final baseQuarantineKey = quarantineKeyFor(key, DateTime.now());
  var quarantineKey = baseQuarantineKey;
  for (var n = 1; prefs.containsKey(quarantineKey); n++) {
    quarantineKey = '${baseQuarantineKey}_$n';
  }
  final quarantined = await prefs.setString(quarantineKey, raw);
  if (!quarantined) {
    debugPrint('$logTag: could not quarantine corrupt $key; leaving it as-is');
    return const JsonListReadResult._(null);
  }
  await prefs.setString(key, backupRaw!);
  debugPrint(
    '$logTag: restored $key from backup; original kept at $quarantineKey',
  );
  return JsonListReadResult._(backup, restoredFromBackup: true);
}

/// Writes [payload] to [key], first copying the current value to [backupKey].
///
/// The backup is only replaced when the current value decodes to a JSON list,
/// so an unreadable payload can never overwrite the last restorable state.
Future<void> writeJsonListWithBackup(
  SharedPreferences prefs, {
  required String key,
  required String backupKey,
  required String payload,
}) async {
  final previous = prefs.getString(key);
  if (tryDecodeJsonList(previous) != null) {
    await prefs.setString(backupKey, previous!);
  }
  await prefs.setString(key, payload);
}
