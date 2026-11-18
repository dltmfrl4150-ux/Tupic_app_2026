import 'package:flutter/widgets.dart';

/// App-wide view of local storage integrity, fed by local repositories.
///
/// * restored: a store was rebuilt from its backup (latest change may be
///   missing). The user can acknowledge the notice.
/// * blocked: a store is corrupt with no usable backup; writes are refused so
///   the original payload is preserved. Clears only when the store reads
///   cleanly again — never by user action (no reset is offered).
class StorageHealth extends ChangeNotifier {
  final Set<String> _restoredKeys = {};
  final Set<String> _blockedKeys = {};

  Set<String> get restoredKeys => Set.unmodifiable(_restoredKeys);
  Set<String> get blockedKeys => Set.unmodifiable(_blockedKeys);
  bool get hasRestored => _restoredKeys.isNotEmpty;
  bool get hasBlocked => _blockedKeys.isNotEmpty;

  void reportRestored(String key) {
    final changed = _restoredKeys.add(key) | _blockedKeys.remove(key);
    if (changed) notifyListeners();
  }

  void reportBlocked(String key) {
    if (_blockedKeys.add(key)) notifyListeners();
  }

  void reportHealthy(String key) {
    if (_blockedKeys.remove(key)) notifyListeners();
  }

  /// Hides the "restored from backup" notice. Does not touch stored data.
  void acknowledgeRestored() {
    if (_restoredKeys.isEmpty) return;
    _restoredKeys.clear();
    notifyListeners();
  }
}

class StorageHealthScope extends InheritedNotifier<StorageHealth> {
  const StorageHealthScope({
    super.key,
    required StorageHealth health,
    required super.child,
  }) : super(notifier: health);

  static StorageHealth? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<StorageHealthScope>()
        ?.notifier;
  }
}
