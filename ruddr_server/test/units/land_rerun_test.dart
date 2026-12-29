import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../support/built_programs.dart';
import '../support/kernel_programs.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// A land's check that fails on tests alone runs them once more, in their
/// company, and goes on when they pass (S469; SPEC §19, *A check that
/// fails on tests alone*; lands-speed/p3 A, the owner, 2026-12-14): the
/// check runs its project's check, then each part's check and its tests, a
/// step at a time, and a failure names its step; a part's failing tests
/// run again from the worktree as they found it, given their own files,
/// which their part's rerun line runs in their company; when they pass,
/// the check goes on with the parts after, the land commits once all pass,
/// and each flake is recorded with the land and woken; when they fail
/// again, the unit goes back naming both runs; a test file its patch
/// changes, more than three failing files, and a failure before the tests
/// run again never; and the queue treats a land rerunning as one checking.
void main() {
  withServerpod(
    'A land\'s tests run once more',
    (sessionBuilder, _) {
      late String batches;

      setUpAll(() async {
        batches = await _compiledBatches();
        _pubCache = await scratchFolder('packages');
        await ownPubCache(_pubCache);
      });

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, a package whose test/flaky_test.dart fails while the scratch folder holds no mark, which it leaves there, and whose test/steady_test.dart passes, whose check fetches its packages, whose tests are dart test\'s, and whose rerun notes the files it\'s given and runs dart test of them, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        check: 'export PUB_CACHE=$_pubCache; cd notes && $_fetch'
        tests: 'export PUB_CACHE=$_pubCache; cd notes && dart test -j 1'
        rerun: 'printf "%s\\n" "\$@" > $scripts/given; export PUB_CACHE=$_pubCache; cd notes && dart test -j 1 "\$@"'
''',
              base: {
                'notes/pubspec.yaml': _fixturePubspec,
                'notes/test/flaky_test.dart': _markTest(scripts),
                'notes/test/steady_test.dart': _passingTest,
              },
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late String landed;
            late UnitLand land;
            late List<String> wake;
            late String first;
            late String given;

            setUpAll(() async {
              await team.land();
              landed = await team.landed();
              land = await team.theLand();
              wake = await team.wakeOf('flake in the land of S80');
              first = switch (land.flakes?.singleOrNull) {
                final flake? => await File(flake.log).readAsString(),
                null => '',
              };
              given = await _textOf('$scripts/given');
            });

            test(
              'then main holds S80\'s commit, its check passing as flaky_test.dart passed once more (S469; lands-speed/p3 A).',
              () {
                expect(landed, 'feat: Add S80');
              },
            );

            test(
              'then its land\'s record names the flake: its part notes, its file test/flaky_test.dart, as its tests named it, its full name, its failure, and its first run\'s log beside its worktree (S469).',
              () {
                final flake = land.flakes!.single;
                expect(
                  [
                    flake.attempt,
                    flake.partName,
                    flake.file,
                    flake.name,
                    _withoutCounts(flake.lines).split('\n').take(4).toList(),
                    flake.log,
                  ],
                  [
                    0,
                    'notes',
                    'test/flaky_test.dart',
                    _markTestName,
                    [
                      'test/flaky_test.dart: $_markTestName [E]',
                      '  Expected: true',
                      '    Actual: <false>',
                      '  no mark yet',
                    ],
                    '${team.repository}/.ruddr/flake-${land.key}.0.notes.log',
                  ],
                );
              },
            );

            test(
              'then you are woken with the flake: its part, its file, its name and its first run\'s log, then its failure (S469).',
              () {
                expect(
                  [wake.first, _withoutCounts(wake[1]), wake[2]],
                  [
                    'flake in the land of S80: the notes part\'s '
                        'test/flaky_test.dart, "$_markTestName", failed, '
                        'then passed as its tests ran once more in their '
                        'company, so the land went on · its first run\'s log '
                        '${land.flakes!.single.log}',
                    'test/flaky_test.dart: $_markTestName [E]',
                    '  Expected: true',
                  ],
                );
              },
            );

            test(
              'then its first run\'s log, kept apart, holds its failure and dart test\'s last word on it, and none of its rerun\'s lines (S469).',
              () {
                expect(
                  (
                    failure: first.contains('no mark yet'),
                    failed: first.contains('Some tests failed.'),
                    rerun: first.contains('All tests passed!'),
                  ),
                  (failure: true, failed: true, rerun: false),
                );
              },
            );

            test(
              'then its rerun was given flaky_test.dart alone, as its tests\' output named it (S469).',
              () {
                expect(given, 'test/flaky_test.dart\n');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, a package whose test/a_test.dart, test/b_test.dart and test/c_test.dart each note their letter in the scratch folder\'s order as they run, test/a_test.dart then failing while the folder holds no mark, which it leaves there, whose tests are dart test\'s of the three in turn, stopping at their first failure and writing their json report, whose rerun runs dart test of the files it\'s given so, and whose files line prints the three, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        check: 'export PUB_CACHE=$_pubCache; cd notes && $_fetch'
        tests: 'export PUB_CACHE=$_pubCache; cd notes && dart test -j 1 --fail-fast --file-reporter "json:\$RUDDR_TESTS_REPORT" test/a_test.dart test/b_test.dart test/c_test.dart'
        rerun: 'export PUB_CACHE=$_pubCache; cd notes && dart test -j 1 --fail-fast --file-reporter "json:\$RUDDR_TESTS_REPORT" "\$@"'
        files: 'printf "%s\\n" test/a_test.dart test/b_test.dart test/c_test.dart'
''',
              base: {
                'notes/pubspec.yaml': _fixturePubspec,
                'notes/test/a_test.dart': _notesItsRun(
                  scripts,
                  'a',
                  fails: 'mark',
                ),
                'notes/test/b_test.dart': _notesItsRun(scripts, 'b'),
                'notes/test/c_test.dart': _notesItsRun(scripts, 'c'),
              },
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late String landed;
            late String order;

            setUpAll(() async {
              await team.land();
              landed = await team.landed();
              order = await _textOf('$scripts/order');
            });

            test(
              'then main holds S80\'s commit, as test/a_test.dart passed once more and the rest of them passed (S487).',
              () {
                expect(landed, 'feat: Add S80');
              },
            );

            test(
              'then test/a_test.dart ran, stopping its tests, then again, then test/b_test.dart and test/c_test.dart, each once (S487).',
              () {
                expect(order, 'a\na\nb\nc\n');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, a package whose test/a_test.dart, test/b_test.dart and test/c_test.dart each note their letter in the scratch folder\'s order as they run, test/a_test.dart then failing always, whose tests are dart test\'s of the three in turn, stopping at their first failure and writing their json report, whose rerun runs dart test of the files it\'s given so, and whose files line prints the three, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        check: 'export PUB_CACHE=$_pubCache; cd notes && $_fetch'
        tests: 'export PUB_CACHE=$_pubCache; cd notes && dart test -j 1 --fail-fast --file-reporter "json:\$RUDDR_TESTS_REPORT" test/a_test.dart test/b_test.dart test/c_test.dart'
        rerun: 'export PUB_CACHE=$_pubCache; cd notes && dart test -j 1 --fail-fast --file-reporter "json:\$RUDDR_TESTS_REPORT" "\$@"'
        files: 'printf "%s\\n" test/a_test.dart test/b_test.dart test/c_test.dart'
''',
              base: {
                'notes/pubspec.yaml': _fixturePubspec,
                'notes/test/a_test.dart': _notesItsRun(
                  scripts,
                  'a',
                  fails: 'always',
                ),
                'notes/test/b_test.dart': _notesItsRun(scripts, 'b'),
                'notes/test/c_test.dart': _notesItsRun(scripts, 'c'),
              },
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> findings;
            late String order;
            late UnitLand land;
            late String tip;

            setUpAll(() async {
              await team.land();
              land = await team.theLand();
              findings = await team.world.lineIn(
                team.implementer,
                'unit S80 findings',
              );
              order = await _textOf('$scripts/order');
              tip = team.before.substring(0, 7);
            });

            test(
              'then S80 goes back to its member, its blocker naming the notes part\'s tests failing again in their company, and its first run naming test/a_test.dart\'s test (S487).',
              () {
                expect(
                  [findings[1], findings[2], _withoutCounts(findings[3])],
                  [
                    'blocker: the notes part\'s tests failed with exit 1, and '
                        'again as they ran once more in their company, with '
                        'exit 1 on main at $tip · its log '
                        '${land.worktree}.log · its worktree ${land.worktree}',
                    'its first run:',
                    'test/a_test.dart: $_notesItsRunName [E]',
                  ],
                );
              },
            );

            test(
              'then test/a_test.dart ran twice, and test/b_test.dart and test/c_test.dart never, the check stopping at its failure (S487).',
              () {
                expect(order, 'a\na\n');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose tests print a failing test in test/a_test.dart and one in test/b_test.dart and fail with exit 1, and whose rerun notes the files it\'s given, prints the same and fails with exit 1 again, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        tests: 'bash ${_script(scripts, 'tests', _failingAB)}'
        rerun: 'printf "%s\\n" "\$@" > $scripts/given; bash ${_script(scripts, 'rerun', _failingAB)}'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> findings;
            late String given;
            late UnitLand land;
            late String tip;

            setUpAll(() async {
              await team.land();
              land = await team.theLand();
              findings = await team.world.lineIn(
                team.implementer,
                'unit S80 findings',
              );
              given = await _textOf('$scripts/given');
              tip = team.before.substring(0, 7);
            });

            test(
              'then S80 goes back to its member, its findings naming the notes part\'s tests and both runs: each first failure, then its rerun\'s last lines (S469; lands-speed/p3 A).',
              () {
                expect(findings, [
                  'unit S80 findings, round 1, from ruddr · fix them, then '
                      'ruddr unit done S80 --patch <file>',
                  'blocker: the notes part\'s tests failed with exit 1, and '
                      'again as they ran once more in their company, with '
                      'exit 1 on main at $tip · its log '
                      '${land.worktree}.log · its worktree ${land.worktree}',
                  'its first run:',
                  '00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]',
                  '  Expected: a',
                  '00:01 +0 -2: test/b_test.dart: Given b, then it holds. [E]',
                  '  Expected: b',
                  'its rerun:',
                  '00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]',
                  '  Expected: a',
                  '00:01 +0 -2: test/b_test.dart: Given b, then it holds. [E]',
                  '  Expected: b',
                  '00:02 +0 -2: Some tests failed.',
                ]);
              },
            );

            test(
              'then its rerun was given both files, its tests run to their end (S469).',
              () {
                expect(given, 'test/a_test.dart\ntest/b_test.dart\n');
              },
            );

            test('then its land records no flake (S469).', () {
              expect(land.flakes, isNull);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part client, of client/, whose check notes "client analyze" then "app analyze" in order.txt, and whose tests note "client tests" and fail as test/c_test.dart while the scratch folder holds no mark, which they leave there, and whose rerun notes "client rerun" and runs them again, '
        'and a part app, of app/, whose check notes "app analyze, its own" and fails with exit 2 as analyze finds an issue, and whose tests note "app tests", '
        'and S80 passed, writing client/c.txt and app/a.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('parts');
            final clientTests = _script(scripts, 'client-tests', '''
echo "client tests" >> $scripts/order.txt
if [ ! -e $scripts/mark ]; then
  touch $scripts/mark
  echo "00:01 +0 -1: test/c_test.dart: Given c, then it holds. [E]"
  exit 1
fi
echo "00:01 +1: All tests passed!"
''');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      client:
        paths: [client/]
        check: 'echo "client analyze" >> $scripts/order.txt; echo "app analyze" >> $scripts/order.txt'
        tests: 'bash $clientTests'
        rerun: 'echo "client rerun" >> $scripts/order.txt; bash $clientTests'
      app:
        paths: [app/]
        check: 'echo "app analyze, its own" >> $scripts/order.txt; echo "1 issue found"; exit 2'
        tests: 'echo "app tests" >> $scripts/order.txt'
''',
              writes: {'client/c.txt': 'S80\n', 'app/a.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> order;
            late List<String> wake;
            late UnitLand land;

            setUpAll(() async {
              await team.land();
              land = await team.theLand();
              wake = await team.world.lineIn(
                team.coordinator,
                'unit S80 went back',
              );
              order = await File('$scripts/order.txt').readAsLines();
            });

            test(
              'then the client part\'s check, its app analyze in it, runs before its tests, which run once more, then the app part\'s check, and its tests never (S469).',
              () {
                expect(order, [
                  'client analyze',
                  'app analyze',
                  'client tests',
                  'client rerun',
                  'client tests',
                  'app analyze, its own',
                ]);
              },
            );

            test(
              'then S80 goes back, the app part\'s check failing with exit 2, its last line said (S469).',
              () {
                expect(
                  [wake.first, wake.last],
                  [
                    'unit S80 went back to server-implementer, round 1: the '
                        'app part\'s check failed with exit 2 · its log '
                        '${land.worktree}.log · its worktree ${land.worktree}',
                    '1 issue found',
                  ],
                );
              },
            );

            test(
              'then its land records the client part\'s flake, test/c_test.dart (S469).',
              () {
                expect(
                  [
                    for (final flake in land.flakes!)
                      '${flake.partName} ${flake.file} ${flake.name}',
                  ],
                  ['client test/c_test.dart Given c, then it holds.'],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose tests print a failing test in test/a_test.dart and fail with exit 1, and whose rerun notes it ran, '
        'and S80 passed, writing notes/test/a_test.dart,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        tests: 'cd notes && echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"; exit 1'
        rerun: 'touch $scripts/ran'
''',
              writes: {'notes/test/a_test.dart': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> findings;
            late bool ran;
            late UnitLand land;

            setUpAll(() async {
              await team.land();
              land = await team.theLand();
              findings = await team.world.lineIn(
                team.implementer,
                'unit S80 findings',
              );
              ran = File('$scripts/ran').existsSync();
            });

            test(
              'then S80 goes back as before, its tests not run again: its patch changes notes/test/a_test.dart, its own to hold (S469).',
              () {
                expect(
                  (blocker: findings[1], ran: ran),
                  (
                    blocker:
                        'blocker: the notes part\'s tests failed with exit 1, '
                        'not run again: its patch changes '
                        'notes/test/a_test.dart on main at '
                        '${team.before.substring(0, 7)} · its log '
                        '${land.worktree}.log · its worktree ${land.worktree}',
                    ran: false,
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose tests print a failing test in each of test/a_test.dart, test/b_test.dart, test/c_test.dart and test/d_test.dart and fail with exit 1, and whose rerun notes it ran, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        tests: 'bash ${_script(scripts, 'tests', '''
for name in a b c d; do
  echo "00:01 +0 -1: test/\${name}_test.dart: Given \$name, then it holds. [E]"
done
exit 1
''')}'
        rerun: 'touch $scripts/ran'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> wake;
            late bool ran;

            setUpAll(() async {
              await team.land();
              wake = await team.world.lineIn(
                team.coordinator,
                'unit S80 went back',
              );
              ran = File('$scripts/ran').existsSync();
            });

            test(
              'then S80 goes back as before, its tests not run again: 4 files failed, more than three (S469).',
              () {
                expect(
                  (words: wake.first.split(' · ').first, ran: ran),
                  (
                    words:
                        'unit S80 went back to server-implementer, round 1: '
                        'the notes part\'s tests failed with exit 1, not run '
                        'again: 4 files failed, more than 3',
                    ran: false,
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check prints "1 issue found", as analyze, and fails with exit 3, whose tests note they ran, and whose rerun does too, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        check: 'echo "1 issue found"; exit 3'
        tests: 'touch $scripts/tested'
        rerun: 'touch $scripts/ran'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> wake;
            late List<bool> ran;

            setUpAll(() async {
              await team.land();
              wake = await team.world.lineIn(
                team.coordinator,
                'unit S80 went back',
              );
              ran = [
                File('$scripts/tested').existsSync(),
                File('$scripts/ran').existsSync(),
              ];
            });

            test(
              'then S80 goes back as before, the notes part\'s check failing with exit 3, its tests never run, nor run again (S469).',
              () {
                expect(
                  (words: wake.first.split(' · ').first, ran: ran.toString()),
                  (
                    words:
                        'unit S80 went back to server-implementer, round 1: '
                        'the notes part\'s check failed with exit 3',
                    ran: '[false, false]',
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that prints "the changelog is off" and fails with exit 3, with a part notes, of notes/, whose tests note they ran, and whose rerun does too, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              check: 'echo "the changelog is off"; exit 3',
              parts:
                  '''
      notes:
        paths: [notes/]
        tests: 'touch $scripts/tested'
        rerun: 'touch $scripts/ran'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> wake;
            late List<bool> ran;

            setUpAll(() async {
              await team.land();
              wake = await team.world.lineIn(
                team.coordinator,
                'unit S80 went back',
              );
              ran = [
                File('$scripts/tested').existsSync(),
                File('$scripts/ran').existsSync(),
              ];
            });

            test(
              'then S80 goes back as before, the project\'s check failing with exit 3, the part\'s tests never run, nor run again (S469).',
              () {
                expect(
                  (words: wake.first.split(' · ').first, ran: ran.toString()),
                  (
                    words:
                        'unit S80 went back to server-implementer, round 1: '
                        'the project\'s check failed with exit 3',
                    ran: '[false, false]',
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of fixture/, a package whose test/a_test.dart adds to a static that test/b_test.dart, which fails unless it\'s empty, shares with it, whose check fetches its packages, whose tests run dart test of the batch the server\'s tool/test_batches.dart writes of its test folder, and whose rerun runs the batches it gives of the files it\'s given, '
        'and S80 passed, writing fixture/notes.txt,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      server:
        paths: [fixture/]
        check: 'export PUB_CACHE=$_pubCache; cd fixture && $_fetch'
        tests: 'export PUB_CACHE=$_pubCache; cd fixture && paths=\$($batches --batches 1 test) && dart test -j 1 \$paths'
        rerun: 'export PUB_CACHE=$_pubCache; cd fixture && paths=\$($batches --batches 1 test -- "\$@") && dart test -j 1 \$paths'
''',
              base: {
                'fixture/pubspec.yaml': _fixturePubspec,
                'fixture/test/shared.dart': 'final shared = <String>[];\n',
                'fixture/test/a_test.dart': _addsToShared,
                'fixture/test/b_test.dart': _readsShared,
              },
              writes: {'fixture/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late List<String> findings;
            late UnitLand land;

            setUpAll(() async {
              await team.land();
              land = await team.theLand();
              findings = await team.world.lineIn(
                team.implementer,
                'unit S80 findings',
              );
            });

            test(
              'then b_test.dart fails again in its rerun, run after a_test.dart in their batch, and S80 goes back, naming both runs, its first by b_test.dart\'s test, under its file\'s group in the batch (S469).',
              () {
                expect(
                  [
                    findings[1].split(' on main').first,
                    findings[2],
                    _withoutCounts(findings[3]),
                  ],
                  [
                    'blocker: the server part\'s tests failed with exit 1, '
                        'and again as they ran once more in their company, '
                        'with exit 1',
                    'its first run:',
                    'test/b_test.dart $_readsSharedName [E]',
                  ],
                );
              },
            );

            test('then its land records no flake (S469).', () {
              expect(land.flakes, isNull);
            });
          });
        },
      );

      group(
        'Given a passed unit S80 whose patch touches the server and units parts, and one test in each part fails on its first run,',
        () {
          late _Team team;
          late String serverCompany;
          late String unitsCompany;

          setUpAll(() async {
            final serverMark = await scratchFolder('server-flake');
            final unitsMark = await scratchFolder('units-flake');
            serverCompany = '$serverMark/company';
            unitsCompany = '$unitsMark/company';
            final root = Directory.current.parent.path;
            final serverTests =
                'cd ruddr_server && '
                'paths=\$($batches --batches 1 test/server';
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      server:
        paths: [ruddr_server/notes.txt]
        check: 'export PUB_CACHE=$_pubCache; cd ruddr_server && $_fetch'
        tests: 'export PUB_CACHE=$_pubCache; $serverTests) && dart test -r expanded -j 1 \$paths'
        rerun: 'export PUB_CACHE=$_pubCache; $serverTests -- "\$@") && dart test -r expanded -j 1 \$paths'
      units:
        paths: [ruddr_server/test/units/]
        check: 'chmod +x tool/ci/fetch.sh'
        tests: 'export PUB_CACHE=$_pubCache RUDDR_TEST_JOBS=1; bash tool/ci/units.sh --here 1 1'
        rerun: 'export PUB_CACHE=$_pubCache RUDDR_TEST_JOBS=1; bash tool/ci/units.sh --here 1 1 "\$@"'
''',
              base: {
                for (final script in ['units.sh', 'seconds.py', 'fetch.sh'])
                  'tool/ci/$script': File(
                    '$root/tool/ci/$script',
                  ).readAsStringSync(),
                'ruddr_client/pubspec.yaml':
                    'name: fixture_client\nenvironment:\n  sdk: ^3.8.0\n',
                'ruddr_server/pubspec.yaml': _fixturePubspec,
                'ruddr_server/test/server/a_flaky_test.dart': _markTest(
                  serverMark,
                ),
                'ruddr_server/test/server/b_company_test.dart': _countsRuns(
                  serverCompany,
                ),
                'ruddr_server/test/units/a_flaky_test.dart': _markTest(
                  unitsMark,
                ),
                'ruddr_server/test/units/b_steady_test.dart': _countsRuns(
                  unitsCompany,
                ),
              },
              writes: {
                'ruddr_server/notes.txt': 'S80\n',
                'ruddr_server/test/units/notes.txt': 'S80\n',
              },
            );
          });

          group('when you land S80,', () {
            late UnitLand land;
            late String landed;
            late List<String> serverRuns;
            late List<String> unitsRuns;
            late List<String> unitsLog;

            setUpAll(() async {
              await team.land();
              landed = await team.landed();
              land = await team.theLand();
              final flakes = land.flakes ?? const <LandFlake>[];
              serverRuns = await File(serverCompany).readAsLines();
              unitsRuns = await File(unitsCompany).readAsLines();
              unitsLog = await _logLinesOf(flakes, 'units');
            });

            test('then main holds S80\'s commit (S469).', () {
              expect(landed, 'feat: Add S80');
            });

            test(
              'then the server records its flake by its own file (S469).',
              () {
                expect(
                  [
                    for (final flake in land.flakes ?? const <LandFlake>[])
                      if (flake.partName == 'server') flake.file,
                  ],
                  ['test/server/a_flaky_test.dart'],
                );
              },
            );

            test(
              'then the server reruns the other file in the same batch (S469).',
              () {
                expect(serverRuns, ['ran', 'ran']);
              },
            );

            test(
              'then the units part records its flake by its own file (S469).',
              () {
                expect(
                  [
                    for (final flake in land.flakes ?? const <LandFlake>[])
                      if (flake.partName == 'units') flake.file,
                  ],
                  ['test/units/a_flaky_test.dart'],
                );
                expect(
                  unitsLog,
                  contains('test/units/a_flaky_test.dart: $_markTestName [E]'),
                );
              },
            );

            test('then the units part runs the steady file once (S469).', () {
              expect(unitsRuns, ['ran']);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose tests write notes/mark and add a line to notes/notes.txt, then fail as test/a_test.dart, and whose rerun notes whether notes/mark is there and what notes/notes.txt holds, and passes, '
        'and S80 passed, writing notes/notes.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('notes');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        tests: 'touch notes/mark; echo more >> notes/notes.txt; echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"; exit 1'
        rerun: '{ [ -e notes/mark ] && echo "a mark" || echo "no mark"; cat notes/notes.txt; } > $scripts/seen'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late String landed;
            late String seen;

            setUpAll(() async {
              await team.land();
              landed = await team.landed();
              seen = await _textOf('$scripts/seen');
            });

            test(
              'then its rerun starts from the worktree as its tests found it: no mark, and notes.txt as S80 wrote it (S469).',
              () {
                expect(seen, 'no mark\nS80\n');
              },
            );

            test('then main holds S80\'s commit (S469).', () {
              expect(landed, 'feat: Add S80');
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part app, of app/, whose tests, in app/, print a failing test of test/shell/a_test.dart by its whole path, as flutter test does, and fail, '
        'and whose rerun notes the files it\'s given, '
        'and S80 passed, writing app/a.txt,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('app');
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      app:
        paths: [app/]
        tests: 'mkdir -p app && cd app && echo "00:03 +0 -1: \$PWD/test/shell/a_test.dart: Given a, then it holds. [E]"; exit 1'
        rerun: 'cd app && printf "%s\\n" "\$@" > $scripts/given'
''',
              writes: {'app/a.txt': 'S80\n'},
            );
          });

          group('when you land S80,', () {
            late String landed;
            late String given;
            late UnitLand land;

            setUpAll(() async {
              await team.land();
              landed = await team.landed();
              land = await team.theLand();
              given = await _textOf('$scripts/given');
            });

            test(
              'then its rerun is given the file by its whole path, as its tests named it (S469).',
              () {
                expect(given, '${land.worktree}/app/test/shell/a_test.dart\n');
              },
            );

            test('then main holds S80\'s commit (S469).', () {
              expect(landed, 'feat: Add S80');
            });

            test(
              'then its flake names its file from the repository\'s root (S469).',
              () {
                expect(
                  land.flakes!.single.file,
                  'app/test/shell/a_test.dart',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose tests fail as test/a_test.dart, and whose rerun waits at a gate, passing once the gate says long, '
        'and S80 passed, writing notes/notes.txt, its land rerunning, its rerun waiting at the gate,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await gatedFolder();
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        tests: 'echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"; exit 1'
        rerun: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
            await team.startLand();
            await untilChecking(scripts);
          });

          group('when you move S80 first,', () {
            late String? refused;

            setUpAll(() async {
              refused = await _refusal(
                team.world.units.move(
                  team.coordinator.token,
                  'S80',
                  first: true,
                ),
              );
            });

            test(
              'then the move is refused, as a land rerunning is checking (S469).',
              () {
                expect(
                  refused,
                  'S80 lands now: only a land that waits its turn moves',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose tests fail as test/a_test.dart, and whose rerun waits at a gate, passing once the gate says long, '
        'and S80 passed, writing notes/notes.txt, its land rerunning, its rerun waiting at the gate,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await gatedFolder();
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        tests: 'echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"; exit 1'
        rerun: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
            await team.startLand();
            await untilChecking(scripts);
          });

          group(
            'when the server restarts while the rerun waits, and the gate then says long,',
            () {
              late String landed;
              late UnitLand land;
              late List<String> wakes;

              setUpAll(() async {
                await team.world.restart();
                await say(scripts, 'long');
                await team.world.units.lands;
                landed = await team.landed();
                land = await team.theLand();
                wakes = [
                  for (final wake in await team.world.wakesOf(team.coordinator))
                    if (wake.startsWith('flake in the land of S80')) wake,
                ];
              });

              test(
                'then the rerun goes on across the restart, and main holds S80\'s commit (S469; S164).',
                () {
                  expect(landed, 'feat: Add S80');
                },
              );

              test(
                'then its flake is recorded once, and you are woken with it once (S469).',
                () {
                  expect(
                    (flakes: land.flakes!.length, wakes: wakes.length),
                    (flakes: 1, wakes: 1),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, and whose tests note each run in tested.txt, '
        'and S80 passed, writing notes/notes.txt, its land checking, its check waiting at the gate,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await gatedFolder();
            team = await _teamOf(
              sessionBuilder,
              parts:
                  '''
      notes:
        paths: [notes/]
        check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
        tests: 'echo ran >> $scripts/tested.txt'
''',
              writes: {'notes/notes.txt': 'S80\n'},
            );
            await team.startLand();
            await untilChecking(scripts);
          });

          group(
            'when your commit of notes/other.txt lands on main meanwhile, and the gate says long to each check,',
            () {
              late String landed;
              late List<String> tested;

              setUpAll(() async {
                await File(
                  '${team.repository}/notes/other.txt',
                ).create(recursive: true);
                await team.world.git(team.repository, [
                  'add',
                  'notes/other.txt',
                ]);
                await team.world.git(team.repository, [
                  '-c',
                  'user.name=Test',
                  '-c',
                  'user.email=test@example.com',
                  'commit',
                  '-q',
                  '-m',
                  'Other',
                ]);
                await sayToEach(scripts, 'long', checks: 2);
                await team.world.units.lands;
                landed = await team.landed();
                tested = await File('$scripts/tested.txt').readAsLines();
              });

              test(
                'then S80 checks notes again on the new tip, its tests with its check, and lands after your commit (S469; S280).',
                () {
                  expect(
                    (landed: landed, tested: tested.length),
                    (landed: 'Other\nfeat: Add S80', tested: 2),
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team of [quietTeam] whose project app lands on main, with its check
/// [check], when given, and its parts [parts], lines of YAML under
/// `parts:`; with [base] committed on main; and S80 passed, its patch
/// writing [writes] (mechanics only).
Future<_Team> _teamOf(
  TestSessionBuilder sessionBuilder, {
  String? check,
  required String parts,
  Map<String, String> base = const {},
  required Map<String, String> writes,
}) async {
  final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
  final coordinator = await world.coordinator();
  final implementer = await world.member(
    coordinator,
    'implementer',
    name: 'server-implementer',
  );
  final reviewer = await world.member(
    coordinator,
    'reviewer',
    name: 'server-reviewer',
  );
  await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
${check == null ? '' : "    check: '$check'\n"}    parts:
$parts''');
  final repository = world.repositoryOf(coordinator);
  if (base.isNotEmpty) {
    for (final MapEntry(key: path, value: text) in base.entries) {
      await File('$repository/$path').create(recursive: true);
      await File('$repository/$path').writeAsString(text);
    }
    await world.git(repository, ['add', '-A']);
    await world.git(repository, [
      '-c',
      'user.name=Test',
      '-c',
      'user.email=test@example.com',
      'commit',
      '-q',
      '-m',
      'Base',
    ]);
  }
  await world.passedWith(
    coordinator,
    implementer,
    reviewer,
    'S80',
    await world.patchWriting(coordinator, writes),
  );
  return _Team(
    world: world,
    coordinator: coordinator,
    implementer: implementer,
    repository: repository,
    before: await world.git(repository, ['rev-parse', 'main']),
  );
}

/// A team [_teamOf] made (mechanics only).
final class _Team {
  _Team({
    required this.world,
    required this.coordinator,
    required this.implementer,
    required this.repository,
    required this.before,
  });

  final UnitWorld world;
  final Teammate coordinator;
  final Teammate implementer;
  final String repository;

  /// Main's tip before S80 landed.
  final String before;

  /// Calls S80's land, as `feat: Add S80`.
  Future<void> startLand() => world.units.land(coordinator.token, [
    'S80',
  ], message: 'feat: Add S80');

  /// Lands S80, and waits for its land to end.
  Future<void> land() async {
    await startLand();
    await world.units.lands;
  }

  /// The subjects main holds since [before], oldest first.
  Future<String> landed() => world.git(repository, [
    'log',
    '--reverse',
    '--format=%s',
    '$before..main',
  ]);

  /// The coordinator's one land.
  Future<UnitLand> theLand() async => (await world.landsOf(coordinator)).single;

  /// The lines of the last wake the coordinator is owed that starts with
  /// [start], told or not; none for none.
  Future<List<String>> wakeOf(String start) async =>
      (await world.wakesOf(
        coordinator,
      )).where((wake) => wake.startsWith(start)).lastOrNull?.split('\n') ??
      const [];
}

/// A part's first run, without times or counts that vary between runs.
Future<List<String>> _logLinesOf(List<LandFlake> flakes, String part) async {
  final flake = flakes.where((flake) => flake.partName == part).firstOrNull;
  if (flake == null) return const [];
  return (await File(flake.log).readAsLines()).map(_withoutCounts).toList();
}

/// This server's own packages ([ownPubCache]), which a fixture's land fetches
/// from, as the land's runner starts with a home of its own (mechanics only).
late final String _pubCache;

/// The command that fetches a scratch package's packages in its folder, and
/// gives it `dart test`'s program as this server has it built
/// ([builtProgram]), which its first run would build again (mechanics only).
final String _fetch = [
  'dart pub get --offline > /dev/null',
  if (builtProgram('test') case final built?)
    'mkdir -p .dart_tool/pub/bin && cp -R $built .dart_tool/pub/bin/',
].join(' && ');

/// The command that runs this server's tool/test_batches.dart, compiled
/// once for this file's lands, which run it four times (mechanics only).
Future<String> _compiledBatches() async {
  final here = Directory.current.path;
  final packages = '$here/.dart_tool/package_config.json';
  final program = await kernelProgram(
    '$here/tool/test_batches.dart',
    packages: packages,
    folder: await scratchFolder('batches'),
  );
  return 'dart --packages=$packages $program';
}

/// Writes the script [body] into [folder]'s file [name], and gives its
/// path (mechanics only).
String _script(String folder, String name, String body) {
  final path = '$folder/$name.sh';
  File(path).writeAsStringSync(body);
  return path;
}

/// The text of the file at [path]; none for none (mechanics only).
Future<String> _textOf(String path) async {
  final file = File(path);
  return await file.exists() ? file.readAsString() : '';
}

/// [line], a failing test's line of dart test's expanded reporter,
/// without its time and its counts, which change from run to run.
String _withoutCounts(String line) =>
    line.replaceFirst(RegExp(r'^(\d+:\d+ )?\+\d+( ~\d+)?( -\d+)?: '), '');

/// Tests that print a failing test in test/a_test.dart and one in
/// test/b_test.dart, each with its expectation, then dart test's last
/// line, and fail with exit 1.
const _failingAB = '''
echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"
echo "  Expected: a"
echo "00:01 +0 -2: test/b_test.dart: Given b, then it holds. [E]"
echo "  Expected: b"
echo "00:02 +0 -2: Some tests failed."
exit 1
''';

/// The name of [_markTest]'s test.
const _markTestName =
    'Given the scratch folder, when its mark is looked for, then it\'s there.';

/// A test file whose test fails, saying "no mark yet", while [scripts]
/// holds no file `mark`, which it leaves there, and passes once it does.
String _markTest(String scripts) =>
    '''
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test("$_markTestName", () {
    final mark = File('$scripts/mark');
    final there = mark.existsSync();
    mark.createSync();
    expect(there, isTrue, reason: 'no mark yet');
  });
}
''';

/// A test file whose test passes.
const _passingTest = '''
import 'package:test/test.dart';

void main() {
  test('Given nothing, then it passes.', () {});
}
''';

/// A fixture test that notes each time it runs in [path].
String _countsRuns(String path) =>
    '''
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('Given a test has started, when it records its run, then it completes.', () {
    File('$path').writeAsStringSync('ran\\n', mode: FileMode.append);
  });
}
''';

/// The name of [_notesItsRun]'s test.
const _notesItsRunName = 'Given a test, when it runs, then it notes its run.';

/// A test file whose test notes [letter] in [scripts]' file order as it
/// runs, then passes, unless it [fails]: `mark`, while [scripts] holds no
/// file `mark`, which it leaves there, saying "no mark yet"; `always`,
/// saying "broken".
String _notesItsRun(String scripts, String letter, {String fails = 'never'}) =>
    '''
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('$_notesItsRunName', () {
    File('$scripts/order').writeAsStringSync('$letter\\n', mode: FileMode.append);
    final mark = File('$scripts/mark');
    final there = mark.existsSync();
    mark.createSync();
    expect(
      switch ('$fails') { 'mark' => there, 'always' => false, _ => true },
      isTrue,
      reason: '$fails' == 'always' ? 'broken' : 'no mark yet',
    );
  });
}
''';

/// A scratch package's pubspec, on this server's own version of `test`, so
/// [_fetch] can give it that program as this server has it built.
final _fixturePubspec =
    '''
name: fixture
environment:
  sdk: ^3.8.0
dev_dependencies:
  test: ${lockedVersion('test')}
''';

/// A test file whose test adds to test/shared.dart's static.
const _addsToShared = '''
import 'package:test/test.dart';

import 'shared.dart';

void main() {
  test('Given the static, when a is added, then it holds a.', () {
    shared.add('a');
    expect(shared, ['a']);
  });
}
''';

/// The name of [_readsShared]'s test.
const _readsSharedName = 'Given the static, when it is read, then it is empty.';

/// A test file whose test fails unless test/shared.dart's static is empty.
const _readsShared =
    '''
import 'package:test/test.dart';

import 'shared.dart';

void main() {
  test('$_readsSharedName', () {
    expect(shared, isEmpty);
  });
}
''';

/// What [call] was refused with, as its message; null when it wasn't.
Future<String?> _refusal(Future<String> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}
