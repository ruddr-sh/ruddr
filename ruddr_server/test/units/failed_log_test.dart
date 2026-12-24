import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import 'support/setup_logs.dart';
import 'support/stand_in_gh.dart';

/// What a red run's findings carry (S431; [Landing.failedLog]): each job
/// that failed, by its name, with its failed tests' blocks whole and its
/// error lines, or the last lines of the step that failed when it has no
/// such block, or how it ended when it left no log; never the lines of the checks job, which
/// fails whenever another does; all within the findings' cap, each job
/// keeping its first failure.
void main() {
  late StandInGh gh;
  late Landing landing;
  late String repository;

  setUp(() async {
    gh = await StandInGh.make();
    landing = Landing(gh: gh.gh);
    repository = await StandInGh.repository();
  });

  group(
    'Given run 41, whose jobs app 7 of 8 and app 4 of 8 each failed one test among passing ones, and checks failed after them,',
    () {
      setUp(() async {
        await gh.jobsOf('41', {
          'project': 'pass',
          'app 7 of 8': 'fail',
          'app 1 of 8': 'pass',
          'app 4 of 8': 'fail',
          'checks': 'fail',
        });
        await gh.failedLogOf(
          '41',
          [
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              '##[group]Run tool/ci/app.sh 7 8',
              first: true,
            ),
            StandInGh.logLine('app 7 of 8', 'Its tests', '##[endgroup]'),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              'app.sh: job 7 of 8, 113 files',
            ),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              '✅ test/shell/keys_test.dart: Given focus, when you press Down, '
                  'then nothing goes to the agent.',
            ),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              '##[group]❌ test/shell/width_test.dart: Given the app\'s code, '
                  'when its fields are read, then each paints its selection '
                  'to its own width. (failed)',
            ),
            StandInGh.logLine('app 7 of 8', 'Its tests', 'Expected: empty'),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              '  Actual: [\'lib/src/shell/page.dart\']',
            ),
            StandInGh.logLine('app 7 of 8', 'Its tests', ''),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              'test/shell/width_test.dart 166:7  main.<fn>',
            ),
            StandInGh.logLine('app 7 of 8', 'Its tests', '##[endgroup]'),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              '✅ test/widgets/touch_test.dart: Given Send, when you click it, '
                  'then it is pressed.',
            ),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              '##[error]1333 tests passed, 1 failed.',
            ),
            StandInGh.logLine(
              'app 7 of 8',
              'Its tests',
              '##[error]Process completed with exit code 1.',
            ),
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '##[group]Run tool/ci/app.sh 4 8',
              first: true,
            ),
            StandInGh.logLine('app 4 of 8', 'Its tests', '##[endgroup]'),
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '##[group]❌ test/theme/corners_test.dart: Given the app\'s '
                  'code, when the guard reads it, then no corner is a number '
                  'outside the theme. (failed)',
            ),
            StandInGh.logLine('app 4 of 8', 'Its tests', 'Expected: empty'),
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '  Actual: [\'lib/src/shell/card.dart:12\']',
            ),
            StandInGh.logLine('app 4 of 8', 'Its tests', '##[endgroup]'),
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '✅ test/theme/colours_test.dart: Given the theme, when it is '
                  'read, then each colour is named.',
            ),
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '##[error]1620 tests passed, 1 failed.',
            ),
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '##[error]Process completed with exit code 1.',
            ),
            StandInGh.logLine(
              'checks',
              'Every job that ran passed',
              '##[group]Run if [ "\$FAILED" = true ]; then',
              first: true,
            ),
            StandInGh.logLine(
              'checks',
              'Every job that ran passed',
              '##[endgroup]',
            ),
            StandInGh.logLine(
              'checks',
              'Every job that ran passed',
              'A job failed or was cancelled.',
            ),
            StandInGh.logLine(
              'checks',
              'Every job that ran passed',
              '##[error]Process completed with exit code 1.',
            ),
          ].join('\n'),
        );
      });

      test(
        'when its failed log is read, '
        'then it gives each app job\'s name, its failed test\'s block whole and its error lines, in the run\'s order, and none of the checks job\'s lines.',
        () async {
          final log = await landing.failedLog(repository, '41');

          expect(
            log,
            [
              'app 7 of 8',
              '##[group]❌ test/shell/width_test.dart: Given the app\'s code, '
                  'when its fields are read, then each paints its selection '
                  'to its own width. (failed)',
              'Expected: empty',
              '  Actual: [\'lib/src/shell/page.dart\']',
              '',
              'test/shell/width_test.dart 166:7  main.<fn>',
              '##[endgroup]',
              '##[error]1333 tests passed, 1 failed.',
              '##[error]Process completed with exit code 1.',
              '',
              'app 4 of 8',
              '##[group]❌ test/theme/corners_test.dart: Given the app\'s '
                  'code, when the guard reads it, then no corner is a number '
                  'outside the theme. (failed)',
              'Expected: empty',
              '  Actual: [\'lib/src/shell/card.dart:12\']',
              '##[endgroup]',
              '##[error]1620 tests passed, 1 failed.',
              '##[error]Process completed with exit code 1.',
            ].join('\n'),
          );
        },
      );
    },
  );

  group(
    'Given run 42, whose job analysis failed with 70 lines of its own and no failed test\'s block, and checks failed after it,',
    () {
      setUp(() async {
        await gh.jobsOf('42', {'analysis': 'fail', 'checks': 'fail'});
        await gh.failedLogOf(
          '42',
          [
            for (var line = 1; line <= 70; line++)
              StandInGh.logLine(
                'analysis',
                'The app\'s',
                'info - lib/src/a.dart:$line:1 - Unused import.',
                first: line == 1,
              ),
            StandInGh.logLine(
              'checks',
              'Every job that ran passed',
              'A job failed or was cancelled.',
              first: true,
            ),
          ].join('\n'),
        );
      });

      test(
        'when its failed log is read, '
        'then it gives the analysis job\'s name and its last 60 lines.',
        () async {
          final log = await landing.failedLog(repository, '42');

          expect(
            log,
            [
              'analysis',
              for (var line = 11; line <= 70; line++)
                'info - lib/src/a.dart:$line:1 - Unused import.',
            ].join('\n'),
          );
        },
      );
    },
  );

  group(
    'Given run 43, whose job app 7 of 8 was cancelled, leaving no log, and checks alone failed after it,',
    () {
      setUp(() async {
        await gh.jobsOf('43', {
          'app 6 of 8': 'pass',
          'app 7 of 8': 'cancel',
          'checks': 'fail',
        });
        await gh.failedLogOf(
          '43',
          [
            StandInGh.logLine(
              'checks',
              'Every job that ran passed',
              'A job failed or was cancelled.',
              first: true,
            ),
            StandInGh.logLine(
              'checks',
              'Every job that ran passed',
              '##[error]Process completed with exit code 1.',
            ),
          ].join('\n'),
        );
      });

      test(
        'when its failed log is read, '
        'then it gives the cancelled job\'s name, and that it was cancelled.',
        () async {
          final log = await landing.failedLog(repository, '43');

          expect(log, 'app 7 of 8 · cancelled');
        },
      );
    },
  );

  group(
    'Given run 44, whose jobs server 1 of 4 to server 4 of 4 each failed three tests of 30 lines each, more than the findings\' cap,',
    () {
      setUp(() async {
        await gh.jobsOf('44', {
          'server 1 of 4': 'fail',
          'server 2 of 4': 'fail',
          'server 3 of 4': 'fail',
          'server 4 of 4': 'fail',
        });
        await gh.failedLogOf(
          '44',
          [
            for (final job in [
              'server 1 of 4',
              'server 2 of 4',
              'server 3 of 4',
              'server 4 of 4',
            ]) ...[
              for (final name in ['first', 'second', 'third']) ...[
                StandInGh.logLine(
                  job,
                  'Its tests',
                  '##[group]❌ $job, its $name test (failed)',
                ),
                for (var frame = 1; frame <= 28; frame++)
                  StandInGh.logLine(job, 'Its tests', '  at frame $frame'),
                StandInGh.logLine(job, 'Its tests', '##[endgroup]'),
              ],
              StandInGh.logLine(
                job,
                'Its tests',
                '##[error]Process completed with exit code 1.',
              ),
            ],
          ].join('\n'),
        );
      });

      test(
        'when its failed log is read, '
        'then it keeps within the cap, each job\'s first failed test, and the second of the first jobs as room allows.',
        () async {
          final lines = (await landing.failedLog(repository, '44')).split(
            '\n',
          );

          expect(lines.length, lessThanOrEqualTo(Landing.runLogLines));
          expect(
            [
              for (final line in lines)
                if (line.startsWith('##[group]❌')) line,
            ],
            [
              '##[group]❌ server 1 of 4, its first test (failed)',
              '##[group]❌ server 1 of 4, its second test (failed)',
              '##[group]❌ server 2 of 4, its first test (failed)',
              '##[group]❌ server 2 of 4, its second test (failed)',
              '##[group]❌ server 3 of 4, its first test (failed)',
              '##[group]❌ server 4 of 4, its first test (failed)',
            ],
          );
        },
      );
    },
  );

  group(
    'Given run 45, whose jobs units 1 of 2, units 2 of 2 and server 1 of 4 each failed one test of 100 lines, more than the findings\' cap together,',
    () {
      setUp(() async {
        await gh.jobsOf('45', {
          'units 1 of 2': 'fail',
          'units 2 of 2': 'fail',
          'server 1 of 4': 'fail',
        });
        await gh.failedLogOf(
          '45',
          [
            for (final job in [
              'units 1 of 2',
              'units 2 of 2',
              'server 1 of 4',
            ]) ...[
              StandInGh.logLine(
                job,
                'Its tests',
                '##[group]❌ $job, its test (failed)',
              ),
              for (var frame = 1; frame <= 98; frame++)
                StandInGh.logLine(job, 'Its tests', '  at frame $frame'),
              StandInGh.logLine(job, 'Its tests', '##[endgroup]'),
              StandInGh.logLine(
                job,
                'Its tests',
                '##[error]Process completed with exit code 1.',
              ),
            ],
          ].join('\n'),
        );
      });

      test(
        'when its failed log is read, '
        'then it keeps within the cap, each job\'s name, its test\'s first lines and its error line.',
        () async {
          final lines = (await landing.failedLog(repository, '45')).split(
            '\n',
          );

          expect(lines.length, lessThanOrEqualTo(Landing.runLogLines));
          expect(
            [
              for (final line in lines)
                if (line.startsWith('units ') ||
                    line.startsWith('server ') ||
                    line.startsWith('##[group]❌') ||
                    line.startsWith('##[error]') ||
                    line == '  at frame 1')
                  line,
            ],
            [
              'units 1 of 2',
              '##[group]❌ units 1 of 2, its test (failed)',
              '  at frame 1',
              '##[error]Process completed with exit code 1.',
              'units 2 of 2',
              '##[group]❌ units 2 of 2, its test (failed)',
              '  at frame 1',
              '##[error]Process completed with exit code 1.',
              'server 1 of 4',
              '##[group]❌ server 1 of 4, its test (failed)',
              '  at frame 1',
              '##[error]Process completed with exit code 1.',
            ],
          );
        },
      );
    },
  );

  group(
    'Given run 46, whose jobs app 4 of 8 and app 7 of 8 each failed one test of 98 lines and gave two error lines, their tests\' blocks fitting the findings\' cap whole with their names but not with their error lines too,',
    () {
      setUp(() async {
        await gh.jobsOf('46', {'app 4 of 8': 'fail', 'app 7 of 8': 'fail'});
        await gh.failedLogOf(
          '46',
          [
            for (final job in ['app 4 of 8', 'app 7 of 8']) ...[
              StandInGh.logLine(
                job,
                'Its tests',
                '##[group]❌ $job, its test (failed)',
                first: true,
              ),
              for (var frame = 1; frame <= 94; frame++)
                StandInGh.logLine(job, 'Its tests', '  at frame $frame'),
              StandInGh.logLine(job, 'Its tests', 'Expected: empty'),
              StandInGh.logLine(job, 'Its tests', '  Actual: from $job'),
              StandInGh.logLine(job, 'Its tests', '##[endgroup]'),
              StandInGh.logLine(
                job,
                'Its tests',
                '##[error]1333 tests passed, 1 failed.',
              ),
              StandInGh.logLine(
                job,
                'Its tests',
                '##[error]Process completed with exit code 1.',
              ),
            ],
          ].join('\n'),
        );
      });

      test(
        'when its failed log is read, '
        'then it keeps within the cap each job\'s name and its test\'s block whole, to its actual value and its end, leaving out the error lines that don\'t fit.',
        () async {
          final lines = (await landing.failedLog(repository, '46')).split(
            '\n',
          );

          expect(lines.length, lessThanOrEqualTo(Landing.runLogLines));
          expect(
            [
              for (final line in lines)
                if (line.startsWith('app ') ||
                    line.startsWith('##[group]❌') ||
                    line.startsWith('  Actual:') ||
                    line.startsWith('##[endgroup]') ||
                    line.startsWith('##[error]'))
                  line,
            ],
            [
              'app 4 of 8',
              '##[group]❌ app 4 of 8, its test (failed)',
              '  Actual: from app 4 of 8',
              '##[endgroup]',
              'app 7 of 8',
              '##[group]❌ app 7 of 8, its test (failed)',
              '  Actual: from app 7 of 8',
              '##[endgroup]',
            ],
          );
        },
      );
    },
  );

  group(
    'Given run 47, whose job app 4 of 8 failed a test whose actual value starts with a byte-order mark,',
    () {
      setUp(() async {
        await gh.jobsOf('47', {'app 4 of 8': 'fail'});
        await gh.failedLogOf(
          '47',
          [
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '##[group]❌ app 4 of 8, its test (failed)',
              first: true,
            ),
            StandInGh.logLine('app 4 of 8', 'Its tests', 'Expected: "file"'),
            StandInGh.logLine(
              'app 4 of 8',
              'Its tests',
              '  Actual: "﻿file"',
            ),
            StandInGh.logLine('app 4 of 8', 'Its tests', '##[endgroup]'),
          ].join('\n'),
        );
      });

      test(
        'when its failed log is read, '
        'then the actual value keeps its byte-order mark.',
        () async {
          final log = await landing.failedLog(repository, '47');

          expect(
            log,
            [
              'app 4 of 8',
              '##[group]❌ app 4 of 8, its test (failed)',
              'Expected: "file"',
              '  Actual: "﻿file"',
              '##[endgroup]',
            ].join('\n'),
          );
        },
      );
    },
  );

  group(
    'Given run 48, whose job app 3 of 19 failed in its setup, as Flutter\'s download did twice, and was cleaned up after,',
    () {
      setUp(() async {
        await gh.jobsOf(
          '48',
          {'app 3 of 19': 'fail', 'checks': 'fail'},
          failedSteps: {'app 3 of 19': 'Run ./.github/actions/setup'},
        );
        await gh.failedLogOf('48', setupFailedLog('app 3 of 19'));
      });

      test(
        'when its failed log is read, '
        'then it gives the job\'s name, the step of its setup that failed and that step\'s lines alone (S721).',
        () async {
          final log = await landing.failedLog(repository, '48');

          expect(
            log,
            [
              'app 3 of 19: its setup failed at Flutter fetched once more · '
                  'Set action inputs',
              'curl: (7) Failed to connect the second time',
              'Process completed with exit code 7.',
            ].join('\n'),
          );
        },
      );
    },
  );

  group(
    'Given run 49, whose job analysis passed its setup, failed in its step "The app\'s" with 70 lines of its own and no failed test\'s block, and was cleaned up after,',
    () {
      setUp(() async {
        await gh.jobsOf(
          '49',
          {'analysis': 'fail', 'checks': 'fail'},
          failedSteps: {'analysis': 'The app\'s'},
        );
        await gh.failedLogOf(
          '49',
          unknownStepLog('analysis', [
            '##[group]Run ./.github/actions/setup',
            '##[endgroup]',
            'The packages are fetched.',
            '##[group]Run tool/ci/analysis.sh app',
            '##[endgroup]',
            for (var line = 1; line <= 70; line++)
              'info - lib/src/a.dart:$line:1 - Unused import.',
            '##[error]Process completed with exit code 1.',
            ...cleanUp,
          ]),
        );
      });

      test(
        'when its failed log is read, '
        'then it gives the analysis job\'s name and the last 60 lines of that step, none of the clean-up\'s (S721).',
        () async {
          final log = await landing.failedLog(repository, '49');

          expect(
            log,
            [
              'analysis',
              for (var line = 12; line <= 70; line++)
                'info - lib/src/a.dart:$line:1 - Unused import.',
              'Process completed with exit code 1.',
            ].join('\n'),
          );
        },
      );
    },
  );
}
