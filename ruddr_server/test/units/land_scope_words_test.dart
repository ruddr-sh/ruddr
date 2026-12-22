import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import 'support/systemd_runs.dart';

/// A land's command runs in its scope as written (S583): from 258 on,
/// systemd expands `$` in a scope's words unless told not to, and a land's
/// script is one of them; one before 254 refuses the switch that says so,
/// and a land's commands still run in a scope there, weighing 20 (S155).
void main() {
  group(
    'Given a systemd-run that expands `\$` in a scope\'s words unless told not to, as systemd 258 does, '
    'and a land whose commands run under what this machine was found to take with it,',
    () {
      late String folder;
      late Landing landing;

      setUp(() async {
        folder = (await scratchFolder()).path;
        final path = {'PATH': expandingSystemdRunPath('$folder/bin')};
        landing = Landing(
          lowered: await Landing.lowFound(environment: path),
          environment: path,
        );
      });

      test(
        r'when it runs `i=7; [ "$$" = "$BASHPID" ] && pid=own; echo "${i} $(echo sub) ${pid}"` and a print of the CPU weight of its cgroup, '
        'then the command prints "7 sub own", as bash reads it, and 20: it ran as written, in a scope weighing 20.',
        () async {
          final ran = await landing.run(
            folder,
            r'i=7; [ "$$" = "$BASHPID" ] && pid=own; echo "${i} $(echo sub) ${pid}"; '
            r'cat "/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)/cpu.weight"',
            [],
          );

          expect((ran.exit, ran.tail), (0, '7 sub own\n20'));
        },
      );
    },
  );

  group(
    'Given a systemd-run that refuses `--expand-environment=`, as systemd before 254 does, '
    'and a land whose commands run under what this machine was found to take with it,',
    () {
      late String folder;
      late Landing landing;

      setUp(() async {
        folder = (await scratchFolder()).path;
        final path = {'PATH': systemdRunBefore254Path('$folder/bin')};
        landing = Landing(
          lowered: await Landing.lowFound(environment: path),
          environment: path,
        );
      });

      test(
        'when it runs a command that prints the CPU weight of its cgroup, '
        'then the command prints 20: it runs in a scope weighing 20.',
        () async {
          final ran = await landing.run(
            folder,
            r'cat "/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)/cpu.weight"',
            [],
          );

          expect((ran.exit, ran.tail), (0, '20'));
        },
      );
    },
  );
}
