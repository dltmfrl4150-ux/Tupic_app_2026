import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tupic/core/utils/serial_task_queue.dart';

void main() {
  test('runs tasks one at a time in submission order', () async {
    final queue = SerialTaskQueue();
    final log = <String>[];
    Future<void> task(String name, int ms) => queue.run(() async {
      log.add('start $name');
      await Future<void>.delayed(Duration(milliseconds: ms));
      log.add('end $name');
    });
    await Future.wait([task('a', 20), task('b', 0), task('c', 5)]);
    expect(log, ['start a', 'end a', 'start b', 'end b', 'start c', 'end c']);
  });

  test('nested run on the same queue does not deadlock', () async {
    final queue = SerialTaskQueue();
    final result = await queue
        .run(() => queue.run(() async => 41))
        .then((v) => v + 1)
        .timeout(const Duration(seconds: 2));
    expect(result, 42);
  });

  test('errors propagate and do not block the queue', () async {
    final queue = SerialTaskQueue();
    final failed = queue.run<int>(() async => throw StateError('boom'));
    final ok = queue.run(() async => 'ok');
    await expectLater(failed, throwsStateError);
    expect(await ok, 'ok');
  });

  test('work leaked from a finished task cannot bypass the queue', () async {
    final queue = SerialTaskQueue();
    final log = <String>[];
    final leakedDone = Completer<void>();

    await queue.run(() async {
      // Fire-and-forget: inherits the task's zone but runs after it ends.
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 5), () async {
          await queue.run(() async => log.add('leaked'));
          leakedDone.complete();
        }),
      );
    });

    final long = queue.run(() async {
      log.add('long start');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      log.add('long end');
    });
    await Future.wait([long, leakedDone.future]);
    expect(log, ['long start', 'long end', 'leaked']);
  });

  test('nested calls run inline, before later queued tasks', () async {
    final queue = SerialTaskQueue();
    final log = <String>[];
    final outer = queue.run(() async {
      log.add('outer start');
      await queue.run(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        log.add('nested');
      });
      log.add('outer end');
    });
    final later = queue.run(() async => log.add('later'));
    await Future.wait([outer, later]);
    expect(log, ['outer start', 'nested', 'outer end', 'later']);
  });

  test('synchronous throws surface as failed futures', () async {
    final queue = SerialTaskQueue();
    Future<int> boom() => throw StateError('sync');

    await expectLater(queue.run(boom), throwsStateError);
    // Nested path too: must not throw synchronously out of run().
    final outcome = await queue.run(() async {
      final nested = queue.run(boom);
      try {
        await nested;
        return 'no error';
      } on StateError {
        return 'caught';
      }
    });
    expect(outcome, 'caught');
    expect(await queue.run(() async => 'still ok'), 'still ok');
  });

  test(
    'nested failure can be handled without breaking the outer task',
    () async {
      final queue = SerialTaskQueue();
      final result = await queue.run(() async {
        try {
          await queue.run<void>(() async => throw StateError('inner'));
        } on StateError {
          return 'recovered';
        }
        return 'unreachable';
      });
      expect(result, 'recovered');
    },
  );

  test('independent queues do not block each other', () async {
    final a = SerialTaskQueue();
    final b = SerialTaskQueue();
    final gate = Completer<void>();
    final blocked = a.run(() => gate.future);
    expect(await b.run(() async => 'b ran'), 'b ran');
    gate.complete();
    await blocked;
  });

  test('read-modify-write under load loses no updates', () async {
    final queue = SerialTaskQueue();
    var counter = 0;
    await Future.wait([
      for (var i = 0; i < 200; i++)
        queue.run(() async {
          final read = counter;
          await Future<void>.delayed(Duration.zero);
          counter = read + 1;
        }),
    ]);
    expect(counter, 200);
  });
}
