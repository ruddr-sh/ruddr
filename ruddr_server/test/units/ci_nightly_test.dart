import 'dart:io';

import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../contract/support/failing_line.dart';
import '../projects/support/folders.dart';
import 'support/night_checkout.dart';

/// tool/ci/nightly.sh, the nightly's tests (S473; lands-speed/p5 C), as a
/// nightly's check runs them, each failing file again by itself: its files
/// line lists every test file of ruddr_server/test before they start, and
/// the night passes only when each of them passed whole in a json report
/// of the server's dart test or of units.sh, never by an exit (the ruling
/// on S473's round 3). A units runner that stops before its tests, however
/// it stops, leaves its files unrun, and the night fails though a server
/// file that flaked passes alone: server-reviewer's three repros.
void main() {
  setUpAll(compileNightTools);

  test(
    'Given a checkout whose ruddr_server holds test/notes/a_test.dart, test/b_test.dart at the top and test/units/c_test.dart, '
    'when nightly.sh lists its files, '
    'then it prints each of the three from ruddr_server, sorted (S473).',
    () async {
      final checkout = await nightCheckout(
        files: [
          'test/notes/a_test.dart',
          'test/b_test.dart',
          'test/units/c_test.dart',
        ],
        dart: standInDart(''),
      );

      final listed = await filesListed(checkout, 'tool/ci/nightly.sh');

      expect(listed.stdout, '''
test/b_test.dart
test/notes/a_test.dart
test/units/c_test.dart
''');
    },
  );

  test(
    "Given a checkout whose ruddr_server holds test/notes/a_test.dart, test/units/c_test.dart and test/machine/mac_test.dart, which has the library annotation @TestOn('mac-os'), "
    'when nightly.sh lists its files on Linux, '
    'then it prints test/notes/a_test.dart and test/units/c_test.dart alone, as test/machine/mac_test.dart runs no test here (L449).',
    () async {
      final checkout = await nightCheckout(
        files: ['test/notes/a_test.dart', 'test/units/c_test.dart'],
        texts: {
          'test/machine/mac_test.dart': """
@TestOn('mac-os')
library;

import 'package:test/test.dart';

void main() {
  test('a Mac', () {});
}
""",
        },
        dart: standInDart(''),
      );

      final listed = await filesListed(checkout, 'tool/ci/nightly.sh');

      expect(listed.stdout, '''
test/notes/a_test.dart
test/units/c_test.dart
''');
    },
    testOn: 'linux',
  );

  group(
    'Given a checkout whose server tests are test/notes/a_test.dart and test/b_test.dart, at the top, and whose units test is test/units/c_test.dart,',
    () {
      late NightCheckout checkout;
      late String ran;

      setUp(() async {
        ran = '${await scratchFolder('ran')}/words';
        checkout = await nightCheckout(
          files: [
            'test/notes/a_test.dart',
            'test/b_test.dart',
            'test/units/c_test.dart',
          ],
          dart: standInDart('*) echo "dart \$*" >> "$ran"; exit 0 ;;\n'),
          units: '#!/bin/bash\necho "units.sh \$*" >> "$ran"\n',
        );
      });

      test(
        "when nightly.sh runs GitHub's job 3 of 8, away from this machine, "
        'then dart test runs that job of the batches and of test/b_test.dart, each dealt whole, without the tests that need this machine, and no units test runs (S635).',
        () async {
          await _run(checkout, ['--away', '--shard', '3', '8']);

          expect(File(ran).readAsLinesSync(), [
            'dart test -x here -j 1 --total-shards 8 --shard-index 2 --shard-by-suite .dart_tool/test_batches/batch_000_test.dart test/b_test.dart',
          ]);
        },
      );

      test(
        'when nightly.sh runs test/notes/a_test.dart and test/units/c_test.dart away from this machine, '
        'then each runs by itself, without the tests that need this machine (S635).',
        () async {
          await _run(checkout, [
            '--away',
            'test/notes/a_test.dart',
            'test/units/c_test.dart',
          ]);

          expect(File(ran).readAsLinesSync(), [
            'dart test -x here -j 1 test/notes/a_test.dart',
            'units.sh 1 1 test/units/c_test.dart',
          ]);
        },
      );
    },
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart fails in its batch, then fails again alone, and whose units.sh runs no file, passing,',
    () {
      late NightCheckout checkout;

      setUpAll(() async {
        checkout = await nightCheckout(
          files: ['test/notes/a_test.dart'],
          dart: standInDart('''
      *.dart_tool/test_batches/*)
        echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        echo '+0 -1: test/notes/a_test.dart: a note [E]'
        exit 1 ;;
'''),
          units: '#!/bin/bash\nexit 0\n',
        );
      });

      test(
        "when its nightly's check runs, "
        "then test/notes/a_test.dart is said failing, so the night didn't pass whole (L449).",
        () async {
          final steps = (await _night(checkout)).steps;

          expect(
            [steps.notWhole, steps.passedWhole],
            [
              [(file: 'test/notes/a_test.dart', failing: true)],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart flakes in its batch, failing, then passing alone, '
    'and whose units.sh fails in its setup with exit 70 before any units test runs,',
    () {
      late NightCheckout checkout;

      setUpAll(() async {
        checkout = await nightCheckout(
          files: ['test/notes/a_test.dart', 'test/units/c_test.dart'],
          dart: standInDart('''
      *.dart_tool/test_batches/*)
        echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        passed "\$@"
        exit 0 ;;
'''),
          units: '#!/bin/bash\necho units setup failed before tests\nexit 70\n',
        );
      });

      group('when its nightly\'s check runs,', () {
        late LandStepsRan steps;

        setUpAll(() async {
          steps = (await _night(checkout)).steps;
        });

        test(
          'then test/notes/a_test.dart passed alone, a flake (S473).',
          () {
            expect(
              [
                for (final rerun in steps.reruns) [rerun.files, rerun.passed],
              ],
              [
                [
                  ['test/notes/a_test.dart'],
                  true,
                ],
              ],
            );
          },
        );

        test(
          'then test/units/c_test.dart is said not run, so the night didn\'t pass whole (S473; the ruling on its round 3).',
          () {
            expect(
              [steps.notWhole, steps.passedWhole],
              [
                [(file: 'test/units/c_test.dart', failing: false)],
                false,
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart flakes in its batch, failing, then passing alone, '
    'and whose units file test/units/c_test.dart\'s dart test exits 70 before running any test, under the real units.sh,',
    () {
      late NightCheckout checkout;

      setUpAll(() async {
        checkout = await nightCheckout(
          files: ['test/notes/a_test.dart', 'test/units/c_test.dart'],
          dart: standInDart('''
      *test/units/c_test.dart*)
        echo 'Unhandled exception: the test runner failed to start' >&2
        exit 70 ;;
      *.dart_tool/test_batches/*)
        echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        passed "\$@"
        exit 0 ;;
'''),
        );
      });

      test(
        'when its nightly\'s check runs, '
        'then test/units/c_test.dart is said not run, so the night didn\'t pass whole, though test/notes/a_test.dart passed alone (S473; the ruling on its round 3).',
        () async {
          final steps = (await _night(checkout)).steps;

          expect(
            [
              [for (final rerun in steps.reruns) rerun.passed],
              steps.notWhole,
              steps.passedWhole,
            ],
            [
              [true],
              [(file: 'test/units/c_test.dart', failing: false)],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose server test test/grok/reader_test.dart fails in its batch as Cursor\'s SDK doesn\'t come from npm, then passes alone, '
    'and whose units\' packages don\'t come from pub.dev, under the real units.sh,',
    () {
      late NightCheckout checkout;

      setUpAll(() async {
        checkout = await nightCheckout(
          files: ['test/grok/reader_test.dart', 'test/units/c_test.dart'],
          dart: standInDart('''
      *.dart_tool/test_batches/*)
        echo 'registry.npmjs.org answered 503 for @cursor/sdk' >&2
        echo '+0 -1: .dart_tool/test_batches/batch_000_test.dart: test/grok/reader_test.dart the SDK reader [E]'
        exit 1 ;;
      *test/grok/reader_test.dart*)
        passed "\$@"
        exit 0 ;;
      *test/units/c_test.dart*)
        echo 'the units test started'
        passed "\$@"
        exit 0 ;;
'''),
          fetch: '''#!/bin/sh
echo 'pub.dev answered 503' >&2
exit 69
''',
        );
      });

      group('when its nightly\'s check runs,', () {
        late LandStepsRan steps;
        late String log;

        setUpAll(() async {
          final ran = await _night(checkout);
          steps = ran.steps;
          log = ran.log;
        });

        test(
          'then the units\' setup stopped before any units test ran, and test/grok/reader_test.dart passed alone (S473).',
          () {
            expect(
              [
                log.contains('pub.dev answered 503'),
                log.contains('the units test started'),
                [for (final rerun in steps.reruns) rerun.passed],
              ],
              [
                true,
                false,
                [true],
              ],
              reason: log,
            );
          },
        );

        test(
          'then test/units/c_test.dart is said not run, so the night didn\'t pass whole (S473; the ruling on its round 3).',
          () {
            expect(
              [steps.notWhole, steps.passedWhole],
              [
                [(file: 'test/units/c_test.dart', failing: false)],
                false,
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a checkout whose server tests test/notes/a_test.dart and test/notes/b_test.dart pass in their batch, '
    'and whose units test test/units/c_test.dart passes, writing a report of a job of its own where the report it\'s given goes, as ci_jobs_test runs tool/ci/app.sh, under the real units.sh,',
    () {
      late NightCheckout checkout;

      setUpAll(() async {
        checkout = await nightCheckout(
          files: [
            'test/notes/a_test.dart',
            'test/notes/b_test.dart',
            'test/units/c_test.dart',
          ],
          dart: standInDart('''
      *test/units/c_test.dart*)
        $_writesOverItsReport
        passed "\$@"
        exit 0 ;;
      *.dart_tool/test_batches/*)
        batched "\$@" -- test/notes/a_test.dart:success test/notes/b_test.dart:success
        exit 0 ;;
'''),
        );
      });

      test(
        'when its nightly\'s check runs, '
        'then it counts each of the three whole, the batch\'s two among them, so the night passed whole (L486).',
        () async {
          final steps = (await _night(checkout)).steps;

          expect(
            [steps.whole, steps.notWhole, steps.passedWhole],
            [(passed: 3, listed: 3), isEmpty, true],
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose server test test/notes/a_test.dart fails in its batch, then passes alone, and test/notes/b_test.dart passes in that batch, '
    'and whose units test test/units/c_test.dart passes, writing a report of a job of its own where the report it\'s given goes, as ci_jobs_test runs tool/ci/app.sh, under the real units.sh,',
    () {
      late NightCheckout checkout;

      setUpAll(() async {
        checkout = await nightCheckout(
          files: [
            'test/notes/a_test.dart',
            'test/notes/b_test.dart',
            'test/units/c_test.dart',
          ],
          dart: standInDart('''
      *test/units/c_test.dart*)
        $_writesOverItsReport
        passed "\$@"
        exit 0 ;;
      *.dart_tool/test_batches/*)
        batched "\$@" -- test/notes/a_test.dart:failure test/notes/b_test.dart:success
        echo '+1 -1: .dart_tool/test_batches/batch_000_test.dart: test/notes/a_test.dart a note [E]'
        exit 1 ;;
      *test/notes/a_test.dart*)
        passed "\$@"
        exit 0 ;;
'''),
        );
      });

      group('when its nightly\'s check runs,', () {
        late LandStepsRan steps;

        setUpAll(() async {
          steps = (await _night(checkout)).steps;
        });

        test('then test/notes/a_test.dart passed alone, a flake (L486).', () {
          expect(
            [
              for (final rerun in steps.reruns) [rerun.files, rerun.passed],
            ],
            [
              [
                ['test/notes/a_test.dart'],
                true,
              ],
            ],
          );
        });

        test(
          'then it counts each of the three whole, test/notes/b_test.dart in its batch, so the night passed whole (L486).',
          () {
            expect(
              [steps.whole, steps.notWhole, steps.passedWhole],
              [(passed: 3, listed: 3), isEmpty, true],
            );
          },
        );
      });
    },
  );

  group(
    "Given a checkout whose app's test/server/pairing_test.dart is tagged server, and whose tool's test/wire_test.dart is tagged night, which their packages skip,",
    () {
      late NightCheckout checkout;
      late String ran;
      late String report;

      setUp(() async {
        ran = '${await scratchFolder('ran')}/words';
        report = '${await scratchFolder('report')}/report.json';
        checkout = await nightCheckout(
          files: ['test/notes/a_test.dart'],
          texts: {
            '../ruddr_flutter/test/server/pairing_test.dart':
                "@Tags(['server'])\nlibrary;\n\nvoid main() {}\n",
            '../tool/test/wire_test.dart':
                "@Tags(['night'])\nlibrary;\n\nvoid main() {}\n",
          },
          flutter: standInFlutter(calls: ran),
          dart: standInDart('''
      *)
        echo "dart \$*" | sed -E 's/ --file-reporter [^ ]+//' >> "$ran"
        passed "\$@"
        exit 0 ;;
'''),
        );
      });

      test(
        "when nightly.sh runs GitHub's job of the tags server and night, "
        'then the tests of each tag run from their own package, skipped no more (S842).',
        () async {
          await _run(checkout, ['--away', '--tagged', 'server', 'night']);

          expect(File(ran).readAsLinesSync(), [
            'flutter test -j 1 --tags server --run-skipped test/server/pairing_test.dart',
            'dart test -j 1 --tags night --run-skipped ${checkout.checkout}/tool/test/wire_test.dart',
          ]);
        },
      );

      test(
        "when nightly.sh runs GitHub's job of the tags server and night with a report to write, "
        'then it names each file by its path from ruddr_server, as the night lists them (S842).',
        () async {
          await _run(checkout, [
            '--away',
            '--tagged',
            'server',
            'night',
          ], report: report);

          final suites = RegExp(
            r'"path":"([^"]+)"',
          ).allMatches(File(report).readAsStringSync()).map((path) => path[1]);
          expect(suites, [
            '../ruddr_flutter/test/server/pairing_test.dart',
            '../tool/test/wire_test.dart',
          ]);
        },
      );

      test(
        'when nightly.sh runs both files again, away from this machine, '
        "then each runs by itself, by its package's tags of the night on GitHub (S842).",
        () async {
          await _run(checkout, [
            '--away',
            '../ruddr_flutter/test/server/pairing_test.dart',
            '../tool/test/wire_test.dart',
          ]);

          expect(File(ran).readAsLinesSync(), [
            'flutter test -j 1 --tags server || android --run-skipped test/server/pairing_test.dart',
            'dart test -j 1 --tags night --run-skipped ${checkout.checkout}/tool/test/wire_test.dart',
          ]);
        },
      );

      test(
        "when nightly.sh runs GitHub's job of the tag android, which no file has, "
        'then it fails, naming the tag, never passing with nothing run (S842).',
        () async {
          final ended = await _run(checkout, ['--away', '--tagged', 'android']);

          expect(
            (ended.exitCode, ended.stderr),
            (70, 'nightly.sh: no test file is tagged android\n'),
          );
        },
      );
    },
  );

  /// A test file tagged hc and suite, as the live runner's, which its
  /// stand-in dart runs.
  const suiteTagged = """
@Tags(['hc', 'suite'])
library;

void main() {}
""";

  group(
    'Given a checkout whose server tests are test/notes/a_test.dart and test/contract/live_suite_test.dart, tagged hc and suite,',
    () {
      late NightCheckout checkout;
      late String ran;

      setUp(() async {
        ran = '${await scratchFolder('ran')}/words';
        checkout = await nightCheckout(
          files: ['test/notes/a_test.dart'],
          texts: {'test/contract/live_suite_test.dart': suiteTagged},
          dart: standInDart(
            '*) echo "\${HC_BIN:-no hc}: dart \$*" >> "$ran"; exit 0 ;;\n',
            leftOut: ['test/contract/live_suite_test.dart'],
          ),
          units: '#!/bin/bash\necho "units.sh \$*" >> "$ran"\n',
        );
      });

      test(
        "when nightly.sh runs GitHub's job of the files tagged suite, on a runner given /opt/atlas/hc, "
        'then test/contract/live_suite_test.dart runs by itself on that hc, and nothing else does (S639).',
        () async {
          await _run(checkout, ['--away', '--suite'], hc: '/opt/atlas/hc');

          expect(File(ran).readAsLinesSync(), [
            '/opt/atlas/hc: dart test -x here -j 1 -P hc test/contract/live_suite_test.dart',
          ]);
        },
      );

      test(
        "when nightly.sh runs GitHub's job 3 of 8, on a runner given /opt/atlas/hc, "
        'then test/contract/live_suite_test.dart, which would skip there, is none of its files (S639).',
        () async {
          await _run(checkout, [
            '--away',
            '--shard',
            '3',
            '8',
          ], hc: '/opt/atlas/hc');

          expect(
            File(ran).readAsStringSync(),
            isNot(contains('test/contract/live_suite_test.dart')),
          );
        },
      );

      test(
        'when nightly.sh runs test/contract/live_suite_test.dart again, on a runner given /opt/atlas/hc, '
        'then it runs by itself on that hc (S639).',
        () async {
          await _run(checkout, [
            '--away',
            'test/contract/live_suite_test.dart',
          ], hc: '/opt/atlas/hc');

          expect(File(ran).readAsLinesSync(), [
            '/opt/atlas/hc: dart test -x here -j 1 -P hc test/contract/live_suite_test.dart',
          ]);
        },
      );
    },
  );

  group(
    'Given a checkout whose test/notes/a_test.dart passes in its batch, and whose test/contract/live_suite_test.dart, tagged hc and suite, passes on an hc and skips without one,',
    () {
      late NightCheckout checkout;

      setUp(() async {
        checkout = await nightCheckout(
          files: ['test/notes/a_test.dart'],
          texts: {'test/contract/live_suite_test.dart': suiteTagged},
          dart: standInDart(
            '''
      *.dart_tool/test_batches/*)
        batched "\$@" -- test/notes/a_test.dart:success
        exit 0 ;;
      *test/contract/live_suite_test.dart*)
        passed "\$@"
        exit 0 ;;
''',
            leftOut: ['test/contract/live_suite_test.dart'],
          ),
          units: '#!/bin/bash\nexit 0\n',
        );
      });

      test(
        "when its nightly's check runs with HC_BIN given, "
        'then the night passed whole, both files counted (S639).',
        () async {
          final steps = (await _night(checkout, {
            'HC_BIN': '/opt/atlas/hc',
          })).steps;

          expect(
            [steps.whole, steps.notWhole, steps.passedWhole],
            [(passed: 2, listed: 2), isEmpty, true],
          );
        },
      );

      test(
        "when its nightly's check runs with no HC_BIN, "
        "then test/contract/live_suite_test.dart is said not run, never passed as it skips, so the night didn't pass whole (S639).",
        () async {
          final steps = (await _night(checkout, {'HC_BIN': ''})).steps;

          expect(
            [steps.notWhole, steps.passedWhole],
            [
              [(file: 'test/contract/live_suite_test.dart', failing: false)],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose test/contract/claude_live_test.dart is an agent\'s live run, tagged here and live,',
    () {
      /// The night of it, its live run's dart test [ending] so.
      Future<LandStepsRan> nightEnding(String ending) async => (await _night(
        await nightCheckout(
          files: ['test/notes/a_test.dart'],
          texts: {
            'test/contract/claude_live_test.dart': """
@Tags(['here', 'live'])
library;

void main() {}
""",
          },
          dart: standInDart(
            '''
      *.dart_tool/test_batches/*)
        batched "\$@" -- test/notes/a_test.dart:success
        exit 0 ;;
      *-P\\ live*test/contract/claude_live_test.dart*)
$ending
''',
            leftOut: ['test/contract/claude_live_test.dart'],
          ),
          units: '#!/bin/bash\nexit 0\n',
        ),
      )).steps;

      test(
        "when its nightly's check runs, and the live run skips itself, as Claude's limit is used up, "
        "then the night says that it couldn't start, and why, and names no failure (S849).",
        () async {
          final steps = await nightEnding(r'''
        for arg; do case $arg in json:*) out=${arg#json:} ;; esac; done
        passed "$@"
        echo '{"testID":2,"messageType":"skip","message":"Claude 2.1.999 waits for a live run: its limit is used up","type":"print","time":0}' >> "$out"
        exit 0 ;;''');

          expect(
            [steps.unstarted, steps.unstartedAlone, steps.failing],
            [
              [
                (
                  file: 'test/contract/claude_live_test.dart',
                  why:
                      'Claude 2.1.999 waits for a live run: its limit is used up',
                ),
              ],
              true,
              isEmpty,
            ],
          );
        },
      );

      test(
        "when its nightly's check runs, and the live run differs from its kit in a field, "
        'then the night names the recording, the line and the field, as a test of its that failed (S849).',
        () async {
          final steps = await nightEnding('''
        echo "${failingLine((0, _duration))}"
        exit 1 ;;''');

          expect(
            [for (final test in steps.failing) (test.file, test.name)],
            [('test/contract/claude_live_test.dart', _duration)],
          );
        },
      );

      test(
        "when its nightly's check runs, and the live run passes, and prints that a message after an Esc goes in now, where 2.1.358 \"refused\" it, "
        'then the night passed whole, and says that change of it (S917).',
        () async {
          final steps = await nightEnding(r'''
        for arg; do case $arg in json:*) out=${arg#json:} ;; esac; done
        passed "$@"
        echo '{"testID":2,"messageType":"print","message":"changed: Claude 2.1.999: after an Esc: taken. CHANGED: \"refused\" on 2.1.358","type":"print","time":0}' >> "$out"
        exit 0 ;;''');

          expect(
            [steps.passedWhole, steps.changed],
            [
              true,
              [
                (
                  file: 'test/contract/claude_live_test.dart',
                  what:
                      'Claude 2.1.999: after an Esc: taken. CHANGED: "refused" '
                      'on 2.1.358',
                ),
              ],
            ],
          );
        },
      );

      test("when its nightly's check runs, and the live run passes, "
          'then the night passed whole (S849).', () async {
        final steps = await nightEnding('''
        passed "\$@"
        exit 0 ;;''');

        expect(
          [steps.whole, steps.passedWhole],
          [(passed: 2, listed: 2), true],
        );
      });
    },
  );
}

/// A difference of a live run's, as shape.dart says one.
const _duration =
    "claude: transcripts/turn.jsonl:12: durationMs: a string, where its kit's is a number";

/// What a units test does that runs a job of its own, as ci_jobs_test
/// runs tool/ci/app.sh, which writes its report where RUDDR_TESTS_REPORT
/// says, from its start (mechanics only): over the check's, when that
/// reaches it.
const _writesOverItsReport =
    r'''if [ -n "${RUDDR_TESTS_REPORT:-}" ]; then echo '{"type":"start","time":0}' > "$RUDDR_TESTS_REPORT"; fi''';

/// Runs [checkout]'s nightly.sh with [args], on a runner given [hc], when
/// it's given one, and [report] to write, when it's given one (mechanics
/// only).
Future<ProcessResult> _run(
  NightCheckout checkout,
  List<String> args, {
  String? hc,
  String? report,
}) => Process.run(
  'tool/ci/nightly.sh',
  args,
  workingDirectory: checkout.checkout,
  environment: {
    'PATH': '${checkout.bin}:${Platform.environment['PATH']}',
    'RUDDR_TEST_JOBS': '1',
    'HC_BIN': ?hc,
    'RUDDR_TESTS_REPORT': ?report,
  },
);

/// How [checkout]'s nightly.sh ran, with [environment] added (mechanics
/// only).
Future<({LandStepsRan steps, String log})> _night(
  NightCheckout checkout, [
  Map<String, String> environment = const {},
]) => nightRan(checkout, 'tool/ci/nightly.sh', environment: environment);
