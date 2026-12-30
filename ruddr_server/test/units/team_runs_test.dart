import 'dart:io';

import 'package:ruddr_server/src/units/landing.dart';
import 'package:ruddr_server/src/units/team_runs.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import 'support/land_gates.dart';

/// What a team runs, as its check, its after-land script or its nightly, has
/// no end of Ruddr's (S905): one whose log says nothing new for an hour is
/// told, once, and a new line takes that back; one its coordinator stops ends
/// whole, with all it started, and says so after a restart too.
void main() {
  group(
    'Given a check whose log said its last line at 14:05,',
    () {
      late _Check check;

      setUp(() async {
        check = await _Check.start(DateTime(2026, 12, 7, 14, 5));
        await check.says('test 1 of 9 passed');
      });

      test(
        'when 59 minutes pass, '
        'then nothing is told (S905).',
        () async {
          await check.runsFor(const Duration(minutes: 59));

          expect((check.told.join(', '), check.quiet), ('', null));
        },
      );

      test(
        'when an hour passes, '
        'then it\'s told to say nothing new since 14:05, and shows so (S905).',
        () async {
          await check.runsFor(const Duration(hours: 1));

          expect((check.told.join(', '), check.quiet), ('14:05', '14:05'));
        },
      );

      test(
        'when an hour passes, and it ends as its log is read for what to tell, '
        'then nothing is told (S905).',
        () async {
          check.asItsTold = () async {
            await say(check.folder, 'pass');
            await until(
              () async => !await check.landing.runs(check.files),
              what: 'its end',
            );
          };
          await check.runsFor(const Duration(hours: 1));
          await untilDone(check.ended, 'the check\'s end');

          expect(check.told, isEmpty);
        },
      );

      test(
        'when four hours pass, '
        'then it\'s told once (S905).',
        () async {
          await check.runsFor(const Duration(hours: 4));

          expect(check.told, ['14:05']);
        },
      );

      test(
        'when its log says a line at 14:55, and the computer sleeps for nine hours after it, then runs for 30 minutes, '
        'then nothing is told, as the check slept too (S905; S866).',
        () async {
          await check.runsFor(const Duration(minutes: 50));
          await check.says('test 2 of 9 passed');
          await check.clock.sleepsFor(const Duration(hours: 9));
          await check.runsFor(const Duration(minutes: 30));

          expect((check.told.join(', '), check.quiet), ('', null));
        },
      );
    },
  );

  test(
    'Given a check, '
    'when its log says a line a minute for three hours, '
    'then nothing is told (S905).',
    () async {
      final check = await _Check.start(DateTime(2026, 12, 7, 14, 5));

      for (var minute = 1; minute <= 180; minute++) {
        await check.says('minute $minute');
        await check.runsFor(const Duration(minutes: 1));
      }

      expect((check.told.join(', '), check.quiet), ('', null));
    },
  );

  group(
    'Given a check whose log said its last line at 14:05, told at 15:05 to say nothing new,',
    () {
      late _Check check;

      setUp(() async {
        check = await _Check.start(DateTime(2026, 12, 7, 14, 5));
        await check.says('test 1 of 9 passed');
        await check.runsFor(const Duration(hours: 1));
      });

      test(
        'when its log says a new line, '
        'then that\'s taken back within a minute, and it shows so no more (S905).',
        () async {
          await check.says('test 2 of 9 passed');
          await check.runsFor(const Duration(minutes: 1));

          expect((check.takenBack.join(', '), check.quiet), ('14:05', null));
        },
      );

      test(
        'when it ends, '
        'then that\'s taken back, as it hangs no more (S905).',
        () async {
          await say(check.folder, 'pass');
          await untilDone(check.ended, 'the check\'s end');

          expect(check.takenBack, ['14:05']);
        },
      );

      test(
        'when the server starts again, and its log says a new line after it, '
        'then what the server before told is taken back within a minute (S905).',
        () async {
          await check.serverStartsAgain();
          await check.says('test 2 of 9 passed');
          await check.runsFor(const Duration(minutes: 1));

          expect((check.takenBack.join(', '), check.quiet), ('14:05', null));
        },
      );

      test(
        'when its log says a new line at 15:05, and nothing for an hour after it, '
        'then it\'s told again, since 15:05 (S905).',
        () async {
          await check.says('test 2 of 9 passed');
          await check.runsFor(const Duration(hours: 1));

          expect(check.told, ['14:05', '15:05']);
        },
      );

      test(
        'when the server starts again, and another hour passes, '
        'then it isn\'t told again, and shows still since 14:05 (S905).',
        () async {
          await check.serverStartsAgain();
          await check.runsFor(const Duration(hours: 1));

          expect((check.told.join(', '), check.quiet), ('14:05', '14:05'));
        },
      );
    },
  );

  group(
    'Given a check whose log said its last line at 14:05, and the server stopped then,',
    () {
      late _Check check;

      setUp(() async {
        check = await _Check.start(DateTime(2026, 12, 7, 14, 5));
        await check.says('test 1 of 9 passed');
        check.server.close();
      });

      test(
        'when it passes, and the server starts at 16:05, '
        'then nothing is told, as it hangs no more (S905).',
        () async {
          await say(check.folder, 'pass');
          await check.ended;
          await File(check.files.output).setLastModified(check.clock.now());
          await check.clock.runsFor(const Duration(hours: 2));
          await check.serverStartsAgain();
          final ended = await untilDone(check.ended, 'its end read');

          expect((ended.ran?.exit, check.told.join(', ')), (0, ''));
        },
      );

      test(
        'when it\'s killed, as by the PC\'s stop, and the server starts at 16:05, '
        'then nothing is told but its end, lost (S905).',
        () async {
          await killGroupOf('${check.folder}/check.pgid');
          await check.ended;
          await check.clock.runsFor(const Duration(hours: 2));
          await check.serverStartsAgain();
          final ended = await untilDone(check.ended, 'its end read');

          expect(
            (ended.ran, ended.stopped, check.told.join(', ')),
            (null, false, ''),
          );
        },
      );
    },
  );

  group(
    'Given a check whose child ignores a TERM,',
    () {
      late _Check check;

      setUp(() async {
        check = await _Check.start(
          DateTime(2026, 12, 7, 14, 5),
          starts: "bash -c 'trap \"\" TERM; while :; do sleep 0.1; done' & ",
        );
      });

      test(
        'when its coordinator stops it, '
        'then it ended as one stopped, and nothing of it runs (S905).',
        () async {
          final stopped = await check.server.stop(check.files);
          final ended = await untilDone(check.ended, 'the check\'s end');

          expect(
            (stopped, ended.stopped, await check.isThere()),
            (true, true, false),
          );
        },
      );

      test(
        'when the server starts again, then its coordinator stops it, '
        'then it ended as one stopped, and nothing of it runs (S905).',
        () async {
          await check.serverStartsAgain();
          final stopped = await check.server.stop(check.files);
          final ended = await untilDone(check.ended, 'the check\'s end');

          expect(
            (stopped, ended.stopped, await check.isThere()),
            (true, true, false),
          );
        },
      );

      test(
        'when its coordinator stops it, and the server starts again before that\'s told, '
        'then it ended as one stopped, never as one lost (S905).',
        () async {
          await check.server.stop(check.files);
          await check.serverStartsAgain();
          final ended = await untilDone(check.ended, 'the check\'s end');

          expect(ended, (ran: null, stopped: true));
        },
      );
    },
  );

  test(
    'Given an after-land script, which notes no process group, whose child runs in a session of its own, as a guard\'s run does, and ignores a TERM, '
    'when its coordinator stops it, '
    'then that child runs no more (S905).',
    () async {
      final script = await _Check.start(
        DateTime(2026, 12, 7, 14, 5),
        notesGroups: false,
        starts:
            "setsid bash -c 'trap \"\" TERM; echo \$\$ > child.pid; "
            "while :; do sleep 0.1; done' & "
            'until [ -s child.pid ]; do sleep 0.05; done; ',
      );
      final child = File(
        '${script.folder}/child.pid',
      ).readAsStringSync().trim();
      addTearDown(
        () => Process.killPid(int.parse(child), ProcessSignal.sigkill),
      );

      await script.server.stop(script.files);

      expect((runs(child), await script.isThere()), (false, false));
    },
  );

  test(
    'Given a check in a folder that takes nothing new, so that a stop of it can\'t be kept, '
    'when its coordinator stops it, then again once the folder does, '
    'then the first fails, and it ended as one stopped by the second (S905).',
    () async {
      final check = await _Check.start(DateTime(2026, 12, 7, 14, 5));
      await _mode(check.folder, '555');
      addTearDown(() => _mode(check.folder, '755'));

      final first = await check.server
          .stop(check.files)
          .then((_) => 'stopped', onError: (Object _) => 'failed');
      await _mode(check.folder, '755');
      await check.server.stop(check.files);
      final ended = await untilDone(check.ended, 'the check\'s end');

      expect((first, ended.stopped), ('failed', true));
    },
  );

  test(
    'Given a check that its coordinator stopped, '
    'when the same land\'s next check runs to its end, '
    'then that one ended by itself (S905).',
    () async {
      final check = await _Check.start(DateTime(2026, 12, 7, 14, 5));
      await check.server.stop(check.files);
      await untilDone(check.ended, 'the first check\'s end');

      await check.startsAgain();
      await say(check.folder, 'pass');
      final ended = await untilDone(check.ended, 'the next check\'s end');

      expect((ended.ran?.exit, ended.stopped), (0, false));
    },
  );
}

/// Gives the folder at [path] the mode [mode], as chmod does: with no write in
/// it, nothing new is made there (mechanics only).
Future<void> _mode(String path, String mode) async {
  final set = await Process.run('chmod', [mode, path]);
  if (set.exitCode != 0) throw StateError('chmod: ${set.stderr}');
}

/// A check started as a land's is, waiting at a gate, and what waits for it,
/// on a clock the test moves (mechanics only).
final class _Check {
  _Check._(this.folder, this.clock, this._script, this._notesGroups);

  /// The check waiting at its gate since [at], what [starts] says started
  /// first; one that [notesGroups] is given where, as an after-land script
  /// isn't.
  static Future<_Check> start(
    DateTime at, {
    String starts = '',
    bool notesGroups = true,
  }) async {
    final folder = await gatedFolder();
    final clock = SleepingClock.linux(at)..isTheServers();
    final check = _Check._(
      folder,
      clock,
      '$starts${gatedCheck(folder, passingWord: 'pass', failureExit: 3)}',
      notesGroups,
    );
    await check.startsAgain();
    return check;
  }

  final String folder;
  final SleepingClock clock;
  final String _script;
  final bool _notesGroups;

  final landing = Landing(stopWait: const Duration(seconds: 1));
  late TeamRuns server;
  late Future<TeamRunEnd> ended;

  /// Whether the next look at its log is timed, the last one over.
  var _timed = false;

  /// Since when it was told to say nothing new, each time, and what of that
  /// was taken back.
  final told = <String>[];
  final takenBack = <String>[];

  /// What happens as its log is read for what to tell; nothing for null.
  Future<void> Function()? asItsTold;

  LandFiles get files => (
    lock: '$folder/check.lock',
    status: '$folder/check.exit',
    output: '$folder/check.log',
  );

  /// Since when it shows that its log says nothing new; null for no such.
  String? get quiet => switch (server.quietSince(files)) {
    final since? => _clock(since),
    null => null,
  };

  static String _clock(DateTime at) =>
      at.toLocal().toIso8601String().substring(11, 16);

  /// Starts it, and waits for it with a server's [TeamRuns].
  Future<void> startsAgain() async {
    final group = File('$folder/check.pgid');
    if (group.existsSync()) await group.delete();
    final status = File(files.status);
    if (status.existsSync()) await status.delete();
    await landing.start(folder, _script, const [], files, stops: _notesGroups);
    await untilChecking(folder);
    await File(files.output).setLastModified(clock.now());
    await _follows();
  }

  /// The server stops and starts again, the check running on.
  Future<void> serverStartsAgain() async {
    server.close();
    await _follows();
  }

  Future<void> _follows() async {
    _timed = false;
    final now = server = TeamRuns(
      landing: landing,
      takesBack: (lines) async =>
          takenBack.addAll([for (final line in lines) told[line]]),
      now: clock.now,
      timer: (after, then) {
        _timed = true;
        return clock.timer(after, () {
          _timed = false;
          then();
        });
      },
    );
    addTearDown(now.close);
    ended = now.ended(
      files,
      quiet: (
        says: (since) async {
          await asItsTold?.call();
          return _clock(since);
        },
        tells: (words) async {
          told.add(words);
          return [told.length - 1];
        },
      ),
    );
    await looked();
  }

  /// Its log says [line] now.
  Future<void> says(String line) async {
    final log = File(files.output);
    await log.writeAsString('$line\n', mode: FileMode.append);
    await log.setLastModified(clock.now());
  }

  /// Waits for the look at its log under way to end, the next one timed, or
  /// for the check's end.
  Future<void> looked() async {
    var over = false;
    final waited = ended.then((_) => over = true);
    await until(() => over || _timed, what: 'the look at its log');
    waited.ignore();
  }

  /// [by] passes, a look at its log ending before the next.
  Future<void> runsFor(Duration by) async {
    final to = clock.now().add(by);
    while (clock.now().isBefore(to)) {
      final next = clock.waiting.first;
      final step = next.isBefore(to) ? next : to;
      await clock.runsFor(step.difference(clock.now()));
      await looked();
    }
  }

  /// Whether anything of it runs.
  Future<bool> isThere() async {
    final group = (await File('$folder/check.pgid').readAsString()).trim();
    final there = await Process.run('ps', ['-A', '-o', 'pgid=,stat=']);
    return RegExp(
      '^ *$group +[^Z ]',
      multiLine: true,
    ).hasMatch('${there.stdout}');
  }
}
