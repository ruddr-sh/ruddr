import 'dart:async';

import 'package:ruddr_server/src/serial.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:test/test.dart';

/// Where a call's time goes (S155): its wait for a service's lock, its
/// files and its database, each counted in its own zone; and whether a
/// call works now, which the server's spare-time work waits out.
void main() {
  group('Given a service\'s lock held by a first call\'s write,', () {
    late Serial lock;
    late Completer<void> held;
    late Future<void> firstWrite;

    setUpAll(() {
      lock = Serial('units');
      held = Completer<void>();
      firstWrite = CallTiming().run(() => lock.run(() => held.future));
    });

    group(
      'when a second call\'s write waits behind it until the first\'s ends,',
      () {
        late CallTiming second;
        late Duration waited;

        setUpAll(() async {
          second = CallTiming();
          final secondWrite = second.run(() => lock.run(() async {}));
          final watch = Stopwatch()..start();
          await pumpEventQueue();
          waited = watch.elapsed;
          held.complete();
          await Future.wait([firstWrite, secondWrite]);
        });

        test(
          'then the second counts all the time it waited as its lock time.',
          () {
            expect(
              second.lock('units'),
              greaterThanOrEqualTo(waited),
            );
          },
        );
      },
    );
  });

  group(
    'Given one file\'s saves held by a first call\'s, each file\'s one at a time,',
    () {
      late KeyedSerial<String> saves;
      late Completer<void> held;
      late Future<void> firstSave;

      setUpAll(() {
        saves = KeyedSerial('file saves');
        held = Completer<void>();
        firstSave = CallTiming().run(
          () => saves.run('notes.md', () => held.future),
        );
      });

      group(
        'when a second call\'s save of that file waits behind it until the first\'s ends,',
        () {
          late CallTiming second;
          late Duration waited;

          setUpAll(() async {
            second = CallTiming();
            final secondSave = second.run(
              () => saves.run('notes.md', () async {}),
            );
            final watch = Stopwatch()..start();
            await pumpEventQueue();
            waited = watch.elapsed;
            held.complete();
            await Future.wait([firstSave, secondSave]);
          });

          test(
            'then the second counts all the time it waited for the lock by its name, never the file\'s.',
            () {
              expect(second.locks.keys, ['file saves']);
              expect(second.lock('file saves'), greaterThanOrEqualTo(waited));
            },
          );
        },
      );
    },
  );

  test(
    'Given a call that reads a file and asks the database inside its timing, '
    'when its parts are read, '
    'then each counted its own, and the lock none.',
    () async {
      final timing = CallTiming();

      await timing.run(() async {
        await CallTiming.timed(CallPart.files, () async {});
        await CallTiming.timed(CallPart.database, () async {});
      });

      expect(
        [
          timing.of(CallPart.files) > Duration.zero,
          timing.of(CallPart.database) > Duration.zero,
          timing.locks,
        ],
        [true, true, <String, Duration>{}],
      );
    },
  );

  test(
    'Given work outside any call, '
    'when it reads a file timed as a call\'s would be, '
    'then it runs, counted for no call.',
    () async {
      final read = await CallTiming.timed(CallPart.files, () async => 'read');

      expect((read, CallTiming.current), ('read', null));
    },
  );

  group('Given a call of yours working, begun just now,', () {
    late CallTiming call;

    setUp(() {
      call = CallTiming()..begin();
      addTearDown(call.end);
    });

    test(
      'when the server asks whether no call works, then it hears so only once that call ended.',
      () async {
        var idle = false;
        unawaited(CallTiming.idle.then((_) => idle = true));
        await pumpEventQueue();
        final whileWorking = idle;

        call.end();
        await pumpEventQueue();

        expect((whileWorking, idle), (false, true));
      },
    );
  });

  group(
    'Given a call of yours that waits on something outside the server\'s work, as a watch waits for your note,',
    () {
      late CallTiming call;
      late Completer<void> note;

      setUp(() async {
        call = CallTiming()..begin();
        addTearDown(call.end);
        note = Completer<void>();
        addTearDown(() {
          if (!note.isCompleted) note.complete();
        });
        unawaited(call.run(() => CallTiming.waiting(() => note.future)));
        await pumpEventQueue();
      });

      test(
        'when the server asks whether no call works, then it hears so while that call still waits.',
        () async {
          var idle = false;
          unawaited(CallTiming.idle.then((_) => idle = true));
          await pumpEventQueue();

          expect(idle, isTrue);
        },
      );

      test(
        'when your note comes and the call works on, then the server hears no call works only once it ended.',
        () async {
          note.complete();
          await pumpEventQueue();
          var idle = false;
          unawaited(CallTiming.idle.then((_) => idle = true));
          await pumpEventQueue();
          final whileWorking = idle;

          call.end();
          await pumpEventQueue();

          expect((whileWorking, idle), (false, true));
        },
      );
    },
  );
}
