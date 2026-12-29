import 'package:test/test.dart';

import '../projects/support/folders.dart' show scratchFolder;
import 'support/app_suite.dart';
import 'support/job_checkout.dart';

/// A part's tests as a job on GitHub runs them (S619; tool/ci/tests.sh;
/// SPEC §19, *A check that fails on tests alone*): those that fail run once
/// more in the company they failed in; when they pass, the job passes and
/// keeps what failed first, for the land and in its summary; when they fail
/// again, it fails, its log's end saying both runs; and a test file the
/// pull request changes, or more than three failing files, run once.
void main() {
  setUpAll(compileJobTools);

  group(
    'Given a pull request that changes notes.txt, '
    'and a client whose a_test.dart fails its first run, saying "no count yet", and whose b_test.dart passes,',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        final aside = await scratchFolder('marks');
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_client/test/a_test.dart': testFailsOnce(
              'no count yet',
              mark: '$aside/a',
            ),
            'ruddr_client/test/b_test.dart': testPasses,
          },
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the client\'s job runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('client', shard: 1, total: 1);
        });

        test('then it passes (S619; lands-speed/p3 A).', () {
          expect(ran.exit, 0);
        });

        test('then a_test.dart ran once more, alone (S619).', () {
          expect(checkout.testCalls, [
            ['test'],
            ['test/a_test.dart'],
          ]);
        });

        test(
          'then it keeps the flake for the land: its part, its file, its name and its first failure (S619).',
          () {
            final flake = ran.flakes!.single;
            expect(
              [flake.part, flake.file, flake.name, flake.lines],
              [
                'client',
                'ruddr_client/test/a_test.dart',
                'counts',
                contains('no count yet'),
              ],
            );
          },
        );

        test(
          'then it keeps its first run\'s output, its last word on it included, and none of its second\'s (S619).',
          () {
            expect(
              ran.firstRun,
              allOf(
                contains('no count yet'),
                contains('Some tests failed.'),
                isNot(contains('All tests passed!')),
              ),
            );
          },
        );

        test(
          'then its summary names the test and its first failure (S619).',
          () {
            expect(
              ran.summary,
              allOf(
                startsWith(
                  '### Failed, then passed as it ran once more: client 1 of 1\n',
                ),
                contains('- `ruddr_client/test/a_test.dart`, "counts"\n'),
                contains('no count yet'),
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given a pull request that changes notes.txt, '
    'and a client whose a_test.dart fails each time it runs, saying "no count", and whose b_test.dart passes,',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_client/test/a_test.dart': testFails('no count'),
            'ruddr_client/test/b_test.dart': testPasses,
          },
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the client\'s job runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('client', shard: 1, total: 1);
        });

        test('then it fails, keeping no flake (S619).', () {
          expect((ran.exit, ran.flakes), (1, null));
        });

        test(
          'then its log ends with the test\'s failure in each of its two runs, folded under its name, and with why the job failed (S619).',
          () {
            final end = ran.log.substring(ran.log.indexOf('::group::❌'));
            expect(
              end.split('\n'),
              containsAllInOrder([
                endsWith('ruddr_client/test/a_test.dart: counts'),
                'Its first run:',
                endsWith('counts [E]'),
                '  no count',
                'As it ran once more, in its company:',
                endsWith('counts [E]'),
                '  no count',
                '::endgroup::',
                '::error::the client part\'s tests failed with exit 1, and again as they ran once more in their company, with exit 1',
              ]),
            );
          },
        );
      });
    },
  );

  group(
    'Given a pull request that changes the client\'s a_test.dart, which fails its first run, saying "no count yet",',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        final aside = await scratchFolder('marks');
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_client/test/a_test.dart': testPasses,
            'ruddr_client/test/b_test.dart': testPasses,
          },
          changes: {
            'ruddr_client/test/a_test.dart': testFailsOnce(
              'no count yet',
              mark: '$aside/a',
            ),
          },
        );
      });

      group('when the client\'s job runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('client', shard: 1, total: 1);
        });

        test('then it fails, its tests run once (S619; S469).', () {
          expect(
            [ran.exit, checkout.testCalls],
            [
              1,
              [
                ['test'],
              ],
            ],
          );
        });

        test(
          'then its log ends with the test\'s failure, and with why it didn\'t run again (S619).',
          () {
            final end = ran.log.substring(ran.log.indexOf('::group::❌'));
            expect(
              end.split('\n'),
              containsAllInOrder([
                endsWith('ruddr_client/test/a_test.dart: counts'),
                '  no count yet',
                '::endgroup::',
                '::error::the client part\'s tests failed with exit 1, not run again: its patch changes ruddr_client/test/a_test.dart',
              ]),
            );
          },
        );
      });
    },
  );

  group(
    'Given a pull request that changes notes.txt, '
    'and a client whose a_test.dart, b_test.dart, c_test.dart and d_test.dart each fail,',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_client/test/a_test.dart': testFails('no count'),
            'ruddr_client/test/b_test.dart': testFails('no count'),
            'ruddr_client/test/c_test.dart': testFails('no count'),
            'ruddr_client/test/d_test.dart': testFails('no count'),
          },
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the client\'s job runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('client', shard: 1, total: 1);
        });

        test(
          'then it fails, its tests run once, as four files are no flake\'s (S619; S469).',
          () {
            expect(
              (
                ran.exit,
                checkout.testCalls.length,
                ran.log.trimRight().split('\n').last,
              ),
              (
                1,
                1,
                '::error::the client part\'s tests failed with exit 1, not run again: 4 files failed, more than 3',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given a pull request that changes notes.txt, '
    'and a server whose test/chats/a_test.dart fails its first run, saying "no count yet", '
    'and whose test/agents/b_test.dart, test/machine/c_test.dart and test/transcripts/d_test.dart pass, each file in a batch of its own,',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        final aside = await scratchFolder('marks');
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_server/test/agents/b_test.dart': testPasses,
            'ruddr_server/test/chats/a_test.dart': testFailsOnce(
              'no count yet',
              mark: '$aside/a',
            ),
            'ruddr_server/test/machine/c_test.dart': testPasses,
            'ruddr_server/test/transcripts/d_test.dart': testPasses,
          },
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the server\'s job 1 of 1 runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('server', shard: 1, total: 1);
        });

        test(
          'then it passes, keeping test/chats/a_test.dart as a flake (S619).',
          () {
            expect(
              [ran.exit, for (final flake in ran.flakes!) flake.file],
              [0, 'test/chats/a_test.dart'],
            );
          },
        );

        test(
          'then its summary says how its first run spent the machine, and how long it had nothing to run (S796).',
          () {
            expect(
              ran.summary,
              matches(
                RegExp(
                  r'^server 1 of 1, \d+ s, 1 at once: .* with nothing to run ',
                  multiLine: true,
                ),
              ),
            );
          },
        );

        test(
          'then what ran once more is the batch that holds it, its company (S619).',
          () {
            expect(checkout.testCalls, [
              [
                '.dart_tool/test_batches/batch_000_test.dart',
                '.dart_tool/test_batches/batch_001_test.dart',
                '.dart_tool/test_batches/batch_002_test.dart',
                '.dart_tool/test_batches/batch_003_test.dart',
              ],
              ['.dart_tool/test_batches/batch_001_test.dart'],
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a pull request that changes notes.txt, '
    'and a server whose tests pass, and to which npm answers 502 for Cursor\'s SDK the first time it\'s fetched, then gives it,',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        final aside = await scratchFolder('marks');
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_server/test/agents/b_test.dart': testPasses,
            'ruddr_server/test/chats/a_test.dart': testPasses,
            'ruddr_server/test/machine/c_test.dart': testPasses,
            'ruddr_server/test/transcripts/d_test.dart': testPasses,
            'ruddr_server/tool/grok_sdk.dart':
                """
import 'dart:io';

void main() {
  final mark = File('$aside/fetched');
  if (mark.existsSync()) return;
  mark.createSync();
  stderr.writeln('npm answered 502');
  exitCode = 1;
}
""",
          },
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the server\'s job 1 of 1 runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('server', shard: 1, total: 1);
        });

        test('then it passes, its log saying why it fetched twice (L533).', () {
          expect(
            [ran.exit, ran.log],
            [
              0,
              stringContainsInOrder([
                'npm answered 502\n',
                'server.sh: Cursor\'s SDK didn\'t come, so it\'s fetched once more\n',
              ]),
            ],
          );
        });

        test('then its tests ran once, with no flake kept (L533).', () {
          expect([checkout.testCalls.length, ran.flakes], [1, null]);
        });
      });
    },
  );

  test(
    'Given a pull request that changes notes.txt, '
    'and a server whose tests pass, and to which npm answers 502 for Cursor\'s SDK each time it\'s fetched, '
    'when the server\'s job 1 of 1 runs its tests on GitHub, '
    'then it fails, its log saying npm\'s answer to both fetches (L533).',
    () async {
      final checkout = await JobCheckout.make(
        tests: {
          'ruddr_server/test/agents/b_test.dart': testPasses,
          'ruddr_server/test/chats/a_test.dart': testPasses,
          'ruddr_server/test/machine/c_test.dart': testPasses,
          'ruddr_server/test/transcripts/d_test.dart': testPasses,
          'ruddr_server/tool/grok_sdk.dart': """
import 'dart:io';

void main() {
  stderr.writeln('npm answered 502');
  exitCode = 1;
}
""",
        },
        changes: {'notes.txt': 'S80\n'},
      );

      final ran = await checkout.run('server', shard: 1, total: 1);

      expect(ran.exit, isNot(0));
      expect('npm answered 502\n'.allMatches(ran.log), hasLength(2));
    },
  );

  group(
    'Given a pull request that changes notes.txt, '
    'and a server whose test/machine/a_test.dart, tagged hc, fails its first run, saying "no core yet", '
    'and whose test/contract/b_test.dart, tagged hc, and test/chats/c_test.dart, with no tag, pass,',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        final aside = await scratchFolder('marks');
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_server/test/machine/a_test.dart':
                "@Tags(['hc'])\nlibrary;\n\n"
                '${testFailsOnce('no core yet', mark: '$aside/a')}',
            'ruddr_server/test/contract/b_test.dart':
                "@Tags(['hc'])\nlibrary;\n\n$testPasses",
            'ruddr_server/test/chats/c_test.dart': testPasses,
          },
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the job of the tests tagged hc runs on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('hc', shard: 1, total: 1);
        });

        test(
          'then it passes, keeping test/machine/a_test.dart as a flake (S639).',
          () {
            expect(
              [ran.exit, for (final flake in ran.flakes!) flake.file],
              [0, 'ruddr_server/test/machine/a_test.dart'],
            );
          },
        );

        test(
          'then what ran is the files tagged hc, wherever they are, and once more a_test.dart alone (S639).',
          () {
            expect(checkout.testCalls, [
              ['test/contract/b_test.dart', 'test/machine/a_test.dart'],
              ['test/machine/a_test.dart'],
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a pull request that changes the server\'s test/machine/a_test.dart, tagged hc, which fails its first run, saying "no core yet",',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        final aside = await scratchFolder('marks');
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_server/test/machine/a_test.dart':
                "@Tags(['hc'])\nlibrary;\n\n$testPasses",
          },
          changes: {
            'ruddr_server/test/machine/a_test.dart':
                "@Tags(['hc'])\nlibrary;\n\n"
                '${testFailsOnce('no core yet', mark: '$aside/a')}',
          },
        );
      });

      group('when the job of the tests tagged hc runs on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('hc', shard: 1, total: 1);
        });

        test(
          'then it fails, its tests run once, as its patch changes the one that failed (S639; S469).',
          () {
            expect(
              [
                ran.exit,
                checkout.testCalls,
                ran.log.trimRight().split('\n').last,
              ],
              [
                1,
                [
                  ['test/machine/a_test.dart'],
                ],
                '::error::the hc part\'s tests failed with exit 1, not run again: its patch changes ruddr_server/test/machine/a_test.dart',
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a pull request that changes notes.txt, '
    'and the units\' tests a_test.dart, which fails its first run, saying "no count yet", and b_test.dart, which passes,',
    () {
      late JobCheckout checkout;

      setUpAll(() async {
        final aside = await scratchFolder('marks');
        checkout = await JobCheckout.make(
          tests: {
            'ruddr_server/test/units/a_test.dart': testFailsOnce(
              'no count yet',
              mark: '$aside/a',
            ),
            'ruddr_server/test/units/b_test.dart': testPasses,
          },
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the units\' job 1 of 1 runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run('units', shard: 1, total: 1);
        });

        test(
          'then it passes, keeping test/units/a_test.dart as a flake (S619).',
          () {
            expect(
              [ran.exit, for (final flake in ran.flakes!) flake.file],
              [0, 'test/units/a_test.dart'],
            );
          },
        );

        test('then a_test.dart ran once more, alone (S619).', () {
          expect(checkout.testCalls, [
            ['test/units/a_test.dart'],
            ['test/units/b_test.dart'],
            ['test/units/a_test.dart'],
          ]);
        });
      });
    },
  );

  group(
    'Given a pull request that changes notes.txt, '
    'and an app whose test/shell/a_test.dart fails its first run once test/app_test.dart runs, and whose test/app_test.dart and test/licences_test.dart pass,',
    () {
      late AppSuite suite;
      late JobCheckout checkout;

      setUpAll(() async {
        suite = await appSuite({
          'test/app_test.dart': passes,
          'test/licences_test.dart': passes,
          'test/shell/a_test.dart': failsItsFirstRunOnce('test/app_test.dart'),
        });
        checkout = await JobCheckout.ofApp(
          suite,
          changes: {'notes.txt': 'S80\n'},
        );
      });

      group('when the app\'s job 1 of 1 runs its tests on GitHub,', () {
        late JobRan ran;

        setUpAll(() async {
          ran = await checkout.run(
            'app',
            shard: 1,
            total: 1,
            environment: suite.environment,
          );
        });

        test(
          'then it passes, keeping ruddr_flutter/test/shell/a_test.dart as a flake (S619).',
          () {
            expect(
              [ran.exit, for (final flake in ran.flakes!) flake.file],
              [0, 'ruddr_flutter/test/shell/a_test.dart'],
            );
          },
        );

        test('then a_test.dart ran once more, alone (S619).', () {
          expect(suite.runs(), [
            'test/app_test.dart test/licences_test.dart test/shell/a_test.dart',
            'test/shell/a_test.dart',
          ]);
        });
      });
    },
  );
}
