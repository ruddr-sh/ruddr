import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/guard_runs.dart';

/// The memory a guarded run expects while no run of its words came before
/// it (guarded-test.sh, *memory*): what the middle one of the last 20 runs
/// of its kind took, once there are five (S801), else what 98 in 100 of its
/// profile's last 200 runs without a name did (S797), with their files where
/// its own go, and never more than its cap. While they are under 20, it
/// expects its cap, as a named run with no history does. Each runs this
/// checkout's guard in a scratch folder, with a history, a ledger and no
/// drive of its own, its temporary files in memory unless a test says
/// otherwise.
void main() {
  group(
    'Given a history of 300 small runs with their files in memory, the first 100 of 5000 MB, '
    'and the last 200 of 1000 MB to 2990 MB, 10 MB more each, the largest first,',
    () {
      late String folder;

      setUp(() async {
        folder = await scratchFolder('guard');
        await writeHistory(folder, [
          for (var run = 0; run < 100; run++)
            'small 1$run 5000 $_time 0 memory',
          for (var run = 0; run < 200; run++)
            'small 2$run ${2990 - run * 10} $_time 0 memory',
        ]);
      });

      test(
        'when a small run of new words is guarded, '
        'then it expects what 98 in 100 of the last 200 took, 2950 MB.',
        () async {
          final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

          expect(run.summary['expected_mb'], '2950');
        },
      );

      test(
        'when a small run of new words capped at 2G is guarded, '
        'then it expects its cap, 2048 MB.',
        () async {
          final run = await _guarded(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '2G',
          });

          expect(run.summary['expected_mb'], '2048');
        },
      );

      test(
        'when a small run named "land app tests", the first of its name, is guarded, '
        'then it expects its cap, 6144 MB.',
        () async {
          final run = await _guarded(folder, {
            'GUARD_PROFILE': 'small',
            'GUARD_KEY': 'land app tests',
          });

          expect(run.summary['expected_mb'], '6144');
        },
      );

      test(
        'when a small run of new words with its files on disk is guarded, '
        'then it expects its cap, 6144 MB.',
        () async {
          final run = await _guarded(folder, {
            'GUARD_PROFILE': 'small',
            'GUARD_TMP_ROOT': await _onDisk('guard-unseen-runs'),
          });

          expect(run.summary['expected_mb'], '6144');
        },
      );

      test(
        'when a suite run of new words is guarded, '
        'then it expects its cap, 13312 MB.',
        () async {
          final run = await _guarded(folder, {'GUARD_PROFILE': 'suite'});

          expect(run.summary['expected_mb'], '13312');
        },
      );

      test(
        'when 200 suite runs of 12000 MB come after them, and a small run of new words is guarded, '
        'then it expects what the small ones took, 2950 MB.',
        () async {
          await writeHistory(folder, [
            for (var run = 0; run < 200; run++)
              'suite 3$run 12000 $_time 0 memory',
          ]);
          final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

          expect(run.summary['expected_mb'], '2950');
        },
      );

      test(
        'when 600 land runs of 6000 MB come after them, one more run ends, and a small run of new words is guarded, '
        'then it still expects what the 200 took, 2950 MB.',
        () async {
          await writeHistory(folder, [
            for (var run = 0; run < 600; run++)
              'small 4$run 6000 $_time 0 named',
          ]);
          await _guarded(folder, {
            'GUARD_PROFILE': 'small',
            'GUARD_KEY': 'land app tests',
          }, _holding50);
          final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

          expect(run.summary['expected_mb'], '2950');
        },
      );

      test(
        'when a small run that holds 50 MB is guarded twice, '
        'then the second expects 512 MB, the least a run expects, from the first alone.',
        () async {
          await _guarded(folder, {'GUARD_PROFILE': 'small'}, _holding50);
          final again = await _guarded(folder, {
            'GUARD_PROFILE': 'small',
          }, _holding50);

          expect(again.summary['expected_mb'], '512');
        },
      );
    },
  );

  group(
    'Given a history of 200 small runs of 3000 MB, whose lines say nothing of where their files were, as guards before S797 wrote them,',
    () {
      late String folder;

      setUp(() async {
        folder = await scratchFolder('guard');
        await writeHistory(folder, [
          for (var run = 0; run < 200; run++) 'small 1$run 3000 $_time 0',
        ]);
      });

      test(
        'when a small run of new words with its files in memory is guarded, '
        'then it expects 3000 MB, as all but a few had theirs there.',
        () async {
          final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

          expect(run.summary['expected_mb'], '3000');
        },
      );
    },
  );

  group(
    'Given a history of 180 small runs of scripts, of 5000 MB each, then 20 more of 4000 MB, '
    'and of five of `dart test` with one or two files, of 1000 MB to 1400 MB, and five of `dart test -j 4` with more than eight, of 2000 MB to 2400 MB, '
    'and of five of `flutter test` with one or two files, of 3000 MB to 3400 MB, and four of `flutter test` with a folder, of 600 MB each,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = await scratchFolder('guard');
        path = _testTools(folder);
        await Directory('$folder/test').create();
        await writeHistory(folder, [
          for (var run = 0; run < 180; run++)
            'small 1$run 5000 $_time 0 memory other',
          for (var run = 0; run < 20; run++)
            'small 2$run 4000 $_time 0 memory other',
          for (final mb in [1400, 1000, 1200, 1100, 1300])
            'small 3$mb $mb $_time 0 memory dart/all/few',
          for (final mb in [2400, 2000, 2200, 2100, 2300])
            'small 4$mb $mb $_time 0 memory dart/4/many',
          for (final mb in [3400, 3000, 3200, 3100, 3300])
            'small 5$mb $mb $_time 0 memory flutter/all/few',
          for (var run = 0; run < 4; run++)
            'small 6$run 600 $_time 0 memory flutter/all/folder',
        ]);
      });

      test(
        'when a small run of `dart test` with one new file is guarded, '
        'then it expects what the middle one of `dart test` with one or two took, 1200 MB.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small'},
            ['dart', 'test', 'test/a_test.dart'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '1200');
        },
      );

      test(
        'when a small run of `dart test -j 4` with two new files, which run at once all the same, is guarded, '
        'then it expects what the middle one of `dart test` with one or two took, 1200 MB.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small'},
            ['dart', 'test', '-j', '4', 'test/a_test.dart', 'test/b_test.dart'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '1200');
        },
      );

      test(
        'when a small run of `dart test --concurrency=4` with nine new files is guarded, '
        'then it expects what the middle one of `dart test -j 4` with more than eight took, 2200 MB.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small'},
            ['dart', 'test', '--concurrency=4', ..._nineFiles],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '2200');
        },
      );

      test(
        'when a small run of `dart test` with nine new files and no -j, the first of its kind, is guarded, '
        'then it expects what 98 in 100 of the last 200 small runs took, 5000 MB.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small'},
            ['dart', 'test', ..._nineFiles],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '5000');
        },
      );

      test(
        'when a small run of `flutter test` with one new file is guarded, '
        'then it expects what the middle one of `flutter test` with one or two took, 3200 MB.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small'},
            ['flutter', 'test', 'test/a_test.dart'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '3200');
        },
      );

      test(
        'when a small run of `flutter test` with a folder, whose kind has four runs, is guarded, '
        'then it expects what 98 in 100 of the last 200 small runs took, 5000 MB.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small'},
            ['flutter', 'test', 'test'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '5000');
        },
      );

      test(
        'when a small run of a new script is guarded, '
        'then it expects what the middle one of the last 20 scripts took, 4000 MB.',
        () async {
          final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

          expect(run.summary['expected_mb'], '4000');
        },
      );

      test(
        'when a small run of `dart test` with one new file, capped at 1G, is guarded, '
        'then it expects its cap, 1024 MB.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small', 'MAX_MEMORY': '1G'},
            ['dart', 'test', 'test/a_test.dart'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '1024');
        },
      );

      test(
        'when a small run of `dart test` with one new file, its files on disk, is guarded, '
        'then it expects its cap, 6144 MB, as those of its kind had theirs in memory.',
        () async {
          final run = await _guarded(
            folder,
            {
              'GUARD_PROFILE': 'small',
              'GUARD_TMP_ROOT': await _onDisk('guard-unseen-runs'),
            },
            ['dart', 'test', 'test/a_test.dart'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '6144');
        },
      );

      test(
        'when a suite run of `dart test` with one new file is guarded, '
        'then it expects its cap, 13312 MB, as those of its kind were small.',
        () async {
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'suite'},
            ['dart', 'test', 'test/a_test.dart'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '13312');
        },
      );

      test(
        'when 600 small runs of scripts, of 5000 MB each, come after them, one more run ends, and `dart test` with one new file is guarded, '
        'then it still expects what the middle one of its kind took, 1200 MB.',
        () async {
          await writeHistory(folder, [
            for (var run = 0; run < 600; run++)
              'small 7$run 5000 $_time 0 memory other',
          ]);
          await _guarded(folder, {'GUARD_PROFILE': 'small'}, _holding50);
          final run = await _guarded(
            folder,
            {'GUARD_PROFILE': 'small'},
            ['dart', 'test', 'test/a_test.dart'],
            null,
            path,
          );

          expect(run.summary['expected_mb'], '1200');
        },
      );
    },
  );

  test(
    'Given a history of four small runs of `flutter test -j 2` with three to eight files, of 1000 MB each, '
    'when one of `flutter test -j2` with three files, which holds 50 MB, ends, and one of `flutter test --concurrency 2` with four others is guarded, '
    'then it expects what the middle one of the five took, 1000 MB.',
    () async {
      final folder = await scratchFolder('guard');
      final path = _testTools(folder);
      await writeHistory(folder, [
        for (var run = 0; run < 4; run++)
          'small 1$run 1000 $_time 0 memory flutter/2/some',
      ]);

      await _guarded(
        folder,
        {'GUARD_PROFILE': 'small'},
        ['flutter', 'test', '-j2', ..._nineFiles.take(3)],
        null,
        path,
      );
      final run = await _guarded(
        folder,
        {'GUARD_PROFILE': 'small'},
        ['flutter', 'test', '--concurrency', '2', ..._nineFiles.skip(5)],
        null,
        path,
      );

      expect(run.summary['expected_mb'], '1000');
    },
  );

  test(
    'Given a history of 20 small runs of 1000 MB to 2900 MB, 100 MB more each, '
    'when a small run of new words is guarded, '
    'then it expects what the largest of them took, 2900 MB.',
    () async {
      final folder = await scratchFolder('guard');
      await writeHistory(folder, [
        for (var run = 0; run < 20; run++)
          'small 1$run ${1000 + run * 100} $_time 0 memory',
      ]);

      final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

      expect(run.summary['expected_mb'], '2900');
    },
  );

  test(
    'Given a history of 19 small runs of 1000 MB, '
    'when a small run of new words is guarded, '
    'then it expects its cap, 6144 MB.',
    () async {
      final folder = await scratchFolder('guard');
      await writeHistory(folder, [
        for (var run = 0; run < 19; run++) 'small 1$run 1000 $_time 0 memory',
      ]);

      final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

      expect(run.summary['expected_mb'], '6144');
    },
  );

  test(
    'Given no history, '
    'when a small run is guarded, '
    'then it expects its cap, 6144 MB.',
    () async {
      final folder = await scratchFolder('guard');

      final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

      expect(run.summary['expected_mb'], '6144');
    },
  );

  group(
    'Given a history of 20 small runs with their files on disk, of 1000 MB to 2900 MB, 100 MB more each, and of 20 with theirs in memory, of 3000 MB each,',
    () {
      late String folder;

      setUp(() async {
        folder = await scratchFolder('guard');
        await writeHistory(folder, [
          for (var run = 0; run < 20; run++)
            'small 1$run ${1000 + run * 100} $_time 0 disk',
          for (var run = 0; run < 20; run++) 'small 2$run 3000 $_time 0 memory',
        ]);
      });

      test(
        'when a small run of new words with its files on disk is guarded, '
        'then it expects what the largest of those on disk took, 2900 MB.',
        () async {
          final run = await _guarded(folder, {
            'GUARD_PROFILE': 'small',
            'GUARD_TMP_ROOT': await _onDisk('guard-unseen-runs'),
          });

          expect(run.summary['expected_mb'], '2900');
        },
      );

      test(
        'when a small run of new words with its files in memory is guarded, '
        'then it expects what those in memory took, 3000 MB.',
        () async {
          final run = await _guarded(folder, {'GUARD_PROFILE': 'small'});

          expect(run.summary['expected_mb'], '3000');
        },
      );
    },
  );

  test(
    'Given a history of 19 small runs with their files on disk, of 1000 MB each, '
    'when a small run that holds 50 MB ends with its files on disk, and one of new words with its files there is guarded, '
    'then it expects what the 20 took, 1000 MB.',
    () async {
      final folder = await scratchFolder('guard');
      final onDisk = await _onDisk('guard-unseen-runs');
      await writeHistory(folder, [
        for (var run = 0; run < 19; run++) 'small 1$run 1000 $_time 0 disk',
      ]);

      await _guarded(folder, {
        'GUARD_PROFILE': 'small',
        'GUARD_TMP_ROOT': onDisk,
      }, _holding50);
      final run = await _guarded(folder, {
        'GUARD_PROFILE': 'small',
        'GUARD_TMP_ROOT': onDisk,
      });

      expect(run.summary['expected_mb'], '1000');
    },
  );

  group(
    'Given a folder in memory with 100 MB of room, short of what any run expects, as GUARD_MEMORY, no GUARD_TMP_ROOT, '
    'and a folder to run in that is in memory too, as a worktree in /dev/shm,',
    () {
      late String folder;
      late String work;
      late Map<String, String> settings;
      late String path;

      setUp(() async {
        folder = await scratchFolder('guard');
        work = await scratchFolder('work');
        final memory = await scratchFolder('memory');
        settings = {
          'GUARD_PROFILE': 'small',
          'GUARD_MEMORY': memory,
          'GUARD_TMP_ROOT': '',
        };
        path = roomsPath('$folder/tools', {memory: 100, work: 99999});
      });

      test(
        'when a small run of new words is guarded there, after 20 with their files in memory, of 3000 MB each, '
        'then it expects what they took, 3000 MB, as its files are in memory.',
        () async {
          await writeHistory(folder, [
            for (var run = 0; run < 20; run++)
              'small 1$run 3000 $_time 0 memory',
          ]);

          final run = await _guarded(folder, settings, _ran, work, path);

          expect(run.summary['expected_mb'], '3000');
        },
      );

      test(
        'when a small run that holds 50 MB ends there, after 19 with their files in memory, of 1000 MB each, and one of new words is guarded, '
        'then it expects what the 20 took, 1000 MB.',
        () async {
          await writeHistory(folder, [
            for (var run = 0; run < 19; run++)
              'small 1$run 1000 $_time 0 memory',
          ]);

          await _guarded(folder, settings, _holding50, work, path);
          final run = await _guarded(folder, settings, _ran, work, path);

          expect(run.summary['expected_mb'], '1000');
        },
      );
    },
  );

  test(
    'Given a history of 20 small runs of 600 MB, and a small run of new words going, capped at six tenths of the memory the machine has free, '
    'when another of new words with that cap is guarded, '
    'then it starts beside the first at once.',
    () async {
      final folder = await scratchFolder('guard');
      await writeHistory(folder, [
        for (var run = 0; run < 20; run++) 'small 1$run 600 $_time 0 memory',
      ]);
      final cap = _freeMb() * 6 ~/ 10;
      final first = await _going(folder, {'MAX_MEMORY': '${cap}M'});

      final second = await GuardRun.start(folder, {
        ..._settings,
        'GUARD_PROFILE': 'small',
        'MAX_MEMORY': '${cap}M',
        'GUARD_WAIT': '1',
      }, _ran);
      final exit = await untilDone(second.ended, 'the second');

      expect(
        [second.waits, exit, second.logLines, first.summary],
        [<String>[], 0, contains('ran'), isEmpty],
      );
    },
  );

  test(
    'Given a history of 19 small runs of 600 MB, and a small run of new words going, capped at six tenths of the memory the machine has free, '
    'when another of new words with that cap is guarded, '
    'then it waits for its cap, as the first may still take its own.',
    () async {
      final folder = await scratchFolder('guard');
      await writeHistory(folder, [
        for (var run = 0; run < 19; run++) 'small 1$run 600 $_time 0 memory',
      ]);
      final cap = _freeMb() * 6 ~/ 10;
      await _going(folder, {'MAX_MEMORY': '${cap}M'});

      final second = await GuardRun.start(folder, {
        ..._settings,
        'GUARD_PROFILE': 'small',
        'MAX_MEMORY': '${cap}M',
        'GUARD_WAIT': '1',
      }, _ran);

      expect(
        await untilDone(second.firstWait, 'the second'),
        startsWith('GUARD: waiting for room: needs $cap MB with '),
      );
    },
  );
}

/// Adds [lines] to the history of the guards in [folder], each as the
/// guard writes it: its profile, its key, its memory in MB, when it ended,
/// its disk, then `named`, or where its files were, and its kind.
Future<void> writeHistory(String folder, List<String> lines) async {
  final file = File('$folder/state/history');
  await file.parent.create(recursive: true);
  await file.writeAsString(
    lines.map((line) => '$line\n').join(),
    mode: FileMode.append,
  );
}

/// When the runs of a test's history ended, in seconds.
final _time = DateTime.now().millisecondsSinceEpoch ~/ 1000;

/// What every run here takes from the machine, whatever its scenario: one
/// CPU, waited for by none, no floor of memory or disk, a start at once,
/// and a sample each second.
const _settings = {
  'GUARD_CPU_WAIT': '0',
  'GUARD_WAIT': '0',
  'MAX_CPUS': '1',
  'MIN_AVAILABLE_MB': '0',
  'MIN_DISK_MB': '0',
  'SAMPLE_SECONDS': '1',
};

/// Starts a small run under the guard in [folder] with [settings] over
/// [_settings], which goes on till the test ends; once its command runs.
Future<GuardRun> _going(String folder, Map<String, String> settings) async {
  final run = await GuardRun.start(
    folder,
    {..._settings, 'GUARD_PROFILE': 'small', ...settings},
    ['sh', '-c', 'touch going && exec tail -f /dev/null'],
  );
  await until(
    () => File('$folder/going').existsSync(),
    what: 'the first run going',
  );
  return run;
}

/// Runs [command] under the guard in [folder], or [at] when given, with
/// [settings] over [_settings] and [path] as its PATH when given, to its
/// end.
Future<GuardRun> _guarded(
  String folder,
  Map<String, String> settings, [
  List<String> command = _ran,
  String? at,
  String? path,
]) async {
  final run = await GuardRun.start(
    folder,
    {..._settings, ...settings},
    command,
    at: at,
    path: path,
  );
  await untilDone(run.ended, 'the guarded run');
  return run;
}

/// A command that says it ran.
const _ran = ['echo', 'ran'];

/// A command that holds 50 MB for two seconds, as the guard samples it
/// each second.
const _holding50 = [
  'python3',
  '-c',
  'import time; held = b"a" * (50 * 1048576); time.sleep(2)',
];

/// Nine test files' paths; the stand-ins of [_testTools] never open them.
const _nineFiles = [
  'test/a_test.dart',
  'test/b_test.dart',
  'test/c_test.dart',
  'test/d_test.dart',
  'test/e_test.dart',
  'test/f_test.dart',
  'test/g_test.dart',
  'test/h_test.dart',
  'test/i_test.dart',
];

/// A PATH with a `dart` and a `flutter` first, in [folder], each of which
/// holds 50 MB for two seconds, as [_holding50], whatever it's given.
String _testTools(String folder) {
  for (final tool in ['dart', 'flutter']) {
    writeExecutable(
      '$folder/tools/$tool',
      "#!/bin/sh\nexec python3 -c '${_holding50.last}'\n",
    );
  }
  return '$folder/tools:${Platform.environment['PATH']}';
}

/// A new folder on disk, named for [prefix], gone after the test that made
/// it: under /var/tmp, as the TMPDIR of a guarded run is in memory.
Future<String> _onDisk(String prefix) async {
  final folder = await Directory('/var/tmp').createTemp('$prefix.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// The memory the machine has free now, in MB, as the guard reads it.
int _freeMb() {
  final line = File('/proc/meminfo').readAsLinesSync().firstWhere(
    (line) => line.startsWith('MemAvailable:'),
  );
  return int.parse(line.split(RegExp(r'\s+'))[1]) ~/ 1024;
}
