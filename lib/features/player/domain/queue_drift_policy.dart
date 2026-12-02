/// Pure policy for detecting playback that left the TUPICK queue
/// (e.g. YouTube related / "More videos") and deciding restore targets.
///
/// Relies on the official IFrame API surface exposed by youtube_player_iframe:
/// [YoutubePlayerValue.metaData.videoId] is refreshed via `getVideoData()` when
/// the player reaches [PlayerState.playing]. Seek does not change videoId.
class QueueDriftPolicy {
  QueueDriftPolicy({
    this.recoveryCooldown = const Duration(milliseconds: 800),
    this.maxConsecutiveRecoveries = 3,
  });

  final Duration recoveryCooldown;
  final int maxConsecutiveRecoveries;

  /// Video id we intentionally loaded/cued (queue advance, playAt, restore).
  String? expectedVideoId;

  /// Last observed id that belonged to the TUPICK queue.
  String? lastAllowedVideoId;

  /// Playback position to restore for [lastAllowedVideoId].
  double restorePositionSeconds = 0;

  bool recoveryInFlight = false;
  DateTime? lastRecoveryAt;
  int consecutiveRecoveries = 0;
  bool intentionalLoadInFlight = false;

  void noteIntentionalLoad(String videoId) {
    expectedVideoId = videoId;
    intentionalLoadInFlight = true;
    // Do not clear [recoveryInFlight] here — restore also calls this, and
    // clearing early would re-trigger foreign-id restores in a loop.
  }

  void noteIntentionalLoadFinished() {
    intentionalLoadInFlight = false;
  }

  /// Track position only while on an allowed video and not recovering.
  void notePosition(double seconds) {
    if (recoveryInFlight) return;
    if (!seconds.isFinite || seconds < 0) return;
    restorePositionSeconds = seconds;
  }

  void noteAllowedPlaying(String videoId) {
    lastAllowedVideoId = videoId;
    expectedVideoId = videoId;
    intentionalLoadInFlight = false;
    recoveryInFlight = false;
    consecutiveRecoveries = 0;
  }

  /// Evaluate an observed IFrame [videoId] against [allowedIds].
  ///
  /// Returns a [QueueDriftAction] when the controller should react; otherwise
  /// null (no-op / wait).
  QueueDriftAction? evaluate({
    required String observedVideoId,
    required Set<String> allowedIds,
    DateTime? now,
  }) {
    final observed = observedVideoId.trim();
    if (observed.isEmpty) return null;

    if (allowedIds.contains(observed)) {
      noteAllowedPlaying(observed);
      return QueueDriftAction.allowed(observed);
    }

    // Foreign id while we are mid intentional load: wait for expected id.
    if (intentionalLoadInFlight) return null;

    // Already restoring — wait until the allowed id plays again.
    if (recoveryInFlight) return null;

    final target = lastAllowedVideoId ?? expectedVideoId;
    if (target == null || target.isEmpty) return null;
    if (!allowedIds.contains(target)) return null;

    final at = now ?? DateTime.now();
    if (lastRecoveryAt != null &&
        at.difference(lastRecoveryAt!) < recoveryCooldown) {
      return null;
    }
    if (consecutiveRecoveries >= maxConsecutiveRecoveries) {
      return null;
    }

    consecutiveRecoveries += 1;
    lastRecoveryAt = at;
    recoveryInFlight = true;
    expectedVideoId = target;
    intentionalLoadInFlight = true;

    final start = restorePositionSeconds.isFinite && restorePositionSeconds > 0
        ? restorePositionSeconds
        : 0.0;
    return QueueDriftAction.restore(videoId: target, startSeconds: start);
  }
}

sealed class QueueDriftAction {
  const QueueDriftAction();

  const factory QueueDriftAction.allowed(String videoId) = QueueDriftAllowed;
  const factory QueueDriftAction.restore({
    required String videoId,
    required double startSeconds,
  }) = QueueDriftRestore;
}

final class QueueDriftAllowed extends QueueDriftAction {
  const QueueDriftAllowed(this.videoId);
  final String videoId;
}

final class QueueDriftRestore extends QueueDriftAction {
  const QueueDriftRestore({
    required this.videoId,
    required this.startSeconds,
  });
  final String videoId;
  final double startSeconds;
}
