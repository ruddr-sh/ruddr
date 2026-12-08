import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart' show DiskEvent;
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/disk_folders.dart';
import 'support/machine_world.dart' show gib;

/// A measure of the disk under way, told on its watch (S363; machine.md,
/// Where it's kept: "↻ turns while a measure runs, from your click or one
/// that started on its own, until the reading comes, and a click while it
/// turns starts nothing more"): each window is told when one starts,
/// whatever started it, and when it ends, with its reading, as the app
/// reads the disk's events off the wire.
void main() {
  /// [event]'s reading's time and whether a measure runs, as the app reads
  /// them off the wire.
  (DateTime?, bool?) toldBy(DiskEvent event) {
    final told = eventOnTheWire(event);
    return (told.disk?.at, told.measuring);
  }

  /// A disk whose one project is sled, holding [sled] bytes, at [now]'s
  /// time, each of its walks counted in [walked] and measuring sled once
  /// [gate] lets it, walking every [every] once started (mechanics only).
  DiskService diskOf({
    required int sled,
    required DateTime Function() now,
    required Future<void> Function() gate,
    required void Function() walked,
    Duration? every,
  }) {
    final service = DiskService(
      projects: () async {
        walked();
        return [(id: 1, folder: '/disk/sled')];
      },
      dataFolder: '/disk/ruddr',
      machine: machineWith,
      inVm: false,
      git: ReviewGit(git: '/no/git'),
      sizeOf: (folder) async {
        if (folder != '/disk/sled') return 0;
        await gate();
        return sled;
      },
      diskUsed: () async => 100 * gib,
      every: every,
      now: now,
    );
    addTearDown(service.close);
    return service;
  }

  group(
    'Given a disk measured at 10:00, with the project sled holding 30 GiB, its next walk waiting at a gate,',
    () {
      late DateTime now;
      late Completer<void> gate;
      // Once a walk waits at the gate.
      late Completer<void> atGate;
      late int walks;
      late DiskService service;

      setUp(() async {
        now = DateTime.utc(2026, 11, 20, 10);
        gate = Completer<void>()..complete();
        atGate = Completer<void>();
        walks = 0;
        service = diskOf(
          sled: 30 * gib,
          now: () => now,
          gate: () {
            if (!atGate.isCompleted) atGate.complete();
            return gate.future;
          },
          walked: () => walks++,
        );
        await service.measure();
        gate = Completer<void>();
        atGate = Completer<void>();
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
      });

      test(
        'when a window watches the disk at 10:11, and the gate then lets its walk through, '
        'then it\'s told the reading of 10:00 with a measure under way, then the reading of 10:11 with none.',
        () async {
          now = DateTime.utc(2026, 11, 20, 10, 11);
          final told = <(DateTime?, bool?)>[];
          final watching = service.watch().listen(
            (event) => told.add(toldBy(event)),
          );
          addTearDown(watching.cancel);
          await atGate.future;
          gate.complete();
          await until(() => told.length == 2);

          expect(told, [
            (DateTime.utc(2026, 11, 20, 10), true),
            (DateTime.utc(2026, 11, 20, 10, 11), false),
          ]);
        },
      );

      group('and a window watching it,', () {
        late List<(DateTime?, bool?)> told;

        setUp(() async {
          told = [];
          final watching = service.watch().listen(
            (event) => told.add(toldBy(event)),
          );
          addTearDown(watching.cancel);
          await until(() => told.isNotEmpty);
        });

        test(
          'when ↻ asks it to measure now at 10:05, and the gate then lets its walk through, '
          'then the window is told the reading of 10:00, then it with a measure under way, then the reading of 10:05 with none.',
          () async {
            now = DateTime.utc(2026, 11, 20, 10, 5);
            final measured = service.measure();
            await atGate.future;
            gate.complete();
            await measured;
            await until(() => told.length == 3);

            expect(told, [
              (DateTime.utc(2026, 11, 20, 10), false),
              (DateTime.utc(2026, 11, 20, 10), true),
              (DateTime.utc(2026, 11, 20, 10, 5), false),
            ]);
          },
        );

        test(
          'when ↻ asks it to measure now at 10:05, asks again while that measure runs, and the gate then lets it through, '
          'then sled is walked once more, and the window is told of one measure.',
          () async {
            now = DateTime.utc(2026, 11, 20, 10, 5);
            final first = service.measure();
            await atGate.future;
            final again = service.measure();
            gate.complete();
            await Future.wait([first, again]);
            await until(() => told.length == 3);

            expect(
              [walks, told],
              [
                2,
                [
                  (DateTime.utc(2026, 11, 20, 10), false),
                  (DateTime.utc(2026, 11, 20, 10), true),
                  (DateTime.utc(2026, 11, 20, 10, 5), false),
                ],
              ],
            );
          },
        );

        test(
          'when ↻ asks it to measure now at 10:05, and a second window watches the disk while that measure runs, '
          'then the second window is told the reading of 10:00 with a measure under way.',
          () async {
            now = DateTime.utc(2026, 11, 20, 10, 5);
            unawaited(service.measure());
            await atGate.future;
            final second = await service.watch().first;

            expect(toldBy(second), (DateTime.utc(2026, 11, 20, 10), true));
          },
        );

        test(
          'when ↻ asks it to measure now at 10:05, and its walk fails at the gate, '
          'then the window is told the reading of 10:00, then it with a measure under way, then it with none.',
          () async {
            now = DateTime.utc(2026, 11, 20, 10, 5);
            final measured = service.measure();
            await atGate.future;
            gate.completeError(StateError('sled can\'t be read'));
            await measured;
            await until(() => told.length == 3);

            expect(told, [
              (DateTime.utc(2026, 11, 20, 10), false),
              (DateTime.utc(2026, 11, 20, 10), true),
              (DateTime.utc(2026, 11, 20, 10), false),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a disk measured at 10:00, with the project sled holding 30 GiB, walking every 200 ms once started, and two windows watching it,',
    () {
      late DateTime now;
      late Completer<void> gate;
      // Once a walk waits at the gate.
      late Completer<void> atGate;
      late DiskService service;
      late List<(DateTime?, bool?)> first;
      late List<(DateTime?, bool?)> second;

      setUp(() async {
        now = DateTime.utc(2026, 11, 20, 10);
        gate = Completer<void>()..complete();
        atGate = Completer<void>();
        service = diskOf(
          sled: 30 * gib,
          now: () => now,
          gate: () {
            if (!atGate.isCompleted) atGate.complete();
            return gate.future;
          },
          walked: () {},
          every: const Duration(milliseconds: 200),
        );
        await service.measure();
        gate = Completer<void>();
        atGate = Completer<void>();
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        first = [];
        second = [];
        for (final told in [first, second]) {
          final watching = service.watch().listen(
            (event) => told.add(toldBy(event)),
          );
          addTearDown(watching.cancel);
        }
        await until(() => first.isNotEmpty && second.isNotEmpty);
      });

      test(
        'when its walks start at 11:00, the first waiting at the gate, and the gate then lets it through, '
        'then each window is told the reading of 10:00, then it with a measure under way, then the reading of 11:00 with none.',
        () async {
          now = DateTime.utc(2026, 11, 20, 11);
          service.start();
          await atGate.future;
          gate.complete();
          await until(() => first.length >= 3 && second.length >= 3);

          final told = [
            (DateTime.utc(2026, 11, 20, 10), false),
            (DateTime.utc(2026, 11, 20, 10), true),
            (DateTime.utc(2026, 11, 20, 11), false),
          ];
          expect(
            [first.take(3).toList(), second.take(3).toList()],
            [told, told],
          );
        },
      );
    },
  );

  test(
    'Given a disk never measured, with the project sled holding 30 GiB, its walk waiting at a gate, '
    'when a window watches the disk, '
    'then it\'s told first a measure under way, with no reading yet.',
    () async {
      final gate = Completer<void>();
      addTearDown(gate.complete);
      final service = diskOf(
        sled: 30 * gib,
        now: DateTime.now,
        gate: () => gate.future,
        walked: () {},
      );

      final first = await service.watch().first;

      expect(toldBy(first), (null, true));
    },
  );
}
