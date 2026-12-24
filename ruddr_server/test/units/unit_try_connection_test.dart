@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/try_team.dart';

/// What a try of a member's tests on GitHub makes of a lost connection, a
/// server started again and a run that tells nothing (S679): each step that
/// fails is taken again a minute later, its run is asked for once, its
/// member is told once, and its branch goes however it ends.
void main() {
  withServerpod(
    'A try of a member\'s tests that meets trouble',
    (sessionBuilder, _) {
      group(
        'Given server-implementer\'s folder, and no connection to GitHub,',
        () {
          late TryTeam team;
          late String folder;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            folder = await team.folder('lands');
            await team.offline();
          });

          group(
            'when it asks for a try, a minute passes, the connection comes back and another passes,',
            () {
              late String printed;
              late String branch;
              late List<String> pushedBefore;

              setUpAll(() async {
                printed = await team.world.tries.ask(
                  team.implementer.token,
                  folder,
                  ['test/a_test.dart'],
                );
                branch = 'try/server-implementer-${numberIn(printed)}';
                await team.aMinutePasses();
                pushedBefore = team.pushesOf(branch);
                await team.online();
                await team.aMinutePasses();
              });

              test('then its call said it waits for GitHub.', () {
                expect(
                  printed,
                  contains(' · waits for GitHub, tried again each minute: '),
                );
              });

              test('then it was pushed once, as the connection was back.', () {
                expect(
                  [pushedBefore, team.pushesOf(branch)],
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

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run ended with its 3 tests passed, and the connection lost before anything of it was read,',
        () {
          late TryTeam team;
          late String branch;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            branch = await _passed(team, run: '81');
            await team.offline();
          });

          group(
            'when a minute passes, the connection comes back and two more pass,',
            () {
              late int toldBefore;
              late List<String> told;

              setUpAll(() async {
                await team.aMinutePasses();
                toldBefore = team.world.watchesOf(team.implementer).length;
                await team.online();
                await team.aMinutePasses();
                await team.aMinutePasses();
                told = await team.told(team.implementer);
              });

              test('then its member is told once, as it was back.', () {
                expect(
                  [toldBefore, told],
                  [
                    0,
                    [contains(' passed · 3 tests · ')],
                  ],
                );
              });

              test(
                'then its run was asked for once, and its branch is gone.',
                () {
                  expect(team.pushesOf(branch), ['made', 'gone']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run ended with its 3 tests passed, and the next read of its report failing,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            await _passed(team, run: '82');
            await team.gh.artifactsFailOnce();
          });

          group('when two minutes pass,', () {
            late int toldBefore;
            late List<String> told;

            setUpAll(() async {
              await team.aMinutePasses();
              toldBefore = team.world.watchesOf(team.implementer).length;
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test('then its member is told once, as the second did.', () {
              expect(
                [toldBefore, told],
                [
                  0,
                  [contains(' passed · 3 tests · ')],
                ],
              );
            });
          });
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run ended with its 3 tests passed, and git\'s connection lost, not gh\'s,',
        () {
          late TryTeam team;
          late String branch;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            branch = await _passed(team, run: '83');
            await team.offline(gh: false);
          });

          group(
            'when a minute passes, the connection comes back and another passes,',
            () {
              late List<String> branchesBefore;
              late List<String> told;

              setUpAll(() async {
                await team.aMinutePasses();
                branchesBefore = await team.branches();
                await team.online();
                await team.aMinutePasses();
                told = await team.told(team.implementer);
              });

              test('then its branch goes as it\'s back.', () async {
                expect(
                  [branchesBefore, await team.branches()],
                  [
                    [branch],
                    isEmpty,
                  ],
                );
              });

              test('then its member is told once.', () {
                expect(told, hasLength(1));
              });
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, its run under way,',
        () {
          late TryTeam team;
          late String branch;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            branch = await _asked(team);
            await team.runs(
              branch,
              run: '84',
              jobs: {'deal': 'pass', 'app 1': 'running'},
            );
            await team.aMinutePasses();
          });

          group(
            'when the server starts again, its run ends with its 3 tests passed and a minute passes,',
            () {
              late List<String> told;

              setUpAll(() async {
                await team.world.restart(
                  whileDown: () => team.ends(
                    '84',
                    report: {'result.json': passedWith(tests: 3)},
                  ),
                );
                await team.aMinutePasses();
                told = await team.told(team.implementer);
              });

              test('then its member is told once.', () {
                expect(told, [contains(' passed · 3 tests · ')]);
              });

              test(
                'then its run was asked for once, and its branch is gone.',
                () {
                  expect(team.pushesOf(branch), ['made', 'gone']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run ended as it could deal no test: "no part runs a test in notes",',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            await team.runs(
              await _asked(team),
              run: '85',
              jobs: {'deal': 'pass', 'app 1': 'skipping'},
            );
            await team.ends(
              '85',
              report: {'refused.txt': 'no part runs a test in notes\n'},
            );
          });

          group('when a minute passes,', () {
            late List<String> told;

            setUpAll(() async {
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test('then its member is told that it ran nothing, and why.', () {
              expect(told, [
                endsWith(' ran nothing: no part runs a test in notes'),
              ]);
            });

            test('then its branch is gone.', () async {
              expect(await team.branches(), isEmpty);
            });
          });
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run 86 cancelled by GitHub, with no report,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            await team.runs(
              await _asked(team),
              run: '86',
              jobs: {'deal': 'cancel'},
            );
          });

          group('when a minute passes,', () {
            late List<String> told;

            setUpAll(() async {
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test('then its member is told so, with its run\'s page.', () {
              expect(told, [
                endsWith(
                  ' ended with no report, its run cancelled · '
                  'https://github.com/owner/app/actions/runs/86',
                ),
              ]);
            });

            test('then its branch is gone.', () async {
              expect(await team.branches(), isEmpty);
            });
          });
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run 86 ended green with no report, as its last job failed at "What it came to", with no log to read,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder);
            await team.runs(
              await _asked(team),
              run: '86',
              jobs: {'deal': 'pass', 'app 1': 'pass', 'result': 'fail'},
              conclusion: 'success',
              failedSteps: {'result': 'What it came to'},
            );
          });

          group('when a minute passes,', () {
            late List<String> told;

            setUpAll(() async {
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test(
              'then its member is told so, with its run\'s page and that step (S694).',
              () {
                expect(told, [
                  endsWith(
                    ' ended with no report, its run green all the same · '
                    'https://github.com/owner/app/actions/runs/86\n'
                    'result: it failed at What it came to',
                  ),
                ]);
              },
            );

            test('then its branch is gone.', () async {
              expect(await team.branches(), isEmpty);
            });
          });
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and GitHub listing no run of it,',
        () {
          late TryTeam team;
          late DateTime clock;

          setUpAll(() async {
            clock = DateTime.now();
            team = await _team(sessionBuilder, now: () => clock);
            await _asked(team);
          });

          group('when 9 minutes pass, then 2 more,', () {
            late int toldBefore;
            late List<String> told;

            setUpAll(() async {
              clock = clock.add(const Duration(minutes: 9));
              await team.aMinutePasses();
              toldBefore = team.world.watchesOf(team.implementer).length;
              clock = clock.add(const Duration(minutes: 2));
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test(
              'then its member is told, once 10 passed, that it never started.',
              () {
                expect(
                  [toldBefore, told],
                  [
                    0,
                    [contains(' never started: GitHub has no run of it ')],
                  ],
                );
              },
            );

            test('then its branch is gone.', () async {
              expect(await team.branches(), isEmpty);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team whose tries run by `try.yml`, which main holds, with a test.
Future<TryTeam> _team(
  TestSessionBuilder sessionBuilder, {
  DateTime Function()? now,
}) => TryTeam.start(
  sessionBuilder,
  tries: 'tries: { workflow: try.yml, machines: 20 }',
  committed: const {
    '.github/workflows/try.yml': 'name: Try\n',
    'test/a_test.dart': 'a\n',
  },
  now: now,
);

/// server-implementer's try of `test/a_test.dart` from a folder at main,
/// pushed; returns its branch.
Future<String> _asked(TryTeam team) async {
  final printed = await team.world.tries.ask(
    team.implementer.token,
    await team.folder('lands'),
    ['test/a_test.dart'],
  );
  return 'try/server-implementer-${numberIn(printed)}';
}

/// [_asked]'s try, whose run [run] ended with its 3 tests passed; returns
/// its branch.
Future<String> _passed(TryTeam team, {required String run}) async {
  final branch = await _asked(team);
  await team.runs(branch, run: run, jobs: {'deal': 'pass'});
  await team.ends(run, report: {'result.json': passedWith(tests: 3)});
  return branch;
}
