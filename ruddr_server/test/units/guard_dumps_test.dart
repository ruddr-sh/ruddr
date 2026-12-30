import 'package:test/test.dart';

import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// What a crash under the guard writes (L749). Linux dumps the kinds of
/// memory a program's `coredump_filter` names, and each program it starts
/// carries the same one (core(5)). The guard empties its run's, so nothing
/// here crashes: each test reads what the run's programs carry.
void main() {
  group(
    'Given a guard started where a crash dumps a program\'s memory, by a coredump_filter of 00000033,',
    () {
      late String folder;
      late String guard;

      setUp(() async {
        folder = await newScratch('guard-dumps');
        guard = _guardWithFilter(folder, '0x33');
      });

      test(
        'when it runs a program that starts another, '
        'then both carry 00000000, so a crash of either dumps none.',
        () async {
          final run = await GuardRun.start(
            folder,
            _atOnce,
            _readsItsOwnThenAnothers,
            guard: guard,
          );
          final exit = await run.ended;

          expect(exit, 0);
          expect(_runLines(run), ['00000000', '00000000']);
        },
      );

      test(
        'when it runs a program that starts another with GUARD_DUMPS=1, '
        'then both carry 00000033 still.',
        () async {
          final run = await GuardRun.start(
            folder,
            {..._atOnce, 'GUARD_DUMPS': '1'},
            _readsItsOwnThenAnothers,
            guard: guard,
          );
          final exit = await run.ended;

          expect(exit, 0);
          expect(_runLines(run), ['00000033', '00000033']);
        },
      );
    },
  );
}

/// A shell that prints its own coredump_filter, then starts another that
/// prints its own.
const _readsItsOwnThenAnothers = [
  'sh',
  '-c',
  r'''cat /proc/$$/coredump_filter; sh -c 'cat /proc/$$/coredump_filter; :' ''',
];

/// The settings of a small run that starts at once.
const _atOnce = {
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '256M',
  'MAX_CPUS': '1',
  'GUARD_WAIT': '0',
  'GUARD_CPU_WAIT': '0',
  'SAMPLE_SECONDS': '1',
  'MIN_AVAILABLE_MB': '0',
  'MIN_DISK_MB': '0',
};

/// This checkout's guard, started by a program in [folder] whose
/// coredump_filter is [filter], whatever this test's own is: under a guard,
/// it is empty (mechanics only).
String _guardWithFilter(String folder, String filter) {
  final path = '$folder/guard';
  writeExecutable(
    path,
    '#!/bin/sh\n'
    'echo $filter > /proc/self/coredump_filter\n'
    'exec \'$guardScript\' "\$@"\n',
  );
  return path;
}

/// What [run] wrote to its log, the guard's own lines left out.
List<String> _runLines(GuardRun run) => [
  for (final line in run.logLines)
    if (!line.startsWith('GUARD')) line,
];
