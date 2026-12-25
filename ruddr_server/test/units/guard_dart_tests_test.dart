import 'package:test/test.dart';

import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/guard_runs.dart';

/// The guard starts Dart's tests as tool/ci's scripts start theirs (S754):
/// tool/ci/server.sh says what of Dart's the switch is for.
void main() {
  test(
    'Given a dart that prints the words it\'s given, '
    'when the guard runs `dart test test/a_test.dart`, '
    'then dart is told to compare a value with one class at most, and to test that file.',
    () async {
      final folder = await scratchFolder('guard');
      writeExecutable('$folder/bin/dart', '#!/bin/sh\necho "dart \$*"\n');

      final run = await GuardRun.start(
        folder,
        {
          'GUARD_PROFILE': 'small',
          'MIN_DISK_MB': '0',
          'MIN_AVAILABLE_MB': '0',
          'PATH': '$folder/bin:/usr/local/bin:/usr/bin:/bin',
        },
        ['dart', 'test', 'test/a_test.dart'],
      );
      final exit = await run.ended;

      expect(
        (
          exit,
          [
            for (final line in run.logLines)
              if (line.startsWith('dart ')) line,
          ].join('\n'),
        ),
        (0, 'dart --max-polymorphic-checks=1 test test/a_test.dart'),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
