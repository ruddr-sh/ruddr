import 'dart:io';

import 'package:test/test.dart';

import '../projects/support/folders.dart';

/// The guard's word on a run it stops itself (S438; guarded-test.sh,
/// `GUARD_STOPPED`): one line, why it stopped it, in the file that names,
/// which a land's check on another machine reads to check again here.
void main() {
  group(
    'Given the guard, the free memory it keeps above all this machine has, and GUARD_STOPPED naming a file, '
    'when a run of sleep 60 starts under it at once,',
    () {
      late String stopped;
      late ProcessResult ran;

      setUpAll(() async {
        final folder = await scratchFolder('guard');
        stopped = '$folder/stopped';
        ran = await Process.run(
          File(
            '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
          ).absolute.path,
          ['$folder/run.log', 'sleep', '60'],
          environment: {
            'GUARD_STATE': '$folder/state',
            'GUARD_TMP_ROOT': folder,
            'GUARD_PROFILE': 'small',
            'MAX_MEMORY': '256M',
            'MAX_CPUS': '1',
            'GUARD_WAIT': '0',
            'MIN_DISK_MB': '0',
            'MIN_AVAILABLE_MB': '99999999',
            'GUARD_STOPPED': stopped,
          },
        );
      });

      test('then the guard stops it: the run fails.', () {
        expect(ran.exitCode, isNot(0));
      });

      test(
        'then its GUARD_STOPPED file says why, on one line: the free memory under the 99999999 MB it keeps.',
        () {
          expect(
            File(stopped).readAsStringSync(),
            matches(RegExp(r'^MemAvailable \d+ MB < 99999999 MB\n$')),
          );
        },
      );
    },
  );
}
