import 'package:flutter_test/flutter_test.dart';
import 'package:tupic/features/player/domain/queue_drift_policy.dart';

void main() {
  const allowed = {'aaa11111111', 'bbb22222222'};

  group('QueueDriftPolicy', () {
    test('allows queue video ids and tracks last allowed', () {
      final policy = QueueDriftPolicy();
      policy.noteIntentionalLoad('aaa11111111');
      policy.noteIntentionalLoadFinished();

      final action = policy.evaluate(
        observedVideoId: 'aaa11111111',
        allowedIds: allowed,
      );

      expect(action, isA<QueueDriftAllowed>());
      expect((action as QueueDriftAllowed).videoId, 'aaa11111111');
      expect(policy.lastAllowedVideoId, 'aaa11111111');
      expect(policy.recoveryInFlight, isFalse);
    });

    test('seek-equivalent: same allowed id does not restore', () {
      final policy = QueueDriftPolicy();
      policy.noteAllowedPlaying('aaa11111111');
      policy.notePosition(42);

      final again = policy.evaluate(
        observedVideoId: 'aaa11111111',
        allowedIds: allowed,
      );
      expect(again, isA<QueueDriftAllowed>());
      expect(policy.restorePositionSeconds, 42);
    });

    test('foreign related id restores previous allowed with position', () {
      final policy = QueueDriftPolicy();
      policy.noteAllowedPlaying('aaa11111111');
      policy.notePosition(87.5);

      final action = policy.evaluate(
        observedVideoId: 'zzz99999999',
        allowedIds: allowed,
        now: DateTime(2024, 1, 1, 12),
      );

      expect(action, isA<QueueDriftRestore>());
      final restore = action as QueueDriftRestore;
      expect(restore.videoId, 'aaa11111111');
      expect(restore.startSeconds, 87.5);
      expect(policy.recoveryInFlight, isTrue);
    });

    test('does not treat another queue id as drift', () {
      final policy = QueueDriftPolicy();
      policy.noteAllowedPlaying('aaa11111111');
      policy.notePosition(10);

      final action = policy.evaluate(
        observedVideoId: 'bbb22222222',
        allowedIds: allowed,
      );

      expect(action, isA<QueueDriftAllowed>());
      expect(policy.lastAllowedVideoId, 'bbb22222222');
      expect(policy.recoveryInFlight, isFalse);
    });

    test('ignores foreign id while intentional load is in flight', () {
      final policy = QueueDriftPolicy();
      policy.noteAllowedPlaying('aaa11111111');
      policy.noteIntentionalLoad('bbb22222222');

      expect(
        policy.evaluate(
          observedVideoId: 'zzz99999999',
          allowedIds: allowed,
        ),
        isNull,
      );
    });

    test('ignores empty observed id', () {
      final policy = QueueDriftPolicy();
      policy.noteAllowedPlaying('aaa11111111');
      expect(
        policy.evaluate(observedVideoId: '', allowedIds: allowed),
        isNull,
      );
    });

    test('cooldown and max consecutive recoveries prevent loops', () {
      final policy = QueueDriftPolicy(
        recoveryCooldown: const Duration(seconds: 1),
        maxConsecutiveRecoveries: 2,
      );
      policy.noteAllowedPlaying('aaa11111111');
      policy.notePosition(5);

      final t0 = DateTime(2024, 1, 1, 12);
      expect(
        policy.evaluate(
          observedVideoId: 'zzz99999999',
          allowedIds: allowed,
          now: t0,
        ),
        isA<QueueDriftRestore>(),
      );

      // Still recovering — no second restore.
      expect(
        policy.evaluate(
          observedVideoId: 'zzz99999999',
          allowedIds: allowed,
          now: t0.add(const Duration(milliseconds: 100)),
        ),
        isNull,
      );

      // Simulate restore completing then drifting again after cooldown.
      policy.noteAllowedPlaying('aaa11111111');
      expect(
        policy.evaluate(
          observedVideoId: 'yyy88888888',
          allowedIds: allowed,
          now: t0.add(const Duration(seconds: 2)),
        ),
        isA<QueueDriftRestore>(),
      );

      policy.noteAllowedPlaying('aaa11111111');
      // Third consecutive foreign after two recoveries — blocked by max.
      // consecutiveRecoveries resets on noteAllowedPlaying, so max applies
      // only to recoveries without a successful allowed play in between.
      // Re-run without noteAllowedPlaying clearing the counter:
      policy.consecutiveRecoveries = 2;
      policy.recoveryInFlight = false;
      policy.lastRecoveryAt = t0.add(const Duration(seconds: 2));
      expect(
        policy.evaluate(
          observedVideoId: 'xxx77777777',
          allowedIds: allowed,
          now: t0.add(const Duration(seconds: 4)),
        ),
        isNull,
      );
    });

    test('uses expectedVideoId when lastAllowed is missing', () {
      final policy = QueueDriftPolicy();
      policy.noteIntentionalLoad('bbb22222222');
      policy.noteIntentionalLoadFinished();

      final action = policy.evaluate(
        observedVideoId: 'zzz99999999',
        allowedIds: allowed,
        now: DateTime(2024, 6, 1),
      );
      expect(action, isA<QueueDriftRestore>());
      expect((action as QueueDriftRestore).videoId, 'bbb22222222');
    });

    test('kids and general share the same allowed-set policy', () {
      // Policy is intentionally channel-mode agnostic: only allowedIds matter.
      final policy = QueueDriftPolicy();
      policy.noteAllowedPlaying('aaa11111111');
      policy.notePosition(3);
      expect(
        policy.evaluate(
          observedVideoId: 'foreign0001',
          allowedIds: allowed,
          now: DateTime(2024, 1, 1),
        ),
        isA<QueueDriftRestore>(),
      );
    });
  });
}
