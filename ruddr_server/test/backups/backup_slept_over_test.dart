import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import 'support/backup_world.dart';

/// The hourly backup over a sleep of the computer's (S866; backup/p1 A): one
/// as it wakes, for all the hours it slept, then each hour again.
void main() {
  group(
    'Given Ruddr\'s backups on Linux, started at 23:00, the first taken at 23:01,',
    () {
      late SleepingClock clock;
      late Backups backups;
      late Directory into;

      /// When each backup in the folder was taken, the first first
      /// (mechanics only).
      List<DateTime> taken() => [
        for (final file in into.listSync())
          ?Backups.timeOf(file.uri.pathSegments.last),
      ]..sort();

      setUp(() async {
        clock = SleepingClock.linux(DateTime.utc(2026, 11, 20, 23))
          ..isTheServers();
        final data = await scratchFolder('data');
        makeDatabase('$data/ruddr.db', const ['a note']);
        into = Directory(await scratchFolder('backups'));
        backups = Backups(
          dataFolder: data,
          database: '$data/ruddr.db',
          folder: () async => into.path,
          now: clock.now,
        );
        addTearDown(backups.close);
        await backups.start();
        await clock.runsFor(const Duration(minutes: 1));
        await until(() => taken().length == 1, what: 'the first backup');
      });

      test(
        'when the computer sleeps from 23:31 to 08:01, and runs a minute, '
        'then one backup is taken then, at 08:02, and the next is due an hour after (S866).',
        () async {
          await clock.runsFor(const Duration(minutes: 30));
          await clock.sleepsFor(const Duration(hours: 8, minutes: 30));
          await clock.runsFor(const Duration(minutes: 1));
          await until(
            () =>
                taken().length == 2 &&
                backups.nextAt == DateTime.utc(2026, 11, 21, 9, 2),
            what: 'the backup as it woke, and the next one\'s time',
          );

          expect(taken(), [
            DateTime.utc(2026, 11, 20, 23, 1),
            DateTime.utc(2026, 11, 21, 8, 2),
          ]);
        },
      );
    },
  );
}
