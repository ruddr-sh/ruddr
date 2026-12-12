import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit held until another lands (S428): `unit hold --until-land` keeps
/// the unit it waits for, whose land, once it has ended whole, hands it on
/// as `unit release` does, its line naming that land and its commit, after
/// a restart too. A plain hold stays through any land; a drop of the one
/// it waits for leaves it held, as does a land that fails after its
/// commit, each saying so to the coordinator.
void main() {
  withServerpod(
    'A unit held until another lands',
    (sessionBuilder, _) {
      group(
        'Given S80 in review, and S79 in the server-implementer\'s hand,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Held'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
          });

          group('when the coordinator holds S79 until S80 lands,', () {
            late String printed;
            late List<String> line;
            late String shown;

            setUpAll(() async {
              printed = await world.units.hold(coordinator.token, [
                'S79',
              ], untilLand: 'S80');
              line = await world.lineIn(implementer, 'unit S79 is held');
              shown = (await world.units.show(
                coordinator.token,
                'S79',
              )).split('\n').first;
            });

            test('then it prints that S79 is held until S80 lands.', () {
              expect(printed, 'S79 · held until S80 lands');
            });

            test(
              'then the implementer is told to keep its work as a patch, S79 coming back once S80 lands.',
              () {
                expect(line, [
                  'unit S79 is held: keep your work on it as a patch and take '
                      'it out of your tree; it comes back once S80 lands',
                ]);
              },
            );

            test(
              'then `unit show` reads that S79 is held until S80 lands.',
              () {
                expect(
                  shown,
                  'unit S79 · Held · held until S80 lands · standard: '
                  'server-implementer, reviewed by server-reviewer',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, S79 held until S80 lands while the server-implementer worked on it, S81 queued for it after S80\'s land and then held, S82 held while queued, and the implementer resting,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Held'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After S80'),
              afterLand: 'S80',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S82', 'Queued'),
            );
            await world.units.hold(coordinator.token, ['S81', 'S82']);
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S80');
            await world.watchWith(implementer, 'unit S79 is held');
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(implementer);
          });

          group('when you land S80,', () {
            late String commit;
            late List<String> line;
            late TeamUnit held;
            late (UnitStepKind, String) released;
            late (UnitStatus, UnitStatus) others;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              line = await world.watchWith(implementer, 'unit S79 is released');
              held = await world.unitOf(coordinator, 'S79');
              released = (await world.stepsOf(coordinator, 'S79')).last;
              others = (
                (await world.unitOf(coordinator, 'S81')).status,
                (await world.unitOf(coordinator, 'S82')).status,
              );
            });

            test(
              'then the implementer is handed S79 back, its hand-off asking first to remove what it made for S80, and naming S80\'s land and its commit.',
              () {
                expect(line, [
                  'S80 landed as $commit: remove the trees and copies you made '
                      'for it, keeping what you still need.',
                  'unit S79 is released: S80 landed as $commit · put back the '
                      'work you kept, then ruddr unit next',
                ]);
              },
            );

            test('then S79 is worked on again, held until no land.', () {
              expect(
                (held.status, held.heldUntil),
                (UnitStatus.working, null),
              );
            });

            test('then S79\'s release is a step of Ruddr\'s.', () {
              expect(released, (UnitStepKind.released, 'ruddr'));
            });

            test(
              'then S81 and S82, each held with no land named, stay held.',
              () {
                expect(others, (UnitStatus.held, UnitStatus.held));
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S79 queued for the server-implementer behind S80 and held until S80 lands, S80 passed, the implementer resting, and then a restart,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'Reviewed'),
            );
            await world.watchWith(implementer, 'unit S80 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Held'),
            );
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S80');
            await world.units.done(
              implementer.token,
              'S80',
              await world.patchAdding(coordinator, 'S80 round 1'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S80 to review, round 1');
            await world.units.pass(reviewer.token, 'S80');
            await world.restart();
          });

          group('when you land S80,', () {
            late String commit;
            late List<String> line;
            late TeamUnit held;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              line = await world.watchWith(implementer, 'unit S79 is yours');
              held = await world.unitOf(coordinator, 'S79');
            });

            test(
              'then the implementer is handed S79, its hand-off asking first to remove what it made for S80, and naming S80\'s land and its commit.',
              () {
                expect(line, [
                  'S80 landed as $commit: remove the trees and copies you made '
                      'for it, keeping what you still need.',
                  'unit S79 is yours: Held · S80 landed as $commit · ruddr '
                      'unit next',
                ]);
              },
            );

            test('then S79 is worked on.', () {
              expect(held.status, UnitStatus.working);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, S79 in the server-reviewer\'s review and then held until S80 lands, and the reviewer resting,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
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
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchAdding(coordinator, 'S80 round 1'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Reviewed'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              await world.patchWriting(coordinator, {'s79.txt': 'S79\n'}),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S79 to review, round 1');
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S80');
            await world.watchWith(reviewer, 'unit S79 is held');
            await world.endTurn(reviewer);
          });

          group('when you land S80,', () {
            late String commit;
            late List<String> line;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = (await world.git(world.repositoryOf(coordinator), [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              line = await world.watchWith(
                reviewer,
                'unit S79 to review, round 1, from server-implementer · S80',
              );
            });

            test(
              'then the reviewer is handed S79\'s review back, its hand-off asking first to remove what it made for S80, and naming S80\'s land and its commit.',
              () {
                expect(line, [
                  'S80 landed as $commit: remove the trees and copies you made '
                      'for it, keeping what you still need.',
                  'unit S79 to review, round 1, from server-implementer · S80 '
                      'landed as $commit · ruddr unit next',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed, and S79 held until S80 lands while the light-implementer worked on it, the light-implementer still in its turn,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate holder;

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
            holder = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S79', 'Held'),
            );
            await world.watchWith(holder, 'unit S79 is yours');
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S80');
            await world.watchWith(holder, 'unit S79 is held');
            await world.takeTyped(holder);
          });

          group(
            'when you land S80, and the light-implementer runs `unit next`,',
            () {
              late String commit;
              late String next;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await world.units.lands;
                commit = (await world.git(world.repositoryOf(coordinator), [
                  'rev-parse',
                  'main',
                ])).substring(0, 7);
                next = await world.units.next(holder.token);
              });

              test(
                'then it prints S79, its hold ended by S80\'s land and its commit.',
                () {
                  expect(next.split('\n').take(2), [
                    'unit S79 · Held · working · light: light-implementer, at '
                        'the coordinator\'s gate',
                    'its hold ended: S80 landed as $commit',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given S80 in review, and S79 held until S80 lands while the server-implementer worked on it,',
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
              'S80',
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Held'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S80');
          });

          group('when the coordinator drops S80,', () {
            late String printed;
            late TeamUnit held;
            late String shown;

            setUpAll(() async {
              printed = await world.units.drop(coordinator.token, 'S80');
              held = await world.unitOf(coordinator, 'S79');
              shown = (await world.units.show(
                coordinator.token,
                'S79',
              )).split('\n').first;
            });

            test(
              'then it prints that S80 is dropped, and a line that S79 stays held, to release.',
              () {
                expect(printed.split('\n'), [
                  'S80 · dropped',
                  'S79 stays held, as it waited for S80\'s land · ruddr unit '
                      'release S79',
                ]);
              },
            );

            test('then S79 stays held.', () {
              expect(held.status, UnitStatus.held);
            });

            test('then `unit show` reads that S79 is held, for no land.', () {
              expect(
                shown,
                'unit S79 · Held · held · standard: server-implementer, '
                'reviewed by server-reviewer',
              );
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with an after-land script that fails with exit 2, S80 passed, S79 held until S80 lands while the server-implementer worked on it, and the implementer resting,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
            final scripts = await scratchFolder('land');
            await File('$scripts/after.sh').writeAsString('exit 2\n');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Held'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S80');
            await world.watchWith(implementer, 'unit S79 is held');
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(implementer);
          });

          group('when you land S80,', () {
            late String repository;
            late String commit;
            late UnitLand land;
            late List<String> wake;
            late List<String> asked;
            late TeamUnit held;

            setUpAll(() async {
              repository = world.repositoryOf(coordinator);
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = (await world.git(repository, [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              land = (await world.landsOf(coordinator)).single;
              wake = await world.lineIn(coordinator, 'unit S80 landed');
              asked = await world.watchWith(implementer, 'S80 landed as');
              held = await world.unitOf(coordinator, 'S79');
            });

            test(
              'then you are woken: S80 landed, its after-land script failed, S79 held, to release.',
              () {
                expect(wake, [
                  'unit S80 landed as $commit · its after-land script failed '
                      'with exit 2 · its log $repository/.ruddr/after-land-'
                      '${land.key}.log · S79 waits for its land, held: ruddr '
                      'unit release S79',
                ]);
              },
            );

            test(
              'then the implementer is asked alone to remove what it made for S80, as no hand-off comes to carry it.',
              () {
                expect(asked, [
                  'S80 landed as $commit: remove the trees and copies you made '
                      'for it, keeping what you still need.',
                ]);
              },
            );

            test('then S79 stays held, as a plain hold holds.', () {
              expect(
                (held.status, held.heldUntil),
                (UnitStatus.held, null),
              );
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with an after-land script that fails with exit 2 for S80 alone, S80 and S82 passed, and S79 queued for the light-implementer after S80\'s land and held until S82 lands,',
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
            await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            final scripts = await scratchFolder('land');
            await File('$scripts/after.sh').writeAsString(r'''
if [ "$2" = S80 ]; then
  exit 2
fi
''');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {'s80.txt': 'S80'}),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S82',
              await world.patchWriting(coordinator, {'s82.txt': 'S82'}),
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S79', 'After S80'),
              afterLand: 'S80',
            );
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S82');
          });

          group('when you land S80,', () {
            late String repository;
            late String commit;
            late UnitLand land;
            late List<String> wake;
            late TeamUnit held;

            setUpAll(() async {
              repository = world.repositoryOf(coordinator);
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              commit = (await world.git(repository, [
                'rev-parse',
                'main',
              ])).substring(0, 7);
              land = (await world.landsOf(coordinator)).single;
              wake = await world.lineIn(coordinator, 'unit S80 landed');
              held = await world.unitOf(coordinator, 'S79');
            });

            test(
              'then you are woken: S80 landed, its after-land script failed, S79 held, to release.',
              () {
                expect(wake, [
                  'unit S80 landed as $commit · its after-land script failed '
                      'with exit 2 · its log $repository/.ruddr/after-land-'
                      '${land.key}.log · S79 waits for its land, held: ruddr '
                      'unit release S79',
                ]);
              },
            );

            test(
              'then S79 stays held as a plain hold holds, held until no land.',
              () {
                expect(
                  (held.status, held.heldUntil),
                  (UnitStatus.held, null),
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with an after-land script that fails with exit 2 for S80 alone, S82 passed, S79 queued for the light-implementer after S80\'s land and held until S82 lands, and S80 landed with its after-land script failed,',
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
            await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            final scripts = await scratchFolder('land');
            await File('$scripts/after.sh').writeAsString(r'''
if [ "$2" = S80 ]; then
  exit 2
fi
''');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {'s80.txt': 'S80'}),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S82',
              await world.patchWriting(coordinator, {'s82.txt': 'S82'}),
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S79', 'After S80'),
              afterLand: 'S80',
            );
            await world.units.hold(coordinator.token, [
              'S79',
            ], untilLand: 'S82');
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
          });

          group('when you land S82,', () {
            late List<LandPhase> phases;
            late TeamUnit held;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S82',
              ], message: 'feat: Add S82\'s line');
              await world.units.lands;
              phases = [
                for (final land in await world.landsOf(coordinator)) land.phase,
              ];
              held = await world.unitOf(coordinator, 'S79');
            });

            test('then S80\'s land failed and S82\'s landed.', () {
              expect(phases, [LandPhase.failed, LandPhase.landed]);
            });

            test(
              'then S79 stays held, as S80\'s after-land script failed, and isn\'t handed to the light-implementer.',
              () {
                expect(
                  (held.status, held.heldUntil),
                  (UnitStatus.held, null),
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
