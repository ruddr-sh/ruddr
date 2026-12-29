import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/guard_runs.dart' show lookedOnceReady, onceReadyPath;

/// The guard's word on a run it stops itself (S438; guarded-test.sh,
/// `GUARD_STOPPED`): one line, why it stopped it, in the file that names,
/// which a land's check on another machine reads to check again here. And
/// a TERM to the guard, as a land's check's stop sends its process group,
/// ends its run with it wherever it lands (S510). Its run takes an INT as
/// it would with no guard, so a script it runs, as tool/ci/app.sh, can end
/// its batches on a stop's (S538).
void main() {
  group(
    'Given the guard, the free memory it keeps above all this machine has, and GUARD_STOPPED naming a file, '
    'when a run of sleep 60 starts under it at once,',
    () {
      late String stopped;
      late ProcessResult ran;

      setUpAll(() async {
        final folder = await scratchFolder('guard');
        stopped = '$folder/stopped';
        ran = await Process.run(
          File(
            '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
          ).absolute.path,
          ['$folder/run.log', 'sleep', '60'],
          environment: {
            'GUARD_OWN_COPY': '1',
            'GUARD_STATE': '$folder/state',
            'GUARD_TMP_ROOT': folder,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '256M',
            'MAX_CPUS': '1',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'MIN_AVAILABLE_MB': '99999999',
            'GUARD_STOPPED': stopped,
          },
        );
      });

      test('then the guard stops it: the run fails.', () {
        expect(ran.exitCode, isNot(0));
      });

      test(
        'then its GUARD_STOPPED file says why, on one line: the free memory under the 99999999 MB it keeps.',
        () {
          expect(
            File(stopped).readAsStringSync(),
            matches(RegExp(r'^MemAvailable \d+ MB < 99999999 MB\n$')),
          );
        },
      );
    },
  );

  group(
    'Given the guard, the free memory it keeps above all this machine has, and GUARD_ROOM and GUARD_STOPPED naming files, '
    'when a run of sleep 60 starts under it at once,',
    () {
      late String folder;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        await _guardedSleep(folder, {
          'MIN_AVAILABLE_MB': '99999999',
          'MIN_DISK_MB': '0',
          'GUARD_DRIVE': '$folder/no-drive',
          'MAX_QUIET_SECONDS': '0',
          'GUARD_ROOM': '$folder/room',
          'GUARD_STOPPED': '$folder/stopped',
        });
      });

      test(
        'then its GUARD_ROOM file says why, on one line, as a stop for this machine\'s room: the free memory under the 99999999 MB it keeps (L483).',
        () {
          expect(
            File('$folder/room').readAsStringSync(),
            matches(RegExp(r'^MemAvailable \d+ MB < 99999999 MB\n$')),
          );
        },
      );
    },
  );

  group(
    'Given the guard, the disk room it keeps above all this machine has, and GUARD_ROOM and GUARD_STOPPED naming files, '
    'when a run of sleep 60 starts under it at once,',
    () {
      late String folder;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        await _guardedSleep(folder, {
          'MIN_AVAILABLE_MB': '0',
          'MIN_DISK_MB': '999999999',
          'GUARD_DRIVE': '$folder/no-drive',
          'MAX_QUIET_SECONDS': '0',
          'GUARD_ROOM': '$folder/room',
          'GUARD_STOPPED': '$folder/stopped',
        });
      });

      test(
        'then its GUARD_ROOM file says why, on one line, as a stop for this machine\'s room: the disk room under the 999999999 MB it keeps (L483).',
        () {
          expect(
            File('$folder/room').readAsStringSync(),
            matches(RegExp(r'^disk room -?\d+ MB < 999999999 MB\n$')),
          );
        },
      );
    },
  );

  group(
    'Given the guard, a drive whose floor is above all its free space, the disk room it keeps below any, and GUARD_ROOM and GUARD_STOPPED naming files, '
    'when a run of sleep 60 starts under it at once,',
    () {
      late String folder;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        await File(
          '$folder/drive',
        ).writeAsString('999999999999999999 $folder\n');
        await _guardedSleep(folder, {
          'MIN_AVAILABLE_MB': '0',
          'MIN_DISK_MB': '-999999999999',
          'GUARD_DRIVE': '$folder/drive',
          'MAX_QUIET_SECONDS': '0',
          'GUARD_ROOM': '$folder/room',
          'GUARD_STOPPED': '$folder/stopped',
        });
      });

      test(
        'then its GUARD_ROOM file says why, on one line, as a stop for this machine\'s room: the drive\'s free space under its floor (L483).',
        () {
          expect(
            File('$folder/room').readAsStringSync(),
            matches(
              RegExp(
                '^the drive of ${RegExp.escape(folder)} has \\d+ bytes free, '
                'under its 999999999999999999 floor\n\$',
              ),
            ),
          );
        },
      );
    },
  );

  group(
    'Given the guard, the free memory and disk room it keeps below any, a quiet log of a second ending its run, and GUARD_ROOM and GUARD_STOPPED naming files, '
    'when a run of sleep 60 starts under it at once,',
    () {
      late String folder;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        await _guardedSleep(folder, {
          'MIN_AVAILABLE_MB': '0',
          'MIN_DISK_MB': '0',
          'GUARD_DRIVE': '$folder/no-drive',
          'MAX_QUIET_SECONDS': '1',
          'GUARD_ROOM': '$folder/room',
          'GUARD_STOPPED': '$folder/stopped',
        });
      });

      test(
        'then its GUARD_STOPPED file says it stopped it for its quiet log.',
        () {
          expect(
            File('$folder/stopped').readAsStringSync(),
            matches(RegExp(r'^the log got nothing for \d+ s, ')),
          );
        },
      );

      test(
        'then it wrote no GUARD_ROOM file: a quiet log is the run\'s, never this machine\'s room (L483).',
        () {
          expect(File('$folder/room').existsSync(), isFalse);
        },
      );
    },
  );

  group(
    'Given the guard, the free memory and disk room it keeps below any, and a quiet log of a second ending its run, '
    'when a run of bash that ends at exit 0 on a TERM, as the flutter tool does, starts under it at once and writes nothing,',
    () {
      late ProcessResult ran;

      setUpAll(() async {
        final folder = await scratchFolder('guard');
        ran = await _guardedOnceReady(folder, _endsAt('0', folder), {
          'MIN_AVAILABLE_MB': '0',
          'MIN_DISK_MB': '0',
          'GUARD_DRIVE': '$folder/no-drive',
          'MAX_QUIET_SECONDS': '1',
        });
      });

      test(
        'then the guard fails with 137, whatever its command returned (L502).',
        () {
          expect(ran.exitCode, 137);
        },
      );

      test(
        'then its words say it killed the run, for its quiet log, so it fails with 137 whatever its command returned (L502).',
        () {
          expect(
            '${ran.stderr}',
            contains(
              'GUARD: the guard killed the run, so it fails with 137 whatever '
              'its command returned (0): the log got nothing for ',
            ),
          );
        },
      );
    },
  );

  group(
    'Given the guard, the free memory it keeps above all this machine has, and GUARD_ROOM naming a file, '
    'when a run of bash that ends at exit 0 on a TERM, as the flutter tool does, starts under it at once,',
    () {
      late String folder;
      late ProcessResult ran;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        ran = await _guardedOnceReady(folder, _endsAt('0', folder), {
          'MIN_AVAILABLE_MB': '99999999',
          'MIN_DISK_MB': '0',
          'GUARD_DRIVE': '$folder/no-drive',
          'MAX_QUIET_SECONDS': '0',
          'GUARD_ROOM': '$folder/room',
        });
      });

      test(
        'then the guard fails with 137, whatever its command returned (L502).',
        () {
          expect(ran.exitCode, 137);
        },
      );

      test(
        'then its GUARD_ROOM file still says why, as a stop for this machine\'s room: the free memory under the 99999999 MB it keeps (L483).',
        () {
          expect(
            File('$folder/room').readAsStringSync(),
            matches(RegExp(r'^MemAvailable \d+ MB < 99999999 MB\n$')),
          );
        },
      );
    },
  );

  test(
    'Given the guard, the free memory and disk room it keeps below any, and a quiet log of a second ending its run, '
    'when a run of bash that ends at exit 3 on a TERM starts under it at once and writes nothing, '
    'then the guard fails with its command\'s own exit, 3 (L502).',
    () async {
      final folder = await scratchFolder('guard');

      final ran = await _guardedOnceReady(folder, _endsAt('3', folder), {
        'MIN_AVAILABLE_MB': '0',
        'MIN_DISK_MB': '0',
        'GUARD_DRIVE': '$folder/no-drive',
        'MAX_QUIET_SECONDS': '1',
      });

      expect(ran.exitCode, 3);
    },
  );

  test(
    'Given the guard, the free memory and disk room it keeps below any, and a quiet log of a minute ending its run, '
    'when a run of true starts under it at once and ends by itself at exit 0, '
    'then the guard passes, with exit 0 (L502).',
    () async {
      final folder = await scratchFolder('guard');

      final ran = await _guarded(
        folder,
        ['true'],
        {
          'MIN_AVAILABLE_MB': '0',
          'MIN_DISK_MB': '0',
          'GUARD_DRIVE': '$folder/no-drive',
          'MAX_QUIET_SECONDS': '60',
        },
      );

      expect(ran.exitCode, 0);
    },
  );

  group(
    'Given the guard holding a run that goes on till it\'s ended, '
    'and a sleep that sends the guard a TERM as it next waits a second with it, once armed,',
    () {
      late String folder;
      late Process guard;

      setUp(() async {
        folder = await scratchFolder('guard');
        guard = await _guarding(folder, sendsTerm: 'sleep 1');
      });

      test(
        'when what reads the guard\'s words goes, and the guard then waits before it looks at its run again, '
        'then it ends, and its run with it.',
        () async {
          // Its end closes the pipes the guard writes its words to.
          await guard.stdout.listen(null).cancel();
          await guard.stderr.listen(null).cancel();
          await _armed(folder, guard);

          expect(_runs(_runOf(folder)), isFalse);
        },
      );
    },
  );

  group(
    'Given the guard holding a run that goes on till it\'s ended, '
    'and a date that sends the guard a TERM as it next asks it the time in seconds, once armed,',
    () {
      late String folder;
      late Process guard;

      setUp(() async {
        folder = await scratchFolder('guard');
        guard = await _guarding(folder, sendsTerm: 'date +%s');
        unawaited(guard.stdout.drain<void>());
        unawaited(guard.stderr.drain<void>());
      });

      test(
        'when the guard asks how long its run\'s log has been quiet, '
        'then it ends, and its run with it.',
        () async {
          await _armed(folder, guard);

          expect(_runs(_runOf(folder)), isFalse);
        },
      );
    },
  );

  test(
    'Given the guard holding a run of bash that notes an INT it takes, else ends after ten seconds, noting none, '
    'when its run\'s process group is sent an INT, as a land\'s stop sends it, '
    'then the run took it, as it would with no guard (S538).',
    () async {
      final folder = await scratchFolder('guard');
      final guard = await Process.start(
        File(
          '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
        ).absolute.path,
        [
          '$folder/run.log',
          '/bin/bash',
          '-c',
          'trap "echo INT > $folder/took; exit 0" INT; echo \$\$ > $folder/run; '
              'for i in \$(seq 1 50); do sleep 0.2; done; echo none > $folder/took',
        ],
        workingDirectory: folder,
        environment: {
          'GUARD_OWN_COPY': '1',
          'GUARD_STATE': '$folder/state',
          'GUARD_TMP_ROOT': folder,
          'GUARD_PROFILE': 'small',
          'MAX_MEMORY': '256M',
          'MAX_CPUS': '1',
          'GUARD_WAIT': '0',
          'GUARD_CPU_WAIT': '0',
          'SAMPLE_SECONDS': '1',
          'MIN_DISK_MB': '0',
          'MIN_AVAILABLE_MB': '0',
        },
      );
      unawaited(guard.stdout.drain<void>());
      unawaited(guard.stderr.drain<void>());
      await until(
        () => File('$folder/run').existsSync() && _runOf(folder) > 0,
        what: 'the guard\'s run',
      );
      await Process.run('kill', ['-INT', '--', '-${_runOf(folder)}']);
      await untilDone(guard.exitCode, 'the guard\'s end');

      expect(File('$folder/took').readAsStringSync(), 'INT\n');
    },
  );
}

/// Runs `sleep 60` under the guard at once, in [folder], its state and
/// TMPDIR there, with [environment], the floors and files of its scenario,
/// over its small profile and one CPU; returns once the guard ended
/// (mechanics only).
Future<ProcessResult> _guardedSleep(
  String folder,
  Map<String, String> environment,
) => _guarded(folder, ['sleep', '60'], environment);

/// A run of bash that goes on till a TERM, which it ends on at exit
/// [exit], as the flutter tool ends at 0 on one, and says in [folder] once
/// it can take one ([_guardedOnceReady]).
List<String> _endsAt(String exit, String folder) => [
  '/bin/bash',
  '-c',
  'trap "exit $exit" TERM; : > $folder/ready; while :; do sleep 0.2; done',
];

/// Runs [command] as [_guarded] does, the guard's looks at it held until it
/// says in [folder] that it's ready: one the guard stops as this machine
/// still starts it ends by the TERM itself, never as its command would
/// (S800; mechanics only).
Future<ProcessResult> _guardedOnceReady(
  String folder,
  List<String> command,
  Map<String, String> environment,
) async {
  final ran = await _guarded(folder, command, {
    ...environment,
    'PATH': onceReadyPath(folder),
  });
  lookedOnceReady(folder);
  return ran;
}

/// Runs [command] under the guard at once, in [folder], its state and
/// TMPDIR there, with [environment], the floors and files of its scenario,
/// over its small profile and one CPU; returns once the guard ended
/// (mechanics only).
Future<ProcessResult> _guarded(
  String folder,
  List<String> command,
  Map<String, String> environment,
) => Process.run(
  File(
    '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
  ).absolute.path,
  ['$folder/run.log', ...command],
  environment: {
    'GUARD_OWN_COPY': '1',
    'GUARD_STATE': '$folder/state',
    'GUARD_TMP_ROOT': folder,
    'GUARD_PROFILE': 'small',
    'MAX_MEMORY': '256M',
    'MAX_CPUS': '1',
    'GUARD_WAIT': '0',
    'GUARD_CPU_WAIT': '0',
    'SAMPLE_SECONDS': '1',
    ...environment,
  },
).timeout(const Duration(minutes: 2));

/// Arms the tool [_guarding] put in [folder], and waits for [guard], which
/// takes a TERM as it next runs it, to end (mechanics only).
Future<void> _armed(String folder, Process guard) async {
  await File('$folder/armed').writeAsString(_groupOf(guard));
  await until(
    () => !File('$folder/armed').existsSync(),
    what: 'the guard running its tool',
  );
  await until(() => !_runs(guard.pid), what: 'the guard\'s end');
}

/// Starts the guard in a process group of its own, as a land's runner is,
/// over a run that goes on till it's ended, which writes its pid to
/// [folder]'s `run`, and waits for it. The tool [sendsTerm] runs is a
/// script that, once [folder]'s `armed` names the guard's process group and
/// it's run with [sendsTerm]'s words, sends the group a TERM and goes on a
/// while, else runs the tool itself. The guard starts as one a land's
/// runner starts through its login shell does, its broken pipes ending it
/// unless it says otherwise: Dart's own children ignore them (mechanics
/// only).
Future<Process> _guarding(String folder, {required String sendsTerm}) async {
  final path = Platform.environment['PATH']!;
  final tool = sendsTerm.split(' ').first;
  writeExecutable(
    '$folder/tools/$tool',
    '#!/bin/bash\n'
        'PATH=\'$path\'\n'
        'if [ "$tool \$*" = "$sendsTerm" ] && [ -s $folder/armed ]; then\n'
        '  guard=\$(cat $folder/armed); rm $folder/armed\n'
        '  kill -TERM -- "-\$guard"; sleep 5\n'
        'fi\n'
        'exec $tool "\$@"\n',
  );
  final guard = await Process.start(
    'perl',
    [
      '-e',
      r'$SIG{PIPE} = "DEFAULT"; exec @ARGV or exit 127',
      File(
        '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
      ).absolute.path,
      '$folder/run.log',
      '/bin/sh',
      '-c',
      'PATH=\'$path\'; echo \$\$ > $folder/run; while :; do sleep 0.2; done',
    ],
    workingDirectory: folder,
    environment: {
      'GUARD_OWN_COPY': '1',
      'GUARD_STATE': '$folder/state',
      'GUARD_TMP_ROOT': folder,
      'GUARD_PROFILE': 'small',
      'MAX_MEMORY': '256M',
      'MAX_CPUS': '1',
      'GUARD_WAIT': '0',
      'GUARD_CPU_WAIT': '0',
      'SAMPLE_SECONDS': '1',
      'MIN_DISK_MB': '0',
      'MIN_AVAILABLE_MB': '0',
      'PATH': '$folder/tools:$path',
    },
    mode: ProcessStartMode.detachedWithStdio,
  );
  addTearDown(() {
    for (final pid in [guard.pid, _runOf(folder)]) {
      if (_runs(pid)) Process.killPid(pid, ProcessSignal.sigkill);
    }
  });
  await until(
    () => File('$folder/run').existsSync() && _runOf(folder) > 0,
    what: 'the guard\'s run',
  );
  return guard;
}

/// The pid of the run [_guarding] started in [folder], 0 before it wrote
/// it.
int _runOf(String folder) =>
    int.tryParse(File('$folder/run').readAsStringSync().trim()) ?? 0;

/// [guard]'s process group, its own ([_guarding]).
String _groupOf(Process guard) {
  final shown = Process.runSync('ps', ['-o', 'pgid=', '-p', '${guard.pid}']);
  return '${shown.stdout}'.trim();
}

/// Whether process [pid] runs, neither gone nor waiting to be reaped.
bool _runs(int pid) {
  final shown = Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']);
  final state = '${shown.stdout}'.trim();
  return state.isNotEmpty && !state.startsWith('Z');
}
