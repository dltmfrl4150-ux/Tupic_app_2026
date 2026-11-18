import 'dart:async';

/// Runs async tasks one at a time, in submission order.
///
/// Used by local repositories so read-modify-write sequences on
/// SharedPreferences cannot interleave and lose updates.
///
/// Re-entrant: a task that (directly or indirectly) calls [run] on the same
/// queue executes the nested task inline instead of deadlocking.
/// A failing task never blocks later tasks.
///
/// Nesting is detected per running task, not just per zone: async work a task
/// leaves behind un-awaited (timers, `unawaited` futures) inherits its zone,
/// but once that task finished such work is queued normally instead of
/// running inline alongside a later task.
///
/// Not protected against (by design): a task awaiting a future that only a
/// *later* queued task completes, or a task that never completes — both stall
/// the queue. Repositories must not do either.
class SerialTaskQueue {
  Future<void> _tail = Future<void>.value();
  final Object _zoneKey = Object();

  /// Identity of the task currently executing, or null when idle.
  Object? _activeTask;

  Future<T> run<T>(Future<T> Function() task) {
    final active = _activeTask;
    if (active != null && identical(Zone.current[_zoneKey], active)) {
      // Future.sync: a synchronous throw becomes a failed future.
      return Future.sync(task);
    }
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      final token = Object();
      _activeTask = token;
      try {
        final result = await runZoned(task, zoneValues: {_zoneKey: token});
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      } finally {
        _activeTask = null;
      }
    });
    return completer.future;
  }
}
