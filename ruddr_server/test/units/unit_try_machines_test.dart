@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/try_team.dart';

/// The machines the members' tries hold on GitHub (S679; team/p33 A): each
/// member's try is its own, beside the others', and a project's hold no more
/// between them than its settings say, so a land finds the rest free. One
/// that finds too few waits, and goes as those before it let theirs go.
void main() {
  withServerpod(
    'The machines the members\' tries hold',
    (sessionBuilder, _) {
      group(
        'Given a project whose tries hold 20 machines at most, '
        'and its server-implementer and its server-reviewer, each in a folder of its own,',
        () {
          late TryTeam team;
          late String theirs;
          late String reviewed;

          setUpAll(() async {
            team = await _team(sessionBuilder, machines: 20);
            theirs = await team.folder('lands');
            reviewed = await team.folder('review');
          });

          group(
            'when both ask for a try at once, the first\'s run passes its 3 tests and the second\'s its 4,',
            () {
              late List<List<String>> told;

              setUpAll(() async {
                final printed = await Future.wait([
                  team.world.tries.ask(team.implementer.token, theirs, [
                    'test/a_test.dart',
                  ]),
                  team.world.tries.ask(team.reviewer.token, reviewed, [
                    'test/a_test.dart',
                  ]),
                ]);
                final [first, second] = [
                  for (final each in printed) numberIn(each),
                ];
                await _passes(
                  team,
                  'try/server-implementer-$first',
                  run: '91',
                  tests: 3,
                );
                await _passes(
                  team,
                  'try/server-reviewer-$second',
                  run: '92',
                  tests: 4,
                );
                await team.aMinutePasses();
                told = [
                  await team.told(team.implementer),
                  await team.told(team.reviewer),
                ];
              });

              test('then each is told its own.', () {
                expect(told, [
                  [contains(' passed · 3 tests · ')],
                  [contains(' passed · 4 tests · ')],
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a project whose tries hold 2 machines at most, '
        'and two of a test each on GitHub, and S80, passed,',
        () {
          late TryTeam team;
          late String first;

          setUpAll(() async {
            team = await _team(
              sessionBuilder,
              machines: 2,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            first = await _asked(team, 'lands');
            await _asked(team, 'lands-2');
          });

          group('when a third try is asked for, and S80 is landed,', () {
            late String printed;
            late String third;
            late List<String> branches;

            setUpAll(() async {
              printed = await team.world.tries.ask(
                team.implementer.token,
                await team.folder('lands-3'),
                ['test/a_test.dart'],
              );
              third = 'try/server-implementer-${numberIn(printed)}';
              await team.lands.land('S80');
              branches = await team.branches();
            });

            test('then the third is told it waits for room.', () {
              expect(
                printed,
                contains(
                  ' · waits for room, the tries before it holding 2 machines · ',
                ),
              );
            });

            test(
              'then S80\'s branch is on GitHub for its pull request, and the third\'s isn\'t.',
              () {
                expect(
                  branches,
                  allOf(contains('unit/S80'), isNot(contains(third))),
                );
              },
            );

            group('and the first\'s run ended as a minute passes,', () {
              setUpAll(() async {
                await _passes(team, first, run: '93', tests: 3);
                await team.aMinutePasses();
              });

              test('then the third is pushed.', () {
                expect(team.pushesOf(third), ['made']);
              });
            });
          });
        },
      );

      group(
        'Given a project whose tries hold 3 machines at most, '
        'and one of three tests on GitHub, and one of two after it, which waits,',
        () {
          late TryTeam team;
          late String first;
          late String second;

          setUpAll(() async {
            team = await _team(sessionBuilder, machines: 3);
            first = await _asked(team, 'lands', paths: ['test']);
            second = await _asked(
              team,
              'lands-2',
              paths: ['test/a_test.dart', 'test/b_test.dart'],
            );
          });

          group(
            'when a minute passes with one job of the first\'s run left,',
            () {
              late List<String> before;

              setUpAll(() async {
                before = team.pushesOf(second);
                await team.runs(
                  first,
                  run: '94',
                  jobs: {'deal': 'pass', 'app 1': 'pass', 'app 2': 'running'},
                );
                await team.aMinutePasses();
              });

              test('then the second goes on the machines it let go.', () {
                expect(
                  [before, team.pushesOf(second)],
                  [
                    isEmpty,
                    ['made'],
                  ],
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team whose tries run by `try.yml`, [machines] at most, main holding it
/// and three tests, and [passed] passed.
Future<TryTeam> _team(
  TestSessionBuilder sessionBuilder, {
  required int machines,
  Map<String, Map<String, String>> passed = const {},
}) => TryTeam.start(
  sessionBuilder,
  tries: 'tries: { workflow: try.yml, machines: $machines }',
  committed: const {
    '.github/workflows/try.yml': 'name: Try\n',
    'test/a_test.dart': 'a\n',
    'test/b_test.dart': 'b\n',
    'test/c_test.dart': 'c\n',
  },
  passed: passed,
);

/// server-implementer's try of [paths] from a folder of its own at main,
/// [folder]; returns its branch.
Future<String> _asked(
  TryTeam team,
  String folder, {
  List<String> paths = const ['test/a_test.dart'],
}) async {
  final printed = await team.world.tries.ask(
    team.implementer.token,
    await team.folder(folder),
    paths,
  );
  return 'try/server-implementer-${numberIn(printed)}';
}

/// Has [branch]'s run, [run], end with its [tests] passed.
Future<void> _passes(
  TryTeam team,
  String branch, {
  required String run,
  required int tests,
}) async {
  await team.runs(branch, run: run, jobs: {'deal': 'pass'});
  await team.ends(run, report: {'result.json': passedWith(tests: tests)});
}
