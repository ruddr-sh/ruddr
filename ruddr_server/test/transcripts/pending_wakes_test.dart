import 'package:ruddr_server/src/claude/claude_reads.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeCronDeleteCall,
        claudeCronDeleted,
        claudeCronFired,
        claudeCronSet,
        claudeLoopFired,
        claudeLoopStopped,
        claudeWakeSet;
import 'support/fixtures.dart';

/// The wakes a Claude agent set for itself that haven't come, as its
/// transcript tells them (S452's probe, on Claude Code 2.1.346): a
/// ScheduleWakeup's result names when its wake is due, and the wake comes
/// with a loop's fire at or after then, which names no call of its, or goes
/// with a ScheduleWakeup that stops the loop; a CronCreate's result names
/// its cron, which goes once a CronDelete's result names it, or, for one
/// that fires once, once it fires. Read as the file grows.
void main() {
  final setAt = DateTime.utc(2026, 12, 14, 14, 8, 38);
  final dueAt = DateTime.utc(2026, 12, 14, 14, 10);

  /// A transcript holding [lines], in a scratch folder.
  Future<String> transcriptOf(List<String> lines) async {
    final path = '${(await scratchFolder()).path}/wakes.jsonl';
    await writeLines(path, lines);
    return path;
  }

  group(
    'Given a transcript where a ScheduleWakeup set a wake due at 14:10, read once,',
    () {
      late String path;
      late BackgroundTasks reader;

      setUp(() async {
        path = await transcriptOf([claudeWakeSet('w1', dueAt, setAt)]);
        reader = BackgroundTasks(path);
        await reader.left();
      });

      test(
        'when it is read again with nothing after it, '
        'then its wake is pending, due at 14:10, and set at its result.',
        () async {
          final (:commands, :wakes) = await reader.left();

          expect(wakes, [(cron: null, due: dueAt, since: setAt)]);
        },
      );

      test(
        'when its loop fires at 14:10:00.4 and it is read again, '
        'then no wake is pending.',
        () async {
          await appendLines(path, [
            claudeLoopFired(
              'f1',
              'probe wake one',
              dueAt.add(const Duration(milliseconds: 424)),
            ),
          ]);

          final (:commands, :wakes) = await reader.left();

          expect(wakes, isEmpty);
        },
      );

      test(
        'when a loop fires at 14:09, for a wake due before it, and it is read again, '
        'then its wake is still pending.',
        () async {
          await appendLines(path, [
            claudeLoopFired(
              'f0',
              'an earlier wake',
              DateTime.utc(2026, 12, 14, 14, 9),
            ),
          ]);

          final (:commands, :wakes) = await reader.left();

          expect(wakes, [(cron: null, due: dueAt, since: setAt)]);
        },
      );

      test(
        'when a ScheduleWakeup stops its loop at 14:09 and it is read again, '
        'then no wake is pending.',
        () async {
          await appendLines(path, [
            claudeLoopStopped('w2', DateTime.utc(2026, 12, 14, 14, 9)),
          ]);

          final (:commands, :wakes) = await reader.left();

          expect(wakes, isEmpty);
        },
      );
    },
  );

  group(
    'Given a transcript where a CronCreate set the cron "bf38a3fb", every minute, read once,',
    () {
      late String path;
      late BackgroundTasks reader;

      setUp(() async {
        path = await transcriptOf([claudeCronSet('c1', 'bf38a3fb', setAt)]);
        reader = BackgroundTasks(path);
        await reader.left();
      });

      test(
        'when it fires at 14:09 and it is read again, '
        'then its cron is still pending, set at its result.',
        () async {
          await appendLines(path, [
            claudeCronFired(
              'bf38a3fb',
              'probe cron one',
              DateTime.utc(2026, 12, 14, 14, 9),
            ),
          ]);

          final (:commands, :wakes) = await reader.left();

          expect(wakes, [(cron: 'bf38a3fb', due: null, since: setAt)]);
        },
      );

      test(
        'when a CronDelete of it has its result at 14:11 and it is read again, '
        'then no wake is pending.',
        () async {
          final deletedAt = DateTime.utc(2026, 12, 14, 14, 11);
          await appendLines(path, [
            claudeCronDeleteCall('d1', 'bf38a3fb', deletedAt),
            claudeCronDeleted('d1', 'bf38a3fb', deletedAt),
          ]);

          final (:commands, :wakes) = await reader.left();

          expect(wakes, isEmpty);
        },
      );
    },
  );

  group(
    'Given a transcript where a CronCreate set the cron "a1b2c3d4" to fire once, read once,',
    () {
      late String path;
      late BackgroundTasks reader;

      setUp(() async {
        path = await transcriptOf([
          claudeCronSet('c1', 'a1b2c3d4', setAt, once: true),
        ]);
        reader = BackgroundTasks(path);
        await reader.left();
      });

      test(
        'when it fires at 14:09 and it is read again, '
        'then no wake is pending.',
        () async {
          await appendLines(path, [
            claudeCronFired(
              'a1b2c3d4',
              'probe cron once',
              DateTime.utc(2026, 12, 14, 14, 9),
            ),
          ]);

          final (:commands, :wakes) = await reader.left();

          expect(wakes, isEmpty);
        },
      );
    },
  );
}
