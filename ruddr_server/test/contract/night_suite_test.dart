@Tags(['hc', 'suite'])
@Timeout(Duration(hours: 1))
library;

import 'dart:io';

import 'package:test/test.dart';

import '../../tool/live/night.dart';
import 'support/live_runs.dart';

/// The night's live run (S849; tool/live/night.dart) to its end, with the suite
/// it runs, about 5 minutes: the nightly runs it by itself, as
/// live_suite_test.dart.
void main() {
  group(
    "Given a claude that says it's 2.1.999, newer than its kit's, signed in with room on its limits, whose live run records what its kit holds,",
    () {
      late Directory kits;
      late NightRuns nights;

      setUpAll(() async {
        kits = await kitsWith(version: '2.1.999');
        await accountOf(kits, login: 'logged_in', usage: 'logged_in');
        final run = await runOf(kits, line: (line) => line);
        nights = NightRuns(
          folder: Directory('${kits.parent.path}/kept'),
          kits: kits.path,
          arguments: ['--recorded', run.path],
          environment: {
            ...Platform.environment,
            'PATH': '${kits.parent.path}/bin:${Platform.environment['PATH']}',
          },
          now: () => DateTime(2026, 12, 28, 2, 30),
        );
      });

      test(
        'when the night meets it, and the next night again, '
        'then the first runs it, and the second finds nothing new.',
        () async {
          final first = await nights.meet('claude');
          final second = await nights.meet('claude');

          expect(
            [
              (first as Met).version,
              (second as NothingNew).why,
            ],
            [
              '2.1.999',
              '2.1.999 is no newer than the last a night met, 2.1.999',
            ],
          );
        },
      );
    },
  );
}
