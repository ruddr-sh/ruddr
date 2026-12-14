import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';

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
          final land = await _GuardRun.start(folder, {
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
          final run = await _GuardRun.start(folder, {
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
    'Given a land\'s run with GUARD_CPU_WAIT=0 that keeps 99999999 MB of memory free, more than the machine has, '
    'when it is guarded, '
    'then it waits for that memory, its command unrun.',
    () async {
      final folder = await newScratch('guard-cpu-wait');

      final land = await _GuardRun.start(folder, {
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

      final run = await _GuardRun.start(folder, {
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
        final land = await _GuardRun.start(folder, {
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
          final member = await _GuardRun.start(folder, {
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
            ['GUARD: waiting for room: a land waits for room first', false],
          );
        },
      );
    },
  );
}

/// The guard, at this checkout's path.
final _guard = File(
  '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
).absolute.path;

/// A command that says it ran.
const _ran = ['echo', 'ran'];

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

/// A guarded run of a command, started in the background in a scratch
/// folder with the guard's settings it is given, over that folder's
/// ledger, temp root and no drive (mechanics only): the guard's own lines,
/// those that say it waits among them, as they come, and its log. It stops
/// with the test or group that started it.
final class _GuardRun {
  _GuardRun._(this._guardProcess, this._log) {
    unawaited(_guardProcess.stdout.drain<void>());
    _guardProcess.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            lines.add(line);
            if (!line.startsWith('GUARD: waiting for room: ')) return;
            waits.add(line);
            if (!_firstWait.isCompleted) _firstWait.complete(line);
          },
          onDone: () {
            if (!_firstWait.isCompleted) _firstWait.complete(null);
            _read.complete();
          },
        );
  }

  /// Starts [command] under the guard in [folder], with [settings] over
  /// [folder]'s ledger, temp root and no drive, and with no other of the
  /// guard's settings: a land's check sets them for the tests it runs.
  static Future<_GuardRun> start(
    String folder,
    Map<String, String> settings,
    List<String> command,
  ) async {
    final log = '$folder/run-${_runs++}.log';
    final guardProcess = await Process.start(
      _guard,
      [log, ...command],
      workingDirectory: folder,
      includeParentEnvironment: false,
      environment: {
        for (final MapEntry(:key, :value) in Platform.environment.entries)
          if (!_guardSettings.hasMatch(key)) key: value,
        'GUARD_STATE': '$folder/state',
        'GUARD_TMP_ROOT': '$folder/tmp',
        'GUARD_DRIVE': '$folder/no-drive',
        ...settings,
      },
    );
    final run = _GuardRun._(guardProcess, log);
    addTearDown(run.stop);
    return run;
  }

  /// The names of the guard's settings.
  static final _guardSettings = RegExp(
    r'^(GUARD_\w+|MAX_MEMORY|MAX_CPUS|MIN_AVAILABLE_MB|MIN_DISK_MB|'
    r'MAX_QUIET_SECONDS|SAMPLE_SECONDS)$',
  );

  static var _runs = 0;

  final Process _guardProcess;
  final String _log;
  final _firstWait = Completer<String?>();
  final _read = Completer<void>();

  /// The guard's own lines, on its standard error, so far.
  final lines = <String>[];

  /// Each of [lines] that said the run waits for room.
  final waits = <String>[];

  /// The guard's first line saying the run waits for room, or null once it
  /// ended with none.
  Future<String?> get firstWait => _firstWait.future;

  /// The guard's exit, once it ended and each of its lines was read.
  Future<int> get ended async {
    final exit = await _guardProcess.exitCode;
    await _read.future;
    return exit;
  }

  /// The run's log, its guard's lines and its command's, as it is now.
  List<String> get logLines => File(_log).readAsLinesSync();

  /// Stops the guard, as an interrupted land does, and waits for its end.
  Future<int> stop() {
    _guardProcess.kill();
    return ended;
  }
}
