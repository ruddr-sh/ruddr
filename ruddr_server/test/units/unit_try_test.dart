@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/ci_deal.dart' show flakeFolder;
import 'package:ruddr_server/src/units/dealt_here.dart' show readHere;
import 'package:ruddr_server/src/units/try_deal.dart' show tryAskedIn, tryDeal;
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/ci_repository.dart';
import 'support/try_team.dart';

/// `ruddr unit try` (S679; team/p33 A): a member's tests run on GitHub's
/// machines, from its folder as it is, before its unit is done. Its change
/// goes as a branch of its own, once the repository's push hook let it,
/// what it came to is typed into its chat, with its report fetched into its
/// folder, and the branch goes, whatever the run came to.
void main() {
  withServerpod(
    'A member\'s tests on GitHub\'s machines',
    (sessionBuilder, _) {
      group(
        'Given a project whose tries run by try.yml, '
        'and its server-implementer\'s folder at main\'s tip, with test/a_test.dart changed, a new test/new_test.dart git was told of and a notes/draft.txt it wasn\'t,',
        () {
          late TryTeam team;
          late String folder;

          setUpAll(() async {
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
            );
            folder = await team.folder(
              'lands',
              files: {
                'test/a_test.dart': 'a, changed\n',
                'test/new_test.dart': 'new\n',
                'notes/draft.txt': 'a draft\n',
              },
              told: ['test/new_test.dart'],
            );
          });

          group('when it asks for a try of its test folder,', () {
            late String before;
            late String printed;
            late String branch;

            setUpAll(() async {
              before = await team.world.git(folder, ['status', '--porcelain']);
              printed = await team.world.tries.ask(
                team.implementer.token,
                folder,
                ['test/'],
              );
              branch = 'try/server-implementer-${numberIn(printed)}';
            });

            test(
              'then it\'s told its number, how many machines it takes, its runs\' page and that it\'s woken at its end, with the file left out.',
              () {
                expect(
                  printed,
                  'try ${numberIn(printed)} · on GitHub · takes 4 machines · wakes you once it '
                  'ends · https://github.com/owner/app/actions?query='
                  'branch%3Atry%2Fserver-implementer-${numberIn(printed)}\n'
                  'left out, as git doesn\'t track them: notes/draft.txt · '
                  'git add -N takes one in',
                );
              },
            );

            test(
              'then GitHub holds a branch of its own, one commit over main that names what to run.',
              () async {
                final log = await team.world.git(team.lands.remote, [
                  'log',
                  '--format=%B',
                  'main..$branch',
                ]);
                expect(
                  log.trim(),
                  'try: server-implementer-${numberIn(printed)}\n\n'
                  'machines 4\n'
                  'test',
                );
              },
            );

            test(
              'then that commit holds the change and the new file, and not the draft.',
              () async {
                final changed = await team.world.git(team.lands.remote, [
                  'diff',
                  '--name-status',
                  'main',
                  branch,
                ]);
                expect(
                  changed.trim(),
                  'M\ttest/a_test.dart\nA\ttest/new_test.dart',
                );
              },
            );

            test('then it\'s among the wakes it waits for.', () async {
              expect(
                await team.world.wakes.list(team.implementer.token),
                endsWith(' · wakes you once try ${numberIn(printed)} ends'),
              );
            });

            test('then the folder stands as it did, nothing staged.', () async {
              expect(
                await team.world.git(folder, ['status', '--porcelain']),
                before,
              );
            });
          });
        },
      );

      group(
        'Given a project whose tries run by try.yml, '
        'and S80, which changes test/a_test.dart and adds lib/rail.dart and test/rail_test.dart, in review, in a worktree its server-reviewer wrote a test/probe_test.dart in,',
        () {
          late TryTeam team;
          late String folder;

          setUpAll(() async {
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
            );
            folder = await team.inReview('S80', {
              'test/a_test.dart': 'a, changed\n',
              'lib/rail.dart': 'a rail\n',
              'test/rail_test.dart': 'its test\n',
            });
            await team.write(folder, {'test/probe_test.dart': 'a probe\n'});
          });

          group('when it asks for a try of test/rail_test.dart there,', () {
            late String before;
            late String printed;

            setUpAll(() async {
              before = await team.world.git(folder, ['status', '--porcelain']);
              printed = await team.world.tries.ask(
                team.reviewer.token,
                folder,
                ['test/rail_test.dart'],
              );
            });

            test(
              'then GitHub\'s commit holds S80\'s whole change, its new files among it, and not the probe.',
              () async {
                final changed = await team.world.git(team.lands.remote, [
                  'diff',
                  '--name-status',
                  'main',
                  'try/server-reviewer-${numberIn(printed)}',
                ]);
                expect(
                  changed.trim(),
                  'A\tlib/rail.dart\n'
                  'M\ttest/a_test.dart\n'
                  'A\ttest/rail_test.dart',
                );
              },
            );

            test('then it\'s told the probe alone is left out.', () {
              expect(
                printed.split('\n').last,
                'left out, as git doesn\'t track them: test/probe_test.dart · '
                'git add -N takes one in',
              );
            });

            test(
              'then the worktree stands as it did, nothing staged.',
              () async {
                expect(
                  await team.world.git(folder, ['status', '--porcelain']),
                  before,
                );
              },
            );
          });
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run ended with its 214 tests passed and a capture of one,',
        () {
          late TryTeam team;
          late String folder;
          late int number;

          setUpAll(() async {
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
            );
            folder = await team.folder('lands');
            number = numberIn(
              await team.world.tries.ask(team.implementer.token, folder, [
                'test/a_test.dart',
              ]),
            );
            await team.runs(
              'try/server-implementer-$number',
              run: '71',
              jobs: {'deal': 'pass', 'app 1': 'running'},
            );
            await team.ends(
              '71',
              report: {
                'result.json': passedWith(tests: 214),
                'machines/app-1/captures/rail.png': 'a picture',
              },
            );
          });

          group('when a minute passes,', () {
            late List<String> told;

            setUpAll(() async {
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test(
              'then server-implementer is woken once, told they passed, how many, and where its report is.',
              () {
                expect(told, [
                  matches(
                    '^wake w\\d+ · try $number passed · 214 tests · its '
                    'report is in .ruddr/scratch/tries/$number\$',
                  ),
                ]);
              },
            );

            test('then the capture is in its folder, in that report.', () {
              expect(
                File(
                  '$folder/.ruddr/scratch/tries/$number/machines/app-1/'
                  'captures/rail.png',
                ).readAsStringSync(),
                'a picture',
              );
            });

            test('then the folder\'s status shows nothing of it.', () async {
              expect(
                await team.world.git(folder, ['status', '--porcelain']),
                isEmpty,
              );
            });

            test('then its branch is gone from GitHub.', () async {
              expect(await team.branches(), isEmpty);
            });
          });
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its run ended with 1 of its 30 tests failed, "Given a rail, then it shows.", which found no rail,',
        () {
          late TryTeam team;
          late int number;

          setUpAll(() async {
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
            );
            number = numberIn(
              await team.world.tries.ask(
                team.implementer.token,
                await team.folder('lands'),
                ['test/a_test.dart'],
              ),
            );
            await team.runs(
              'try/server-implementer-$number',
              run: '72',
              jobs: {'deal': 'pass', 'app 1': 'running'},
            );
            await team.ends(
              '72',
              report: {
                'result.json': jsonEncode({
                  'passed': false,
                  'tests': 30,
                  'failed': [
                    {
                      'file': 'test/a_test.dart',
                      'name': 'Given a rail, then it shows.',
                      'words': 'Expected: exactly one rail\n  Actual: none',
                    },
                  ],
                  'unfinished': const <Object?>[],
                  'outside': const <Object?>[],
                }),
              },
            );
          });

          group('when a minute passes,', () {
            late List<String> told;

            setUpAll(() async {
              await team.aMinutePasses();
              told = await team.told(team.implementer);
            });

            test(
              'then server-implementer is woken with that test and its own lines.',
              () {
                expect(told, [
                  matches(
                    '^wake w\\d+ · try $number failed · 1 of 30 tests · its '
                    'report is in .ruddr/scratch/tries/$number\n'
                    'test/a_test.dart · Given a rail, then it shows.\n'
                    '  Expected: exactly one rail\n'
                    '    Actual: none\$',
                  ),
                ]);
              },
            );

            test('then its branch is gone from GitHub.', () async {
              expect(await team.branches(), isEmpty);
            });
          });
        },
      );

      group(
        'Given a project whose push hook refuses "the harbour\'s name", '
        'and server-implementer\'s test/a_test.dart holding it,',
        () {
          late TryTeam team;
          late String folder;

          setUpAll(() async {
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
            );
            team.refuses('the harbour.s name');
            folder = await team.folder(
              'lands',
              files: {'test/a_test.dart': 'the harbour\'s name\n'},
            );
          });

          group('when it asks for a try of that test,', () {
            late Object? refused;

            setUpAll(() async {
              refused = await _refusalOf(
                team.world.tries.ask(team.implementer.token, folder, [
                  'test/a_test.dart',
                ]),
              );
            });

            test('then it\'s refused with the hook\'s words.', () {
              expect(
                refused,
                matches(
                  r'^nothing was pushed: pre-push: refused: '
                  r'refs/heads/try/server-implementer-\d+ holds a private '
                  r'word$',
                ),
              );
            });

            test('then GitHub took no push.', () {
              expect(File('${team.lands.remote}/received').existsSync(), false);
            });

            test('then nothing of it is kept, nor a wake.', () async {
              expect(
                [
                  ...await team.rows(),
                  await team.world.wakes.list(team.implementer.token),
                ],
                ['no wakes asked'],
              );
            });
          });
        },
      );

      group(
        'Given a project whose repository on GitHub takes no new branch,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
            );
            team.gitHubRefuses('no new branches');
          });

          group('when server-implementer asks for a try,', () {
            late String? refused;

            setUpAll(() async {
              refused = await _refusalOf(
                team.world.tries.ask(
                  team.implementer.token,
                  await team.folder('lands'),
                  ['test/a_test.dart'],
                ),
              );
            });

            test(
              'then it\'s refused in one sentence, with GitHub\'s words (S807).',
              () {
                expect(
                  refused,
                  'nothing was pushed: GitHub refused it (no new branches)',
                );
              },
            );

            test('then nothing of it is kept, nor a wake.', () async {
              expect(
                [
                  ...await team.rows(),
                  await team.world.wakes.list(team.implementer.token),
                ],
                ['no wakes asked'],
              );
            });
          });
        },
      );

      group(
        'Given a folder that holds the report of a try that ended 4 days ago, '
        'and a try from it whose run ended with its 3 tests passed,',
        () {
          late TryTeam team;
          late String folder;
          late int number;

          setUpAll(() async {
            // A folder's files take the wall clock's time.
            final clock = DateTime.now().add(const Duration(days: 4));
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
              now: () => clock,
            );
            folder = await team.folder(
              'lands',
              files: {'.ruddr/scratch/tries/900/result.json': '{}'},
            );
            number = numberIn(
              await team.world.tries.ask(team.implementer.token, folder, [
                'test/a_test.dart',
              ]),
            );
            await team.runs(
              'try/server-implementer-$number',
              run: '73',
              jobs: {'deal': 'pass'},
            );
            await team.ends(
              '73',
              report: {'result.json': passedWith(tests: 3)},
            );
          });

          group('when a minute passes,', () {
            setUpAll(() => team.aMinutePasses());

            test('then the old report is gone, and the new one is there.', () {
              expect(
                [
                  for (final entry in Directory(
                    '$folder/.ruddr/scratch/tries',
                  ).listSync())
                    entry.path.split('/').last,
                ],
                ['$number'],
              );
            });
          });
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, '
        'and its folder as it was as it asked,',
        () {
          late TryTeam team;
          late String folder;
          late int number;

          setUpAll(() async {
            team = await TryTeam.start(
              sessionBuilder,
              tries: _byTryYml,
              committed: _main,
            );
            folder = await team.folder('lands');
            number = numberIn(
              await team.world.tries.ask(team.implementer.token, folder, [
                'test/a_test.dart',
              ]),
            );
          });

          group('when it asks for the same try again,', () {
            late String again;

            setUpAll(() async {
              again = await team.world.tries.ask(
                team.implementer.token,
                folder,
                ['test/a_test.dart'],
              );
            });

            test('then it\'s given the one under way.', () {
              expect(
                again,
                startsWith('try $number · asked for already · on GitHub · '),
              );
            });

            test('then GitHub took one push.', () {
              expect(team.pushesOf('try/server-implementer-$number'), ['made']);
            });

            test('then it waits for it once (S721).', () async {
              expect(
                await team.world.wakes.list(team.implementer.token),
                matches('^w\\d+ · wakes you once try $number ends\$'),
              );
            });
          });
        },
      );

      group('Given a project whose tries run by try.yml,', () {
        late TryTeam team;
        late String folder;

        setUpAll(() async {
          team = await TryTeam.start(
            sessionBuilder,
            tries: _byTryYml,
            committed: _main,
          );
          folder = await team.folder(
            'lands',
            files: {'test/new_test.dart': 'new\n'},
          );
        });

        test(
          'when a try names a new test git wasn\'t told of, '
          'then it\'s refused, with how to take it in.',
          () async {
            expect(
              await _refusalOf(
                team.world.tries.ask(team.implementer.token, folder, [
                  'test/new_test.dart',
                ]),
              ),
              'git doesn\'t track test/new_test.dart: git add -N '
              'test/new_test.dart takes it in',
            );
          },
        );

        test(
          'when a try names a file outside its folder, '
          'then it\'s refused.',
          () async {
            expect(
              await _refusalOf(
                team.world.tries.ask(team.implementer.token, '$folder/test', [
                  '../../other/test',
                ]),
              ),
              '../../other/test isn\'t a test file or a folder of tests in '
              '$folder',
            );
          },
        );

        test(
          'when a try is asked from a folder of another repository, '
          'then it\'s refused, to run there.',
          () async {
            final other = team.world.repositoryOf(
              await team.world.coordinator(),
            );

            expect(
              await _refusalOf(
                team.world.tries.ask(team.implementer.token, other, [
                  'notes.txt',
                ]),
              ),
              '$other isn\'t a folder of app\'s repository: run its tests '
              'here, under its guard',
            );
          },
        );
      });

      test(
        'Given a project whose settings name no tries, '
        'when its member asks for one, '
        'then it\'s refused, to run its tests here.',
        () async {
          final team = await TryTeam.start(
            sessionBuilder,
            tries: 'prs: false',
            committed: _main,
          );

          expect(
            await _refusalOf(
              team.world.tries.ask(
                team.implementer.token,
                await team.folder('lands'),
                ['test/a_test.dart'],
              ),
            ),
            'project app names no workflow that runs your team\'s tests on '
            'GitHub: run them here, under its guard',
          );
        },
      );

      test(
        'Given a member\'s folder at a commit with no try.yml, '
        'when it asks for a try, '
        'then it\'s refused, to bring its folder to main\'s tip.',
        () async {
          final team = await TryTeam.start(
            sessionBuilder,
            tries: _byTryYml,
            committed: const {'test/a_test.dart': 'a\n'},
          );

          expect(
            await _refusalOf(
              team.world.tries.ask(
                team.implementer.token,
                await team.folder('lands'),
                ['test/a_test.dart'],
              ),
            ),
            'your folder has no .github/workflows/try.yml, so GitHub would '
            'run nothing: bring it to main\'s tip',
          );
        },
      );

      test(
        'Given a repository whose job hc is set up with hc, and whose ruddr_server/test/pairing/both_test.dart has a test tagged hc and one with no tag, '
        'when its server-implementer asks for a try of that file alone, '
        'then its commit deals the file to a machine of the server part\'s and to one of hc\'s (S704).',
        () async {
          const both = 'ruddr_server/test/pairing/both_test.dart';
          final team = await TryTeam.start(
            sessionBuilder,
            tries: _byTryYml,
            committed: {..._main, both: startsACoreToo},
          );
          final repository = await repositoryOfTwoParts(
            serverNeeds: 'grok',
            appNeeds: 'chromium',
            hcNeeds: 'hc shells',
            files: ['ruddr_server/test/chats/a_test.dart'],
            written: {
              'ruddr_server/dart_test.yaml':
                  'tags:\n  hc:\n    skip: starts a core\n',
              both: startsACoreToo,
            },
          );

          final message = await _messageOf(team, [both]);
          final (:jobs, :left) = tryDeal(
            repository,
            tryAskedIn(message),
            read: readHere,
          );

          expect(
            [
              {for (final job in jobs) flakeFolder(job): job.runs},
              left,
            ],
            [
              {
                'server-1': ['files:test/pairing/both_test.dart'],
                'hc-1': ['files:test/pairing/both_test.dart'],
              },
              <String, String>{},
            ],
          );
        },
      );

      test(
        'Given a repository with a test file of each of the five parts its tests are run by, '
        'when its server-implementer asks for a try of the five, '
        'then it may take six machines, one a part and one for the server\'s that start hc\'s core (S704).',
        () async {
          const files = [
            'ruddr_server/test/chats/a_test.dart',
            'ruddr_server/test/units/a_test.dart',
            'ruddr_flutter/test/shell/a_test.dart',
            'ruddr_client/test/a_test.dart',
            'tool/test/a_test.dart',
          ];
          final team = await TryTeam.start(
            sessionBuilder,
            tries: _byTryYml,
            committed: {..._main, for (final file in files) file: 'a\n'},
          );

          final (:machines, :paths) = tryAskedIn(
            await _messageOf(team, files),
          );

          expect([machines, paths], [6, files]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The setting of a project whose tries run by `try.yml`.
const _byTryYml = 'tries: { workflow: try.yml, machines: 20 }';

/// What main holds, as a project whose tries run by `try.yml`.
const _main = {
  '.github/workflows/try.yml': 'name: Try\n',
  'test/a_test.dart': 'a\n',
  'test/b_test.dart': 'b\n',
};

/// The message of the commit by which [team]'s server-implementer asks
/// GitHub for a try of [paths], from a folder at main.
Future<String> _messageOf(TryTeam team, List<String> paths) async {
  final printed = await team.world.tries.ask(
    team.implementer.token,
    await team.folder('lands'),
    paths,
  );
  return team.world.git(team.lands.remote, [
    'log',
    '-1',
    '--format=%B',
    'try/server-implementer-${numberIn(printed)}',
  ]);
}

/// The words [asking] is refused with; null for one that isn't.
Future<String?> _refusalOf(Future<String> asking) async {
  try {
    await asking;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}
