import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/noting_git.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit given its base after it's added (L519): `ruddr unit move` with
/// `--over` builds it over another unit not landed yet, by `unit add
/// --over`'s rules, or over none with `none`, until its review; a done
/// whose patch applies only over such a unit is refused with the move it
/// needs.
void main() {
  withServerpod(
    'A unit given its base after it\'s added',
    (sessionBuilder, _) {
      group(
        'Given S590 passed, not landed, with its patch adding "S590 line", and S595 worked on by the server-implementer, built over no unit,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S590',
              await world.patchAdding(coordinator, 'S590 line'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S595', 'Over S590'),
            );
            await world.watchWith(implementer, 'unit S595 is yours');
          });

          group(
            'when its done comes with a patch made over S590\'s and is refused, the coordinator builds it over S590, its done comes again and its reviewer passes it,',
            () {
              late Object? refused;
              late String moved;
              late String done;
              late String? reviewed;
              late TeamUnit unit;

              setUpAll(() async {
                final patch = await world.patchAdding(
                  coordinator,
                  'S595 line',
                  over: ['S590 line'],
                );
                refused = await failureOf(
                  () => world.units.done(implementer.token, 'S595', patch, ''),
                );
                moved = await world.units.move(
                  coordinator.token,
                  'S595',
                  over: 'S590',
                );
                done = await world.units.done(
                  implementer.token,
                  'S595',
                  patch,
                  '',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S595 to review');
                reviewed = world.fileIn(
                  coordinator,
                  '.ruddr/review-s595/notes.txt',
                );
                await world.units.pass(reviewer.token, 'S595');
                unit = await world.unitOf(coordinator, 'S595');
              });

              test(
                'then the refusal says it applies over S590, with the move the coordinator makes.',
                () {
                  expect(
                    refused,
                    isA<AgentException>().having(
                      (error) => error.message,
                      'message',
                      'S595\'s patch doesn\'t apply on the coordinator\'s '
                          'HEAD: a conflict in notes.txt\n'
                          'it applies over S590, not landed yet: ask your '
                          'coordinator for ruddr unit move S595 --over S590, '
                          'then hand it in again',
                    ),
                  );
                },
              );

              test('then the move prints that it\'s built over S590.', () {
                expect(moved, 'S595 · built over S590');
              });

              test('then the done goes to its reviewer.', () {
                expect(done, startsWith('S595 · to server-reviewer, round 1'));
              });

              test(
                'then its review worktree holds S590\'s patch and its own, in that order.',
                () {
                  expect(reviewed, 'first\nS590 line\nS595 line\n');
                },
              );

              test('then S595 is passed, built over S590.', () {
                expect(
                  [unit.status, unit.overUnit],
                  [UnitStatus.passed, 'S590'],
                );
              });
            },
          );
        },
      );

      group(
        'Given S590 passed, not landed, with its patch adding "S590 line" to notes.txt, forty units done after it, each with its patch adding a file of its own, and S595 worked on by the server-implementer, built over no unit, its reviews\' git noting each call,',
        () {
          late NotingGit git;
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            git = await NotingGit.make();
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              reviewGit: git.path,
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S590',
              await world.patchAdding(coordinator, 'S590 line'),
            );
            final patches = await Directory('/dev/shm').createTemp('others.');
            addTearDown(() => patches.delete(recursive: true));
            for (var n = 601; n <= 640; n++) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S$n', 'Another file'),
              );
              await world.watchWith(implementer, 'unit S$n is yours');
              final patch = File('${patches.path}/s$n.patch')
                ..writeAsStringSync(
                  'diff --git a/s$n.txt b/s$n.txt\n'
                  'new file mode 100644\n'
                  '--- /dev/null\n'
                  '+++ b/s$n.txt\n'
                  '@@ -0,0 +1 @@\n'
                  '+S$n\n',
                );
              await world.units.done(implementer.token, 'S$n', patch.path, '');
              await world.endTurn(implementer);
            }
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S595', 'Over S590'),
            );
            await world.watchWith(implementer, 'unit S595 is yours');
          });

          group(
            'when S595\'s done comes with a patch made over S590\'s,',
            () {
              late Object? refused;
              late List<String> applied;

              setUpAll(() async {
                final patch = await world.patchAdding(
                  coordinator,
                  'S595 line',
                  over: ['S590 line'],
                );
                git.calls.writeAsStringSync('');
                refused = await failureOf(
                  () => world.units.done(implementer.token, 'S595', patch, ''),
                );
                applied = [
                  for (final call in git.calls.readAsLinesSync())
                    if (call.contains(' apply '))
                      call.split(' ').last.split('/').last,
                ];
              });

              test('then the refusal says it applies over S590.', () {
                expect(
                  refused,
                  isA<AgentException>().having(
                    (error) => error.message,
                    'message',
                    endsWith(
                      '\nit applies over S590, not landed yet: ask your '
                      'coordinator for ruddr unit move S595 --over S590, '
                      'then hand it in again',
                    ),
                  ),
                );
              });

              test(
                'then only its own patch and S590\'s are applied, none of the forty.',
                () {
                  expect(applied.toSet(), {'unit.patch', 'S590.r1.patch'});
                },
              );
            },
          );
        },
      );

      group(
        'Given S79 worked on by the server-implementer, S80 built over S79, and S81 built over S80,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The base'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Over S79'),
              over: 'S79',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'Over S80'),
              over: 'S80',
            );
          });

          test(
            'when you build S79 over S80, then it\'s refused, as S80 is built over S79.',
            () async {
              final refused = await failureOf(
                () => world.units.move(coordinator.token, 'S79', over: 'S80'),
              );

              expect(
                refused,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'S80 is built over S79: S79 isn\'t built over itself',
                ),
              );
            },
          );

          test(
            'when you build S79 over S81, then it\'s refused, naming S80 on the way.',
            () async {
              final refused = await failureOf(
                () => world.units.move(coordinator.token, 'S79', over: 'S81'),
              );

              expect(
                refused,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'S81 is built over S79 by way of S80: S79 isn\'t built '
                      'over itself',
                ),
              );
            },
          );

          test(
            'when you build S79 over itself, then it\'s refused.',
            () async {
              final refused = await failureOf(
                () => world.units.move(coordinator.token, 'S79', over: 'S79'),
              );

              expect(
                refused,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'S79 isn\'t built over itself',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S79 in review, round 1, and S80 added for the server-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Another'),
            );
          });

          test(
            'when you build S79 over S80, then it\'s refused until its findings or its pass.',
            () async {
              final refused = await failureOf(
                () => world.units.move(coordinator.token, 'S79', over: 'S80'),
              );

              expect(
                refused,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'S79 is in review, round 1: its reviewer has its tree as it '
                      'was, so its findings or its pass come first',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S79 passed, not landed, with its patch adding "S79 line", and S80 built over S79, worked on by the server-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S79',
              await world.patchAdding(coordinator, 'S79 line'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Over S79'),
              over: 'S79',
            );
            await world.watchWith(implementer, 'unit S80 is yours');
          });

          group(
            'when you build it over none and its done comes with a patch made on the HEAD alone,',
            () {
              late String moved;
              late String done;
              late String? reviewed;

              setUpAll(() async {
                moved = await world.units.move(
                  coordinator.token,
                  'S80',
                  over: 'none',
                );
                done = await world.units.done(
                  implementer.token,
                  'S80',
                  await world.patchAdding(coordinator, 'S80 line'),
                  '',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S80 to review');
                reviewed = world.fileIn(
                  coordinator,
                  '.ruddr/review-s80/notes.txt',
                );
              });

              test('then the move prints that it\'s built over no unit.', () {
                expect(moved, 'S80 · built over no unit');
              });

              test('then the done goes to its reviewer.', () {
                expect(done, startsWith('S80 · to server-reviewer, round 1'));
              });

              test('then its review worktree holds its own patch alone.', () {
                expect(reviewed, 'first\nS80 line\n');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S590 passed with its patch adding "S590 line", and S595 worked on by the server-implementer, built over no unit, its patch made over S590\'s,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late String patch;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: grep -q "S590 line" notes.txt
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S590',
              await world.patchAdding(coordinator, 'S590 line'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S595', 'Over S590'),
            );
            await world.watchWith(implementer, 'unit S595 is yours');
            patch = await world.patchAdding(
              coordinator,
              'S595 line',
              over: ['S590 line'],
            );
          });

          group(
            'when you build S595 over S590, S590 lands alone, and S595\'s done comes,',
            () {
              late TeamUnit base;
              late String done;
              late String? reviewed;

              setUpAll(() async {
                await world.units.move(coordinator.token, 'S595', over: 'S590');
                await world.units.land(
                  coordinator.token,
                  ['S590'],
                  message: 'feat: Add S590',
                  alone: true,
                );
                await world.units.lands;
                await world.watchWith(reviewer, 'S590 landed as ');
                await world.endTurn(reviewer);
                base = await world.unitOf(coordinator, 'S590');
                done = await world.units.done(
                  implementer.token,
                  'S595',
                  patch,
                  '',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S595 to review');
                reviewed = world.fileIn(
                  coordinator,
                  '.ruddr/review-s595/notes.txt',
                );
              });

              test('then S590 is landed.', () {
                expect(base.status, UnitStatus.landed);
              });

              test('then the done goes to its reviewer.', () {
                expect(done, startsWith('S595 · to server-reviewer, round 1'));
              });

              test(
                'then its review worktree holds S590\'s line once, its own under it.',
                () {
                  expect(reviewed, 'first\nS590 line\nS595 line\n');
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
