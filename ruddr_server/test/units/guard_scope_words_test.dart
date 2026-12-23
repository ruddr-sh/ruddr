import 'dart:io';

import 'package:test/test.dart';

import '../projects/support/folders.dart';
import 'support/systemd_runs.dart';

/// The guard's run goes in its scope as written (S583; guarded-test.sh,
/// `contain`): from 258 on, systemd expands `$` in a scope's words unless
/// told not to; one before 254 refuses the switch that says so, and the
/// guard's run still goes in a scope of its own there.
void main() {
  group(
    'Given a systemd-run that expands `\$` in a scope\'s words unless told not to, as systemd 258 does,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = await scratchFolder('guard');
        path = expandingSystemdRunPath('$folder/bin');
      });

      test(
        r'when the guard runs bash on `i=7; [ "$$" = "$BASHPID" ] && pid=own; echo "${i} $(echo sub) ${pid}"`, '
        'then its run prints "7 sub own", as bash reads it.',
        () async {
          final ran = await _guarded(folder, path, [
            '/bin/bash',
            '-c',
            r'i=7; [ "$$" = "$BASHPID" ] && pid=own; echo "${i} $(echo sub) ${pid}"',
          ]);

          expect(ran.exitCode, 0);
          expect(_runLines(folder), ['7 sub own']);
        },
      );
    },
  );

  group(
    'Given a systemd-run that refuses `--expand-environment=`, as systemd before 254 does,',
    () {
      late String folder;
      late String path;

      setUp(() async {
        folder = await scratchFolder('guard');
        path = systemdRunBefore254Path('$folder/bin');
      });

      test(
        'when the guard runs a command that prints its cgroup, '
        'then its run is in a scope of its own, the guard\'s.',
        () async {
          final ran = await _guarded(folder, path, [
            'cut',
            '-d:',
            '-f3',
            '/proc/self/cgroup',
          ]);

          expect(ran.exitCode, 0);
          expect(_runLines(folder), [
            matches(RegExp(r'/guarded-test-[^/]+\.scope$')),
          ]);
        },
      );
    },
  );
}

/// Runs [command] under the guard at once, in [folder], its state and
/// TMPDIR there, its log `run.log`, over its small profile and one CPU, with
/// [path] as its PATH; returns once the guard ended (mechanics only).
Future<ProcessResult> _guarded(
  String folder,
  String path,
  List<String> command,
) => Process.run(
  File(
    '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
  ).absolute.path,
  ['$folder/run.log', ...command],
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
    'PATH': path,
  },
).timeout(const Duration(minutes: 2));

/// What the run [_guarded] started in [folder] wrote to its log, the
/// guard's own lines left out.
List<String> _runLines(String folder) => [
  for (final line in File('$folder/run.log').readAsLinesSync())
    if (!line.startsWith('GUARD')) line,
];
