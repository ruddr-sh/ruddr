import 'dart:async';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/disk_turns.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/backup_world.dart';

/// A backup and a step of what the server tidies in the data folder never run
/// at once (S863): the backup waits for a step under way, and no step begins
/// while a backup is taken or waits.
void main() {
  late DiskTurns turns;
  late String data;

  setUp(() async {
    turns = DiskTurns();
    data = await scratchFolder('data');
    makeDatabase('$data/ruddr.db', ['one']);
  });

  group('Given a step of the tidying under way in the data folder,', () {
    late Completer<void> step;
    late Future<bool> tidying;
    late List<String> order;
    late Backups backups;

    setUp(() {
      order = [];
      step = Completer<void>();
      tidying = turns.tidy(() async {
        await untilDone(step.future, 'the step let go');
        order.add('the step ended');
      });
      backups = Backups(
        dataFolder: data,
        database: '$data/ruddr.db',
        folder: () async {
          order.add('the backup began');
          return scratchFolder('backups');
        },
        turns: turns,
      );
    });

    test(
      'when a backup is taken, and the step ends after that, '
      'then the backup began once the step ended, and is there.',
      () async {
        final taking = backups.take();
        await pumpEventQueue();
        step.complete();
        final taken = await taking;

        expect(
          [order, taken],
          [
            ['the step ended', 'the backup began'],
            isNotNull,
          ],
        );
      },
    );

    test(
      'when another step is asked for as a backup waits for the first, '
      'then it isn\'t taken.',
      () async {
        final taking = backups.take();
        final took = await turns.tidy(() async => order.add('another step'));
        step.complete();
        await Future.wait([taking, tidying]);

        expect(
          [took, order],
          [
            false,
            ['the step ended', 'the backup began'],
          ],
        );
      },
    );
  });

  group('Given a backup under way,', () {
    late Completer<String> into;
    late Future<String?> taking;

    setUp(() {
      into = Completer();
      taking = Backups(
        dataFolder: data,
        database: '$data/ruddr.db',
        folder: () => into.future,
        turns: turns,
      ).take();
    });

    test(
      'when a step is asked for before it ends and after, '
      'then the second alone is taken.',
      () async {
        final before = await turns.tidy(() async {});
        into.complete(await scratchFolder('backups'));
        await taking;
        final after = await turns.tidy(() async {});

        expect([before, after], [false, true]);
      },
    );
  });
}
