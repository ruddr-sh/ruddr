import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/land_gates.dart';

/// A test file whose land's check still runs as its tests end (L472): its
/// world ends that check once its services closed, so the file ends, as
/// the units part's job does once its last file has run (tool/ci/units.sh),
/// where the wait for that check's lock held the file's dart test, which
/// never ended.
void main() {
  test(
    'Given a test file whose world lands S80 with a check that waits at a gate the file never opens, and whose one test passes once that check waits, '
    'when dart test runs that file, '
    'then it ends, passing (L472).',
    () async {
      final gate = await gatedFolder();
      // A check the world left would wait on: its gate opened, as no
      // reader of it waits for this write.
      addTearDown(
        () => Process.run('sh', [
          '-c',
          r'printf "go\n" 1<> "$1"',
          'sh',
          '$gate/gate',
        ]),
      );
      final run = await Process.start(
        Platform.resolvedExecutable,
        [
          'test',
          'test/units/support/gate_left_shut.dart',
        ],
        // Its own report, as here, never GitHub's when this file runs there
        // (L508).
        environment: {'GATE': gate, 'GITHUB_ACTIONS': 'false'},
      );
      addTearDown(() => run.kill(ProcessSignal.sigkill));
      final output = StringBuffer();
      final said = run.stdout
          .transform(const Utf8Decoder(allowMalformed: true))
          .forEach(output.write);
      final errors = run.stderr.drain<void>();
      // Past its limit, its run is ended, as the units part's guard ends a
      // job whose log gets nothing: a file that never ends.
      final exit = await run.exitCode.timeout(
        hangAfter * 2,
        onTimeout: () {
          run.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
      await Future.wait([said, errors]);

      expect(exit, 0, reason: '$output');
      expect('$output', contains('+1: All tests passed!'));
    },
  );
}
