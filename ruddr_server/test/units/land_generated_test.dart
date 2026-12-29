import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/generated_pool.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/land_pulls.dart';
import 'support/team_reviews.dart' show following, viewOf;

/// What a project's generator writes where two units meet in it (S759), as
/// its settings name the files and what writes them: a patch that conflicts
/// there alone has its sources merged, and the generator run over them, as
/// it's handed in, as its reviewer takes it and as it lands, whether main
/// moved under it, it stands over another or in a row; its line, its brief
/// and its land say so. A conflict in a source, or a generator that fails,
/// sends it back. Any generator, of any language: here a line of shell that
/// writes index.txt, the words in words/, one a line, and out/, a file for
/// each. Serverpod's own is land_generated_serverpod_test.dart's.
void main() {
  withServerpod(
    'Generated code made again',
    (sessionBuilder, _) {
      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard, '
        'and S80, adding cleat, landed, and S81\'s patch, adding dock, made before S80 landed,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: words,
              committed: ['bollard'],
              passed: {
                'S80': adds('cleat', to: ['bollard']),
              },
            );
            patch = await pool.world.patchWriting(
              pool.coordinator,
              adds('dock', to: ['bollard']),
            );
            await landed(pool, 'S80');
            await starts(pool, 'S81');
          });

          group('when S81 is handed in, and its review handed on,', () {
            late String handed;
            late List<String> line;
            late List<String> reviewed;
            late List<String> shownToYou;

            setUpAll(() async {
              handed = await pool.world.units.done(
                pool.implementer.token,
                'S81',
                patch,
                '',
              );
              await pool.world.endTurn(pool.implementer);
              line = await pool.world.lineIn(
                pool.reviewer,
                'unit S81 to review, round 1',
              );
              reviewed = await wordsIn(
                await pool.world.units.worktrees.pathOf(
                  pool.repository,
                  'S81',
                ),
              );
              final reviews = pool.world.decisions.reviews;
              final events = await following(
                pool.world,
                (await reviews.openForChat(pool.coordinator.chatId)).id!,
              );
              await until(
                () => viewOf(events).files.isNotEmpty,
                what: 'S81 in the team\'s review',
              );
              shownToYou = [for (final file in viewOf(events).files) file.path];
            });

            test('then its hand-in goes to server-reviewer.', () {
              expect(
                handed.split(' · ').take(2).toList(),
                ['S81', 'to server-reviewer, round 1'],
              );
            });

            test(
              'then its reviewer is told its generated code was made again.',
              () {
                expect(line, [
                  'unit S81 to review, round 1, from server-implementer '
                      '· its generated code made again · ruddr unit next',
                ]);
              },
            );

            test(
              'then its review worktree holds what the generator writes of the three words.',
              () {
                expect(reviewed, ['bollard', 'cleat', 'dock']);
              },
            );

            test(
              'then its team\'s review shows you its word, and index.txt no line of S80\'s taken away.',
              () {
                expect(shownToYou, ['S81/out/dock.txt', 'S81/words/dock.txt']);
              },
            );

            group('and S81 passes, and you land it,', () {
              late List<String> onMain;
              late String shown;
              late LandEntry entry;
              late TeamUnit unit;

              setUpAll(() async {
                await pool.world.units.pass(pool.reviewer.token, 'S81');
                await pool.world.endTurn(pool.reviewer);
                await landed(pool, 'S81');
                onMain = await wordsIn(await mainOf(pool));
                shown = await pool.world.units.show(
                  pool.coordinator.token,
                  'S81',
                );
                entry = (await pool.landOf('S81')).entries!.single;
                unit = await pool.world.unitOf(pool.coordinator, 'S81');
              });

              test(
                'then main holds what the generator writes of the three words.',
                () {
                  expect(onMain, ['bollard', 'cleat', 'dock']);
                },
              );

              test(
                'then S81 shows its generated code made again, and the patch its land applied, its pass\'s sha256 kept on its entry.',
                () {
                  expect(
                    [
                      [
                        for (final line in shown.split('\n'))
                          if (line.startsWith('its ')) line,
                      ],
                      entry.sha,
                    ],
                    [
                      [
                        'its generated code made again · its land applies '
                            '${entry.remade?.patch} · sha256 '
                            '${entry.remade?.sha}',
                      ],
                      unit.patchSha,
                    ],
                  );
                },
              );
            });
          });
        },
      );

      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard, '
        'and S80, adding cleat, passed and not landed, S82, adding buoy, landed since, and S81\'s patch, adding dock over S80\'s,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: words,
              committed: ['bollard'],
              passed: {
                'S82': adds('buoy', to: ['bollard']),
                'S80': adds('cleat', to: ['bollard']),
              },
            );
            patch = await pool.world.patchWriting(
              pool.coordinator,
              adds('dock', to: ['bollard', 'cleat']),
              over: adds('cleat', to: ['bollard']),
            );
            await landed(pool, 'S82');
            await starts(pool, 'S81', over: 'S80');
          });

          group('when S81 is handed in, and its review handed on,', () {
            late List<String> reviewed;

            setUpAll(() async {
              await pool.world.units.done(
                pool.implementer.token,
                'S81',
                patch,
                '',
              );
              await pool.world.endTurn(pool.implementer);
              await pool.world.lineIn(
                pool.reviewer,
                'unit S81 to review, round 1',
              );
              reviewed = await wordsIn(
                await pool.world.units.worktrees.pathOf(
                  pool.repository,
                  'S81',
                ),
              );
            });

            test(
              'then its review worktree holds what the generator writes of the four words.',
              () {
                expect(reviewed, ['bollard', 'buoy', 'cleat', 'dock']);
              },
            );
          });
        },
      );

      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard and cleat, '
        'and S80, adding dock, and S81, taking cleat away, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: words,
              committed: ['bollard', 'cleat'],
              passed: {
                'S80': adds('dock', to: ['bollard', 'cleat']),
              },
            );
            await pool.world.passedWith(
              pool.coordinator,
              pool.implementer,
              pool.reviewer,
              'S81',
              await pool.world.patchWriting(
                pool.coordinator,
                {'index.txt': 'bollard\n'},
                removing: {'words/cleat.txt', 'out/cleat.txt'},
              ),
            );
          });

          group('when S80 lands, then S81,', () {
            late List<String> onMain;

            setUpAll(() async {
              await landed(pool, 'S80');
              await landed(pool, 'S81');
              onMain = await wordsIn(await mainOf(pool));
            });

            test(
              'then main holds what the generator writes of bollard and dock, and nothing of cleat.',
              () {
                expect(onMain, ['bollard', 'dock']);
              },
            );
          });
        },
      );

      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard, its lands\' check waiting at a gate of its own, '
        'and S80, adding cleat, and S81, adding dock, passed, S80 landing, its check at its gate, and S81 queued behind it,',
        () {
          late LandPool pool;
          late GatedCheck checking;
          late String queued;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: words,
              check: (scripts) => ownGateCheck(scripts, 'words'),
              committed: ['bollard'],
              passed: {
                'S80': adds('cleat', to: ['bollard']),
                'S81': adds('dock', to: ['bollard']),
              },
            );
            await pool.land('S80');
            checking = (await untilGated(pool.scripts, 1)).single;
            queued = await pool.land('S81');
          });

          group('when S80\'s check passes, and then S81\'s,', () {
            late List<String> checked;
            late List<String> onMain;

            setUpAll(() async {
              await sayAt(checking, 'pass');
              final check = (await untilGated(pool.scripts, 2)).last;
              checked = await wordsIn(check.worktree);
              await sayAt(check, 'pass');
              await pool.untilLanded('S81');
              await pool.world.units.lands;
              onMain = await wordsIn(await mainOf(pool));
            });

            test('then S81 took its place in the queue.', () {
              expect(queued, contains('S81'));
            });

            test(
              'then S81\'s check was on what the generator writes of the three words.',
              () {
                expect(checked, ['bollard', 'cleat', 'dock']);
              },
            );

            test('then main holds the same.', () {
              expect(onMain, checked);
            });
          });
        },
      );

      group(
        'Given a team whose lands go by pull request, four at once, and whose generator writes index.txt and out/ from words/, holding bollard, '
        'and S80, adding cleat, S81, adding dock, and S82, adding ferry, passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) =>
                  '${generatorsOf(words)}'
                  '    push: [main]\n'
                  '    prs_at_once: 4\n'
                  '    parts:\n'
                  '      words: { paths: [words/, index.txt, out/], check: \'true\' }\n',
              committed: holding(['bollard']),
              passed: {
                'S80': adds('cleat', to: ['bollard']),
                'S81': adds('dock', to: ['bollard']),
                'S82': adds('ferry', to: ['bollard']),
              },
            );
          });

          group('when you land each, in that order,', () {
            late List<List<String>> checked;

            setUpAll(() async {
              checked = [];
              for (final name in ['S80', 'S81', 'S82']) {
                await lands.land(name);
                checked.add(
                  (await lands.pool.world.git(lands.remote, [
                    'show',
                    '${await lands.headOf('unit/$name')}:index.txt',
                  ])).split('\n'),
                );
              }
            });

            test(
              'then each one\'s first run is on what the generator writes of its word and those ahead of it.',
              () {
                expect(checked, [
                  ['bollard', 'cleat'],
                  ['bollard', 'cleat', 'dock'],
                  ['bollard', 'cleat', 'dock', 'ferry'],
                ]);
              },
            );

            group('and each one\'s CI passes, at each of its turns,', () {
              late List<String> commits;
              late List<String> onMain;

              setUpAll(() async {
                for (final name in ['S80', 'S81', 'S82']) {
                  await lands.gh.checksOn(await lands.headOf('unit/$name'), {
                    'words': 'pass',
                  });
                }
                await lands.aMinutePasses();
                for (final name in ['S81', 'S82']) {
                  await lands.gh.checksOn(await lands.headOf('unit/$name'), {
                    'words': 'pass',
                  });
                  await lands.aMinutePasses();
                }
                commits = await lands.pool.landed();
                onMain = await wordsIn(await mainOf(lands.pool));
              });

              test('then main holds the three, in their order.', () {
                expect(commits, [
                  'feat: Add S80',
                  'feat: Add S81',
                  'feat: Add S82',
                ]);
              });

              test(
                'then main holds what the generator writes of the four words.',
                () {
                  expect(onMain, ['bollard', 'cleat', 'dock', 'ferry']);
                },
              );
            });
          });
        },
      );

      group(
        'Given a team whose generator writes test/index.txt, the words in words/, holding bollard, '
        'and S80, adding cleat, landed, and S81, adding dock and its test, made before S80 landed, in review,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (_) =>
                  'projects:\n'
                  '  app:\n'
                  '    branch: main\n'
                  '    generators:\n'
                  '      words: { paths: [test/index.txt], run: cat words/*.txt > test/index.txt }\n',
              committed: {
                'words/bollard.txt': 'bollard\n',
                'test/index.txt': 'bollard\n',
              },
              passed: {
                'S80': {
                  'words/cleat.txt': 'cleat\n',
                  'test/index.txt': 'bollard\ncleat\n',
                },
              },
            );
            final patch = await pool.world.patchWriting(pool.coordinator, {
              'words/dock.txt': 'dock\n',
              'test/index.txt': 'bollard\ndock\n',
              'test/dock_test.dart': 'As its member wrote it\n',
            });
            await landed(pool, 'S80');
            await starts(pool, 'S81');
            await pool.world.units.done(
              pool.implementer.token,
              'S81',
              patch,
              '',
            );
            await pool.world.endTurn(pool.implementer);
            await pool.world.lineIn(
              pool.reviewer,
              'unit S81 to review, round 1',
            );
          });

          group(
            'when its reviewer passes it with a tests patch that holds test/index.txt as its worktree has it and test/dock_test.dart rewritten, and you land it,',
            () {
              late Map<String, String> onMain;

              setUpAll(() async {
                await pool.world.units.pass(
                  pool.reviewer.token,
                  'S81',
                  tests: await pool.world.patchWriting(pool.coordinator, {
                    'test/index.txt': 'bollard\ncleat\ndock\n',
                    'test/dock_test.dart': 'As its reviewer rewrote it\n',
                  }),
                );
                await pool.world.endTurn(pool.reviewer);
                await landed(pool, 'S81');
                onMain = await pool.onMain(['test']);
              });

              test(
                'then main holds the test as its reviewer rewrote it, and what the generator writes of the three words.',
                () {
                  expect(onMain, {
                    'test/dock_test.dart': 'As its reviewer rewrote it',
                    'test/index.txt': 'bollard\ncleat\ndock',
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard, '
        'and S80, spelling bollard BOLLARD in its source, landed, and S81\'s patch, spelling it Bollard there, made before S80 landed,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: words,
              committed: ['bollard'],
              passed: {'S80': _spells('BOLLARD')},
            );
            patch = await pool.world.patchWriting(
              pool.coordinator,
              _spells('Bollard'),
            );
            await landed(pool, 'S80');
            await starts(pool, 'S81');
          });

          test(
            'when S81 is handed in, '
            'then it\'s refused as it conflicts, naming its source.',
            () async {
              final refused = await _refusal(
                pool.world.units.done(pool.implementer.token, 'S81', patch, ''),
              );

              expect(
                refused,
                allOf(
                  contains(': conflicts in '),
                  contains('words/bollard.txt'),
                ),
              );
            },
          );
        },
      );

      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard, and fails where both cleat and dock are there, saying "cleat and dock share a berth", '
        'and S80, adding cleat, landed, S90, adding ferry, passed and not landed, and S81\'s patch, adding dock, each made before S80 landed,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: _failsWithBoth,
              committed: ['bollard'],
              passed: {
                'S80': adds('cleat', to: ['bollard']),
                'S90': adds('ferry', to: ['bollard']),
              },
            );
            patch = await pool.world.patchWriting(
              pool.coordinator,
              adds('dock', to: ['bollard']),
            );
            await landed(pool, 'S80');
            await starts(pool, 'S81');
          });

          group('when S81 is handed in,', () {
            late String? refused;
            late List<String> logged;

            setUpAll(() async {
              refused = await _refusal(
                pool.world.units.done(pool.implementer.token, 'S81', patch, ''),
              );
              logged = File(
                pool.world.units.files.logOf(pool.coordinator.chatId, 'S81'),
              ).readAsLinesSync();
            });

            test(
              'then it\'s refused with the generator\'s own words, and the log that keeps them whole.',
              () {
                expect(
                  refused,
                  endsWith(
                    ', and its generated code can\'t be made again here: '
                    'words: cleat and dock share a berth · its log '
                    '${pool.world.units.files.logOf(pool.coordinator.chatId, 'S81')}',
                  ),
                );
              },
            );

            test('then it isn\'t told that it applies over S90.', () {
              expect(refused, isNot(contains('it applies over')));
            });

            test('then its log holds all that the generator printed.', () {
              expect(logged.skip(1), [
                'reading 3 words',
                'cleat and dock share a berth',
              ]);
            });
          });
        },
      );

      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard, and fails where dock is there without ferry, saying "dock is reached by ferry", '
        'and S90, adding ferry, passed and not landed, and S81\'s patch, adding dock over S90\'s, S81 built over no unit,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: _failsWithoutFerry,
              committed: ['bollard'],
              passed: {
                'S90': adds('ferry', to: ['bollard']),
              },
            );
            patch = await pool.world.patchWriting(
              pool.coordinator,
              adds('dock', to: ['bollard', 'ferry']),
              over: adds('ferry', to: ['bollard']),
            );
            await starts(pool, 'S81');
          });

          test(
            'when S81 is handed in, '
            'then it\'s refused with the generator\'s own words, and told that it applies over S90.',
            () async {
              final refused = await _refusal(
                pool.world.units.done(pool.implementer.token, 'S81', patch, ''),
              );

              expect(
                refused,
                allOf(
                  contains('words: dock is reached by ferry'),
                  endsWith(
                    '\nit applies over S90, not landed yet: ask your '
                    'coordinator for ruddr unit move S81 --over S90, then '
                    'hand it in again',
                  ),
                ),
              );
            },
          );
        },
      );

      group(
        'Given a team whose generator writes index.txt and out/ from words/, holding bollard, and fails where both cleat and dock are there, saying "cleat and dock share a berth", '
        'and S80, adding cleat, and S81, adding dock, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await generatedPool(
              sessionBuilder,
              generates: _failsWithBoth,
              committed: ['bollard'],
              passed: {
                'S80': adds('cleat', to: ['bollard']),
                'S81': adds('dock', to: ['bollard']),
              },
            );
          });

          group('when S80 lands, then S81 is landed,', () {
            late UnitStatus status;
            late String findings;
            late List<String> commits;

            setUpAll(() async {
              await landed(pool, 'S80');
              await pool.land('S81');
              await pool.untilBack('S81');
              await pool.world.units.lands;
              status = (await pool.world.unitOf(
                pool.coordinator,
                'S81',
              )).status;
              findings = (await pool.world.lineIn(
                pool.implementer,
                'unit S81 findings',
              )).join('\n');
              commits = await pool.landed();
            });

            test('then S81 is its member\'s to fix, S80 alone on main.', () {
              expect(
                [status, commits],
                [
                  UnitStatus.fixing,
                  ['feat: Add S80'],
                ],
              );
            });

            test(
              'then its member is told why, in the generator\'s own words.',
              () {
                expect(
                  findings,
                  contains('words: cleat and dock share a berth'),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// [words], failing where both cleat's and dock's source are there.
const _failsWithBoth =
    'echo "reading \$(ls words | wc -l) words"; '
    'if [ -e words/cleat.txt ] && [ -e words/dock.txt ]; then '
    'echo "cleat and dock share a berth" >&2; exit 3; fi; $words';

/// [words], failing where dock's source is there without ferry's.
const _failsWithoutFerry =
    'if [ -e words/dock.txt ] && ! [ -e words/ferry.txt ]; then '
    'echo "dock is reached by ferry" >&2; exit 3; fi; $words';

/// The files a unit writes that spells bollard as [word] in its source,
/// words/bollard.txt, where the team holds bollard alone (mechanics only).
Map<String, String> _spells(String word) => {
  'words/bollard.txt': '$word\n',
  'index.txt': '$word\n',
  'out/bollard.txt': '$word\n',
};

/// What [call] was refused with, as its [AgentException]'s message; null
/// when it wasn't refused (mechanics only).
Future<String?> _refusal(Future<String> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}
