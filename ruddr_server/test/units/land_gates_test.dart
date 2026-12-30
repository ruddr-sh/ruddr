import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../machine/support/proc_listing.dart';
import '../projects/support/folders.dart';
import 'support/land_gates.dart';

/// The land gates' clean-up (S251): a process that ends while `/proc` is
/// listed has gone, never an error, so the land the test started is still
/// found and killed. The kernel's race can't be timed, so `/proc`'s
/// listing is the one it gives then: the error of the entry that went,
/// before those that run.
void main() {
  group(
    'Given a land runner running in a process group of its own, its command naming a land, the group noted in check.pgid, and /proc\'s listing failing on process 2147483647, which ended as it was listed, before it lists the runner,',
    () {
      late Process runner;
      late String noted;
      late Directory proc;

      setUp(() async {
        runner = await Process.start('setsid', [
          'bash',
          '-c',
          r'printf "%s\n" "$$"; read -r line',
          'land',
        ]);
        addTearDown(() async {
          runner.kill(ProcessSignal.sigkill);
          await runner.exitCode;
        });
        final group = await untilDone(
          runner.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .first,
          'the runner\'s group',
        );
        noted = '${await scratchFolder('land')}/check.pgid';
        await File(noted).writeAsString('$group\n');
        proc = ListingAfterOneWent(
          '/proc',
          went: PathNotFoundException(
            '/proc/2147483647',
            const OSError('No such file or directory', 2),
            'Directory listing failed',
          ),
          after: [Directory('/proc/${runner.pid}')],
        );
      });

      test(
        'when the land gates kill the group check.pgid notes if a land still runs in it, '
        'then the runner was killed.',
        () async {
          final outside = Zone.current;
          await IOOverrides.runZoned(
            () => killGroupIfRunning(noted),
            createDirectory: (path) =>
                path == '/proc' ? proc : outside.run(() => Directory(path)),
          );
          final exit = await untilDone(runner.exitCode, 'the runner\'s end');

          expect(exit, -ProcessSignal.sigkill.signalNumber);
        },
      );
    },
  );
}
