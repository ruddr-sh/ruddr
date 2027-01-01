import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/guard_runs.dart';

/// Which guarded run stops when the machine's free memory falls under what
/// it keeps (S801; guarded-test.sh, *memory*): the one that started last of
/// those of the lowest weight, and the next one only while it's still short
/// once that one had its turn. Each runs this checkout's guard in a scratch
/// folder, with a ledger and no drive of its own, which reads the free
/// memory the test says ([_free]), each of several guards its own, so the
/// order they see it fall in is the test's.
void main() {
  group(
    'Given two guarded runs going, one started after the other, on a machine that keeps 6144 MB free, '
    'when its free memory falls to 5000 MB for a sample of each, the earlier run\'s guard seeing it first,',
    () {
      late GuardRun earlier;
      late GuardRun later;
      late int earlierExit;
      late int laterExit;

      setUpAll(() async {
        final folder = await scratchFolder('guard');
        earlier = await _going(folder, 'earlier');
        later = await _going(folder, 'later');

        await _free(folder, 'earlier', [5000, 8000]);
        await _seen(earlier, [5000, 8000]);
        await _free(folder, 'later', [5000, 8000]);
        laterExit = await untilDone(later.ended, 'the later run');
        File('$folder/earlier-ends').createSync();
        earlierExit = await untilDone(earlier.ended, 'the earlier run');
      });

      test(
        'then the later run is stopped, its log saying that the memory ran short, and that it started last of the two.',
        () {
          expect(
            [laterExit, _kills(later)],
            [
              isNot(0),
              [
                'GUARD: MemAvailable 5000 MB < 6144 MB, and of the 2 runs going, this one started last at the lowest weight, killing the run',
              ],
            ],
          );
        },
      );

      test('then the earlier run goes on, and ends well.', () {
        expect([_kills(earlier), earlierExit], [isEmpty, 0]);
      });
    },
  );

  group(
    'Given a member\'s guarded run going, and a land\'s step of a higher weight started after it, on a machine that keeps 6144 MB free, '
    'when its free memory falls to 5000 MB for a sample of each, the land\'s guard seeing it first,',
    () {
      late GuardRun members;
      late GuardRun lands;
      late int landsExit;

      setUpAll(() async {
        final folder = await scratchFolder('guard');
        members = await _going(folder, 'members', {'GUARD_CPU_WEIGHT': '20'});
        lands = await _going(folder, 'lands', {'GUARD_CPU_WEIGHT': '100'});

        await _free(folder, 'lands', [5000, 8000]);
        await _seen(lands, [5000, 8000]);
        await _free(folder, 'members', [5000, 8000]);
        await untilDone(members.ended, 'the member\'s run');
        File('$folder/lands-ends').createSync();
        landsExit = await untilDone(lands.ended, 'the land\'s step');
      });

      test(
        'then the member\'s run is stopped, its log saying that it was the last at the lowest weight.',
        () {
          expect(_kills(members), [
            'GUARD: MemAvailable 5000 MB < 6144 MB, and of the 2 runs going, this one started last at the lowest weight, killing the run',
          ]);
        },
      );

      test('then the land\'s step goes on, and ends well.', () {
        expect([_kills(lands), landsExit], [isEmpty, 0]);
      });
    },
  );

  test(
    'Given two guarded runs going, and the later one just stopped as the memory ran short, '
    'when the earlier one\'s guard sees 5000 MB free of the 6144 MB the machine keeps, for the first time and for one sample, '
    'then the earlier run goes on, and ends well, though it\'s the last one left.',
    () async {
      final folder = await scratchFolder('guard');
      // Its three samples are 18 s, for it to see the memory short in once
      // the later run ended.
      final earlier = await _going(folder, 'earlier', {'SAMPLE_SECONDS': '6'});
      final later = await _going(folder, 'later');
      await _free(folder, 'later', [5000]);
      await untilDone(later.ended, 'the later run');

      await _free(folder, 'earlier', [5000, 8000]);
      await _seen(earlier, [5000, 8000]);
      File('$folder/earlier-ends').createSync();
      final exit = await untilDone(earlier.ended, 'the earlier run');

      expect([_kills(earlier), exit], [isEmpty, 0]);
    },
  );

  test(
    'Given another run of its weight going that started an hour before, '
    'when a guarded run sees the memory short in one sample, 5000 MB free of the 6144 MB the machine keeps, '
    'then it stops at that sample, as it started last of the two.',
    () async {
      final folder = await scratchFolder('guard');
      await _otherGoing(
        folder,
        '20:other.log',
        startedAgo: const Duration(hours: 1),
      );

      final run = await _guarded(folder, _tillLastRead, [
        8000,
        5000,
        8000,
      ], weight: 20);

      expect(_kills(run), [
        'GUARD: MemAvailable 5000 MB < 6144 MB, and of the 2 runs going, this one started last at the lowest weight, killing the run',
      ]);
    },
  );

  test(
    'Given another run of its weight going that started after it, which goes on whatever the memory, '
    'when a guarded run sees the memory short and it stays short, at 5000 MB free of the 6144 MB the machine keeps, '
    'then it stops too, saying that the other had its turn before it.',
    () async {
      final folder = await scratchFolder('guard');
      await _otherGoing(
        folder,
        '20:other.log',
        startedAgo: const Duration(hours: -1),
      );

      final run = await _guarded(folder, _tillStopped, [
        8000,
        5000,
      ], weight: 20);

      expect(_kills(run), [
        'GUARD: MemAvailable 5000 MB < 6144 MB still, after the turn of 1 lighter or started later, killing the run',
      ]);
    },
  );

  test(
    'Given another run of its weight going that started after it, '
    'when a guarded run sees the memory short for two samples, back at 8000 MB, and short for two more, '
    'then it goes on, and ends well.',
    () async {
      final folder = await scratchFolder('guard');
      await _otherGoing(
        folder,
        '20:other.log',
        startedAgo: const Duration(hours: -1),
      );

      final run = await _guarded(folder, _tillLastRead, [
        8000,
        5000,
        5000,
        8000,
        5000,
        5000,
        8000,
      ], weight: 20);

      expect(
        [await run.ended, run.summary['lowest_available_mb'], _kills(run)],
        [0, '5000', isEmpty],
      );
    },
  );

  test(
    'Given an older guard\'s run going that started an hour before, whose line in the ledger says no weight, '
    'when a land\'s step of weight 100 sees the memory short in one sample, 5000 MB free of the 6144 MB the machine keeps, '
    'then the land\'s step goes on, and ends well.',
    () async {
      final folder = await scratchFolder('guard');
      await _otherGoing(
        folder,
        'other.log',
        startedAgo: const Duration(hours: 1),
      );

      final run = await _guarded(
        folder,
        _tillLastRead,
        [8000, 5000, 8000],
        weight: 100,
      );

      expect(
        [await run.ended, run.summary['lowest_available_mb'], _kills(run)],
        [0, '5000', isEmpty],
      );
    },
  );

  test(
    'Given an older guard\'s run going that started an hour before, whose line in the ledger says no weight, '
    'when a member\'s run of weight 20 sees the memory short in one sample, 5000 MB free of the 6144 MB the machine keeps, '
    'then the member\'s run goes on, and ends well, as an older guard stops its own run at once.',
    () async {
      final folder = await scratchFolder('guard');
      await _otherGoing(
        folder,
        'other.log',
        startedAgo: const Duration(hours: 1),
      );

      final run = await _guarded(
        folder,
        _tillLastRead,
        [8000, 5000, 8000],
        weight: 20,
      );

      expect(
        [await run.ended, run.summary['lowest_available_mb'], _kills(run)],
        [0, '5000', isEmpty],
      );
    },
  );
}

/// What every run here takes from the machine, unless its scenario says
/// otherwise: one CPU, waited for by none, no floor of disk, a start at
/// once, and a sample each second.
const _settings = {
  'GUARD_PROFILE': 'small',
  'GUARD_CPU_WAIT': '0',
  'GUARD_WAIT': '0',
  'MAX_CPUS': '1',
  'MIN_DISK_MB': '0',
  'MIN_AVAILABLE_MB': '6144',
  'SAMPLE_SECONDS': '1',
};

/// Has the guard of the run [name] in [folder] read [mb] free, one after
/// another, a read each, and the last for every read from then on. They
/// come whole, under a number of their own, and only the guard's `awk`
/// ([_path]) counts those it gave: one asked as they come gives what was
/// there before, or the first of these, and passes none over (L763).
Future<void> _free(String folder, String name, List<int> mb) async {
  final draft = File('$folder/$name.free.new');
  await draft.writeAsString('${_given++} ${mb.join(' ')}\n');
  await draft.rename('$folder/$name.free');
}

/// How many times a test said what a guard reads ([_free]).
var _given = 0;

/// A PATH for the guard of the run [name] in [folder], with an `awk` first
/// that reads the machine's memory as [_free] says it, and makes the file
/// `<name>.last` once the last of it is all it has left to give; and that
/// leaves every other file to this machine's own (mechanics only).
String _path(String folder, String name) {
  final own = '${Process.runSync('sh', ['-c', 'command -v awk']).stdout}'
      .trim();
  final run = '$folder/$name';
  writeExecutable(
    '$folder/$name-tools/awk',
    '#!/bin/bash\n'
        'if [ "\${@: -1}" = /proc/meminfo ]; then\n'
        "  read -r given free < '$run.free'\n"
        '  free=(\$free)\n'
        '  last=\$((\${#free[@]} - 1))\n'
        "  { read -r of gave < '$run.gave'; } 2> /dev/null\n"
        '  [ "\$of" = "\$given" ] || gave=0\n'
        '  mb=\${free[gave]}\n'
        '  if [ "\$gave" -lt "\$last" ]; then gave=\$((gave + 1)); fi\n'
        "  echo \"\$given \$gave\" > '$run.gave'\n"
        "  if [ \"\$gave\" = \"\$last\" ]; then : > '$run.last'; fi\n"
        '  echo "MemAvailable: \$((mb * 1024)) kB" | $own "\${@:1:\$#-1}"\n'
        '  exit\n'
        'fi\n'
        'exec $own "\$@"\n',
  );
  return '$folder/$name-tools:${Platform.environment['PATH']}';
}

/// Starts a run [name] under the guard in [folder] with [settings] over
/// [_settings], with 8000 MB free, once its command runs; it ends well once
/// the file `<name>-ends` is there.
Future<GuardRun> _going(
  String folder,
  String name, [
  Map<String, String> settings = const {},
]) async {
  await _free(folder, name, [8000]);
  final run = await GuardRun.start(
    folder,
    {
      ..._settings,
      ...settings,
    },
    [
      'sh',
      '-c',
      'touch $name; until [ -e $name-ends ]; do sleep 0.1; done',
    ],
    path: _path(folder, name),
  );
  await until(
    () => File('$folder/$name').existsSync(),
    what: 'the $name run going',
  );
  return run;
}

/// Waits till [run]'s guard read [mb] free, one sample after another, or
/// stopped its run.
Future<void> _seen(GuardRun run, List<int> mb) => until(
  () =>
      _kills(run).isNotEmpty ||
      ' ${_samples(run).join(' ')} '.contains(' ${mb.join(' ')} '),
  what: 'the guard reading $mb MB free',
);

/// Runs [command] under the guard in [folder] to its end, at [weight]; the
/// guard reads [free] as [_free] says, once as it starts and once a sample.
Future<GuardRun> _guarded(
  String folder,
  List<String> command,
  List<int> free, {
  required int weight,
}) async {
  await _free(folder, 'run', free);
  final run = await GuardRun.start(
    folder,
    {..._settings, 'GUARD_CPU_WEIGHT': '$weight'},
    command,
    path: _path(folder, 'run'),
  );
  await untilDone(run.ended, 'the guarded run');
  return run;
}

/// A command that goes on till its guard stops it.
const _tillStopped = ['tail', '-f', '/dev/null'];

/// A command that ends well two seconds after its guard is down to the last
/// of what [_free] has it read, unless it's stopped.
const _tillLastRead = [
  'sh',
  '-c',
  'until [ -e run.last ]; do sleep 0.1; done; sleep 2',
];

/// Puts another run in the ledger of the guards in [folder], going for the
/// next hour, that started [startedAgo], under the [label] its guard writes:
/// its weight and its log's name, or the name alone from an older guard.
Future<void> _otherGoing(
  String folder,
  String label, {
  required Duration startedAgo,
}) async {
  final now = DateTime.now();
  final ledger = File('$folder/state/ledger');
  await ledger.parent.create(recursive: true);
  await ledger.writeAsString(
    'other.1 512 ${_seconds(now.add(const Duration(hours: 1)))} 1 0 $label '
    '${_seconds(now.subtract(startedAgo))}\n',
  );
}

int _seconds(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;

/// The free memory that [run]'s guard read at each sample so far, in MB.
List<int> _samples(GuardRun run) {
  final measures = File(run.log.replaceFirst('.log', '.mem.tsv'));
  if (!measures.existsSync()) return const [];
  return [
    for (final line in measures.readAsLinesSync().skip(1))
      if (line.split('\t') case [_, final mb, _, ...]) int.parse(mb),
  ];
}

/// The lines of [run]'s log that say its guard stopped it.
List<String> _kills(GuardRun run) => [
  for (final line in run.logLines)
    if (line.endsWith(', killing the run')) line,
];
