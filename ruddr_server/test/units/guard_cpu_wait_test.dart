import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// A land's check starts once the machine has its memory and disk, and
/// takes its CPUs by its weight (S450): a guarded run with
/// GUARD_CPU_WAIT=0, as team.yaml's land guard sets it, waits for no idle
/// CPU and starts at its own CPU cap, its cgroup's weight sharing the CPUs
/// with the runs going; it still waits for memory as before, holding its
/// place in the line; a run with the default still waits for half its CPUs
/// to be idle. Each runs this checkout's guard in a scratch folder, with a
/// ledger, a temp root and no drive of its own, none of the guard's
/// settings of the run it is in passed on. A run that started in the last
/// 30 s holds its CPUs in the guard's count, as they may not show yet:
/// that is how a run holds all the machine's CPUs here.
void main() {
  group(
    'Given another guarded run that started this second, holding all the machine\'s CPUs,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-cpu-wait');
        await Directory('$folder/state').create();
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        // Its ledger line: its id, the memory it expects, its lease's
        // end, its CPU cap, 0, its log's name and its start.
        await File('$folder/state/ledger').writeAsString(
          'other 0 ${now + 600} ${Platform.numberOfProcessors} 0 other.log '
          '$now\n',
        );
      });

      test(
        'when a land\'s run with GUARD_CPU_WAIT=0, weighing 100, with room for its memory and disk, capped at 2 CPUs, is guarded, '
        'then it starts at once, its cgroup holding it to its own 2 CPUs at its weight.',
        () async {
          final land = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'MAX_CPUS': '2',
            'GUARD_CPU_WAIT': '0',
            'GUARD_CPU_WEIGHT': '100',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _cgroupShown);
          await land.ended;

          expect(
            [land.waits, _cpusOf(land.logLines), _weightOf(land.logLines)],
            [<String>[], 2, 100],
          );
        },
      );

      test(
        'when a run with the default GUARD_CPU_WAIT, with room for its memory and disk, capped at 2 CPUs, is guarded, '
        'then it waits for 1 of its 2 CPUs to be idle, its command unrun.',
        () async {
          final run = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'MAX_CPUS': '2',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _ran);
          final wait = await run.firstWait;
          await run.stop();

          expect(
            [wait, run.logLines.contains('ran')],
            [
              matches(
                RegExp(
                  'needs 1 of 2 CPUs with [0-9]+ idle, '
                  '${Platform.numberOfProcessors} starting;',
                ),
              ),
              false,
            ],
          );
        },
      );
    },
  );

  test(
    'Given a guarded run of 2 CPUs that has just started, its GUARD_KEY "app few" and its log named "gradle build.log", a space in each, '
    'when another run is guarded, with no room for the memory it keeps free, '
    'then it waits, counting the 2 CPUs as starting, and its guard says nothing else (S801).',
    () async {
      final folder = await newScratch('guard-cpu-wait');
      await GuardRun.start(
        folder,
        {
          'GUARD_PROFILE': 'small',
          'GUARD_KEY': 'app few',
          'GUARD_WAIT': '0',
          'GUARD_CPU_WAIT': '0',
          'MAX_CPUS': '2',
          'MIN_AVAILABLE_MB': '0',
          'MIN_DISK_MB': '0',
        },
        ['sh', '-c', 'touch going && exec tail -f /dev/null'],
        logName: 'gradle build.log',
      );
      await until(
        () => File('$folder/going').existsSync(),
        what: 'the first run going',
      );

      final run = await GuardRun.start(folder, _noRoom, _ran);
      final wait = await run.firstWait;
      await run.stop();

      expect(
        [wait, run.lines],
        [contains(' idle, 2 starting;'), run.waits],
      );
    },
  );

  test(
    'Given an older guard\'s run of 2 CPUs that has just started, whose line in the ledger has a space in its log\'s name, "gradle build.log", '
    'when a run is guarded, with no room for the memory it keeps free, '
    'then it waits, counting the 2 CPUs as starting, and its guard says nothing else (S801).',
    () async {
      final folder = await newScratch('guard-cpu-wait');
      await Directory('$folder/state').create();
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await File(
        '$folder/state/ledger',
      ).writeAsString('other 0 ${now + 600} 2 0 gradle build.log $now\n');

      final run = await GuardRun.start(folder, _noRoom, _ran);
      final wait = await run.firstWait;
      await run.stop();

      expect(
        [wait, run.lines],
        [contains(' idle, 2 starting;'), run.waits],
      );
    },
  );

  test(
    'Given a land\'s run with GUARD_CPU_WAIT=0 that keeps 99999999 MB of memory free, more than the machine has, '
    'when it is guarded, '
    'then it waits for that memory, its command unrun.',
    () async {
      final folder = await newScratch('guard-cpu-wait');

      final land = await GuardRun.start(folder, {
        'GUARD_PROFILE': 'small',
        'MAX_MEMORY': '512M',
        'MAX_CPUS': '2',
        'GUARD_CPU_WAIT': '0',
        'GUARD_CPU_WEIGHT': '100',
        'MIN_AVAILABLE_MB': '99999999',
        'MIN_DISK_MB': '0',
      }, _ran);
      final wait = await land.firstWait;
      await land.stop();

      expect(
        [wait, land.logLines.contains('ran')],
        [
          matches(
            RegExp(
              '^GUARD: waiting for room: needs 512 MB with [0-9]+ MB free, '
              'the runs going may grow 0 MB and 99999999 MB stay free;',
            ),
          ),
          false,
        ],
      );
    },
  );

  test(
    'Given a run whose GUARD_CPU_WAIT is yes, '
    'when it is guarded, '
    'then the guard refuses it with exit 2, naming the setting\'s two values.',
    () async {
      final folder = await newScratch('guard-cpu-wait');

      final run = await GuardRun.start(folder, {
        'GUARD_PROFILE': 'small',
        'MAX_MEMORY': '512M',
        'MAX_CPUS': '1',
        'GUARD_CPU_WAIT': 'yes',
      }, _ran);
      final exit = await run.ended;

      expect(
        [exit, run.lines],
        [
          2,
          [
            'GUARD: GUARD_CPU_WAIT must be 1, to wait for idle CPUs, or 0, to '
                'start on memory and disk alone, got \'yes\'',
          ],
        ],
      );
    },
  );

  group(
    'Given a land\'s run with GUARD_CPU_WAIT=0, weighing 100, waiting for memory, as it keeps 99999999 MB free, more than the machine has,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-cpu-wait');
        final land = await GuardRun.start(folder, {
          'GUARD_PROFILE': 'small',
          'MAX_MEMORY': '512M',
          'MAX_CPUS': '2',
          'GUARD_CPU_WAIT': '0',
          'GUARD_CPU_WEIGHT': '100',
          'MIN_AVAILABLE_MB': '99999999',
          'MIN_DISK_MB': '0',
        }, _ran);
        await land.firstWait;
      });

      test(
        'when a member\'s run weighing 20, with room for its memory and disk, is guarded, '
        'then it waits, as a land waits for room first, its command unrun.',
        () async {
          final member = await GuardRun.start(folder, {
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '512M',
            'MAX_CPUS': '1',
            'GUARD_CPU_WEIGHT': '20',
            'MIN_AVAILABLE_MB': '0',
            'MIN_DISK_MB': '0',
          }, _ran);
          final wait = await member.firstWait;
          await member.stop();

          expect(
            [wait, member.logLines.contains('ran')],
            [
              matches(
                RegExp(
                  r'^GUARD: waiting for room: a land waits for room first; '
                  r'1 stands before it, due at [0-9]{2}:[0-9]{2}$',
                ),
              ),
              false,
            ],
          );
        },
      );
    },
  );
}

/// A command that says it ran.
const _ran = ['echo', 'ran'];

/// A small run of one CPU that keeps 99999999 MB of memory free, more than
/// a machine has, so it waits.
const _noRoom = {
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '512M',
  'MAX_CPUS': '1',
  'MIN_AVAILABLE_MB': '99999999',
  'MIN_DISK_MB': '0',
};

/// A command that prints its cgroup's CPU quota, `cpu.max`, and weight,
/// `cpu.weight`, each on a line of its own after its name.
const _cgroupShown = [
  'sh',
  '-c',
  r'cg=/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup); '
      r'echo "cpu.max $(cat "$cg/cpu.max")"; '
      r'echo "cpu.weight $(cat "$cg/cpu.weight")"',
];

/// The CPUs a run's cgroup quota gives it, as [_cgroupShown] printed it in
/// its log's [lines]: its quota over its period; null when it printed none.
int? _cpusOf(List<String> lines) {
  for (final line in lines) {
    final parts = line.split(' ');
    if (parts.length == 3 && parts[0] == 'cpu.max') {
      return int.parse(parts[1]) ~/ int.parse(parts[2]);
    }
  }
  return null;
}

/// The CPU weight of a run's cgroup, as [_cgroupShown] printed it in its
/// log's [lines]; null when it printed none.
int? _weightOf(List<String> lines) {
  for (final line in lines) {
    if (line.startsWith('cpu.weight ')) {
      return int.parse(line.substring('cpu.weight '.length));
    }
  }
  return null;
}
