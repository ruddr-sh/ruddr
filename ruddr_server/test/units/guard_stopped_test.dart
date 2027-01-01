import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/guard_runs.dart' show GuardRun, lookedOnceReady, onceReadyPath;

/// The guard's word on a run it stops itself (S438; guarded-test.sh,
/// `GUARD_STOPPED`): one line, why it stopped it, in the file that names,
/// which a land's check on another machine reads to check again here. And
/// a TERM to the guard, as a land's check's stop sends its process group,
/// ends its run with it wherever it lands (S510). Its run takes an INT as
/// it would with no guard, so a script it runs, as tool/ci/app.sh, can end
/// its batches on a stop's (S538). The guard takes the first word to stop
/// whatever it's at (L762): bash lost one now and then that came as it read
/// what a program printed, so the tests here hold it at such a program, one
/// that never answers, as on a disk that hangs.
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

  test(
    'Given a guard whose look at what its run\'s files take never comes back, '
    'when the guard alone is sent a TERM, '
    'then it ends with 143, its run with it, its cleanup done (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final guarded = await GuardRun.start(
        folder,
        _atOnce,
        _tillEnded(folder),
        path: _neverAnswers(folder, 'du', asked: '-sm $folder/tmp/*'),
      );
      _letsGoAfter(folder);
      await _held(folder);

      final exit = await untilDone(guarded.stop(), 'the guard\'s end');

      expect(
        [exit, _runs(_runOf(folder)), _leftIn(folder)],
        [143, isFalse, isEmpty],
      );
    },
  );

  group(
    'Given a guard that gives a look five seconds, '
    'and whose look at what its run\'s files take never comes back, ignoring a TERM, '
    'when the guard alone is sent an INT, as a land\'s stop sends it first,',
    () {
      late String folder;
      late int exit;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        final guarded = await GuardRun.start(
          folder,
          {..._atOnce, 'GUARD_LOOK_SECONDS': '5'},
          _tillEnded(folder),
          path: _neverAnswers(
            folder,
            'du',
            asked: '-sm $folder/tmp/*',
            ignoring: 'TERM',
          ),
        );
        _letsGoAfter(folder);
        await _held(folder);

        guarded.interrupt();
        exit = await untilDone(guarded.ended, 'the guard\'s end');
      });

      test('then its run takes the INT (L762).', () {
        expect(File('$folder/took').readAsStringSync(), 'INT\n');
      });

      test('then it ends with 130, its cleanup done (L762).', () {
        expect([exit, _leftIn(folder)], [130, isEmpty]);
      });

      test('then the program it looked by has ended with it (L762).', () {
        expect(_runs(_heldAt(folder)), isFalse);
      });
    },
  );

  test(
    'Given a guard that gives a look five seconds, '
    'and whose look at what its run\'s files take never comes back, '
    'when its run ends well by itself, '
    'then the guard passes, with exit 0 (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final guarded = await GuardRun.start(
        folder,
        {..._atOnce, 'GUARD_LOOK_SECONDS': '5'},
        ['sh', '-c', 'until [ -e $folder/held ]; do sleep 0.1; done'],
        path: _neverAnswers(folder, 'du', asked: '-sm $folder/tmp/*'),
      );
      _letsGoAfter(folder);

      final exit = await untilDone(guarded.ended, 'the guard\'s end');

      expect(exit, 0);
    },
  );

  test(
    'Given a guard whose look at what the tree\'s builds hold, before it starts its run, never comes back, '
    'when the guard alone is sent a TERM, '
    'then it ends with 143, its cleanup done, its run never started (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final guarded = await GuardRun.start(
        folder,
        _atOnce,
        _tillEnded(folder),
        path: _neverAnswers(folder, 'du', asked: '*/.dart_tool'),
      );
      _letsGoAfter(folder);
      await _held(folder);

      final exit = await untilDone(guarded.stop(), 'the guard\'s end');

      expect(
        [exit, _leftIn(folder), File('$folder/run').existsSync()],
        [143, isEmpty, isFalse],
      );
    },
  );

  test(
    'Given a guard whose trial of a scope, before it starts its run, never comes back, '
    'when the guard alone is sent an INT, as a land\'s stop sends it first, '
    'then it ends with 130, its cleanup done, its run never started (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final guarded = await GuardRun.start(
        folder,
        _atOnce,
        _tillEnded(folder),
        path: _neverAnswers(folder, 'systemd-run', asked: '*--scope*true'),
      );
      _letsGoAfter(folder);
      await _held(folder);

      guarded.interrupt();
      final exit = await untilDone(guarded.ended, 'the guard\'s end');

      expect(
        [exit, _leftIn(folder), File('$folder/run').existsSync()],
        [130, isEmpty, isFalse],
      );
    },
  );

  test(
    'Given a guard that readies Flutter\'s settings for a `flutter test`, by a program that never answers, '
    'when the guard alone is sent a TERM, '
    'then it ends with 143, its cleanup done, that `flutter test` never started (L762).',
    () async {
      final folder = await scratchFolder('guard');
      writeExecutable('$folder/flutter', '#!/bin/sh\n: > $folder/run\n');
      final guarded = await GuardRun.start(
        folder,
        _atOnce,
        ['$folder/flutter', 'test'],
        path: _neverAnswers(folder, 'ln', asked: '-s -- . *'),
      );
      _letsGoAfter(folder);
      await _held(folder);

      final exit = await untilDone(guarded.stop(), 'the guard\'s end');

      expect(
        [exit, _leftIn(folder), File('$folder/run').existsSync()],
        [143, isEmpty, isFalse],
      );
    },
  );

  test(
    'Given a guard whose run is about to start, what launches it held before it has a process group of its own, '
    'when the guard alone is sent an INT, as a land\'s stop sends it first, '
    'then it ends with 130, its cleanup done, its run never started (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final guarded = await GuardRun.start(
        folder,
        _atOnce,
        _tillEnded(folder),
        path: _neverAnswers(folder, 'env', asked: '--default-signal*'),
      );
      _letsGoAfter(folder);
      await _held(folder);

      guarded.interrupt();
      final exit = await untilDone(guarded.ended, 'the guard\'s end');

      expect(
        [
          exit,
          _leftIn(folder),
          _runs(_heldAt(folder)),
          File('$folder/run').existsSync(),
        ],
        [130, isEmpty, isFalse, isFalse],
      );
    },
  );

  test(
    'Given a guard whose run is about to start, what launches it held in a process group of its own, before the run has a scope, '
    'when the guard alone is sent a TERM, '
    'then it ends with 143, its cleanup done, its run never started (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final guarded = await GuardRun.start(
        folder,
        _atOnce,
        _tillEnded(folder),
        path: _neverAnswers(folder, 'systemd-run', asked: '*--unit=*'),
      );
      _letsGoAfter(folder);
      await _held(folder);

      final exit = await untilDone(guarded.stop(), 'the guard\'s end');

      expect(
        [
          exit,
          _leftIn(folder),
          _runs(_heldAt(folder)),
          File('$folder/run').existsSync(),
        ],
        [143, isEmpty, isFalse, isFalse],
      );
    },
  );

  test(
    'Given a guard whose look at a drive\'s room, as it waits for its own, never comes back, '
    'when the guard alone is sent an INT, as a land\'s stop sends it first, '
    'then it ends by it, its place given up, its run never started (L762).',
    () async {
      final folder = await scratchFolder('guard');
      await File('$folder/drive').writeAsString('1 $folder\n');
      final guarded = await GuardRun.start(
        folder,
        {..._atOnce, 'GUARD_WAIT': '1', 'GUARD_DRIVE': '$folder/drive'},
        _tillEnded(folder),
        path: _neverAnswers(folder, 'df', asked: '-PB1 -- $folder'),
      );
      _letsGoAfter(folder);
      await _held(folder);

      guarded.interrupt();
      final exit = await untilDone(guarded.ended, 'the guard\'s end');

      expect(
        [exit, _leftIn(folder), File('$folder/run').existsSync()],
        [-ProcessSignal.sigint.signalNumber, isEmpty, isFalse],
      );
    },
  );

  test(
    'Given a guard that waits for more free memory than this machine has, between two looks at it, '
    'when the guard alone is sent an INT, as a land\'s stop sends it first, '
    'then it ends by it, its place given up, its run never started (L762).',
    () async {
      final folder = await scratchFolder('guard');
      final guarded = await GuardRun.start(
        folder,
        {..._atOnce, 'GUARD_WAIT': '1', 'MIN_AVAILABLE_MB': '99999999'},
        _tillEnded(folder),
        path: _nappingPath(folder),
      );
      await until(
        () => File('$folder/napping').existsSync(),
        what: 'the guard waiting to look again',
      );

      guarded.interrupt();
      final exit = await untilDone(guarded.ended, 'the guard\'s end');

      expect(
        [exit, _leftIn(folder), File('$folder/run').existsSync()],
        [-ProcessSignal.sigint.signalNumber, isEmpty, isFalse],
      );
    },
  );
}

/// What a guard here takes, unless its scenario says otherwise: a start at
/// once, no floor of memory or disk, and a sample each second.
const _atOnce = {
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '256M',
  'MAX_CPUS': '1',
  'GUARD_WAIT': '0',
  'GUARD_CPU_WAIT': '0',
  'SAMPLE_SECONDS': '1',
  'MIN_DISK_MB': '0',
  'MIN_AVAILABLE_MB': '0',
};

/// A run of bash that writes its pid to [folder]'s `run` and goes on till
/// it's ended, noting an INT it ends on in `took`.
List<String> _tillEnded(String folder) => [
  '/bin/bash',
  '-c',
  'trap "echo INT > $folder/took; exit 0" INT; echo \$\$ > $folder/run; '
      'while :; do sleep 0.2; done',
];

/// A PATH with a [tool] first, in [folder]'s `tools`, that never answers
/// when asked with words that match [asked], as a shell matches them: it
/// writes its pid to [folder]'s `held` and goes on, whatever signal it's
/// [ignoring], till [_letsGoAfter]. It leaves the rest to this machine's own
/// (mechanics only).
String _neverAnswers(
  String folder,
  String tool, {
  required String asked,
  String ignoring = '',
}) {
  final path = Platform.environment['PATH']!;
  // Quoted but for its stars, as `$folder` may hold what a shell reads.
  final pattern = asked.split('*').map((part) => "'$part'").join('*');
  writeExecutable(
    '$folder/tools/$tool',
    '#!/bin/bash\n'
        "PATH='$path'\n"
        'case "\$*" in\n'
        '  $pattern)\n'
        '${ignoring.isEmpty ? '' : "    trap '' $ignoring\n"}'
        '    echo \$\$ > $folder/held\n'
        '    while [ -d $folder ] && [ ! -e $folder/let-go ]; do\n'
        '      sleep 0.02\n'
        '    done\n'
        '    ;;\n'
        'esac\n'
        'exec $tool "\$@"\n',
  );
  return '$folder/tools:$path';
}

/// Waits till a guard is held at the program of [_neverAnswers] in
/// [folder].
Future<void> _held(String folder) => until(
  () => File('$folder/held').existsSync() && _heldAt(folder) > 0,
  what: 'the guard held at a program',
);

/// The pid of that program, 0 before it wrote it.
int _heldAt(String folder) =>
    int.tryParse(File('$folder/held').readAsStringSync().trim()) ?? 0;

/// Lets the program of [_neverAnswers] in [folder] go once the test ended,
/// so a guard that still waits for it can end too (mechanics only).
void _letsGoAfter(String folder) =>
    addTearDown(() => File('$folder/let-go').create());

/// What a guard in [folder] left of its run there once it ended: its place
/// in the line, its lease, its records, its temporary folder and its own
/// words.
List<String> _leftIn(String folder) {
  final state = Directory('$folder/state').listSync();
  return [
    for (final file in state.whereType<File>())
      if (file.path.endsWith('/ledger') || file.path.endsWith('/waiting'))
        ...file.readAsLinesSync()
      else if (file.path.contains('/said.'))
        file.path,
    for (final kept in ['state/going', 'state/disk', 'tmp'])
      for (final entry in Directory('$folder/$kept').listSync()) entry.path,
  ];
}

/// A PATH with a `sleep` first, in [folder]'s `tools`, that makes the file
/// `napping` in [folder] as it starts (mechanics only).
String _nappingPath(String folder) {
  final path = Platform.environment['PATH']!;
  writeExecutable(
    '$folder/tools/sleep',
    '#!/bin/sh\n: > $folder/napping\nPATH=\'$path\'\nexec sleep "\$@"\n',
  );
  return '$folder/tools:$path';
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
