import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// What a unit waits on, as the coordinator's Next says it (S407; state.md,
/// Today and Next: "as held or after another lands"): its state names the
/// unit whose land it waits for, until that one lands or it lands or drops
/// itself, and the one whose land ends its hold, while it's held.
void main() {
  withServerpod(
    'What a unit waits on, on its coordinator\'s state',
    (sessionBuilder, _) {
      group(
        'Given S80 in review, S82 in the server-implementer\'s hand, S81 queued for it after S80\'s land, S83 held until S80 lands, and S84 held,',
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
              brief: briefOf('S82', 'In hand'),
            );
            await world.watchWith(implementer, 'unit S82 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After S80'),
              afterLand: 'S80',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S83', 'Held until S80'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S84', 'Held'),
            );
            await world.units.hold(coordinator.token, [
              'S83',
            ], untilLand: 'S80');
            await world.units.hold(coordinator.token, ['S84']);
          });

          group('when you watch the coordinator\'s state,', () {
            late List<StateUnit> units;

            setUpAll(() async {
              units = (await world.watching(coordinator)).first.units!;
            });

            test(
              'then S81 names S80 as the land it waits for, S83 names S80 as the land that ends its hold, and S80, S82 and S84 name none.',
              () {
                expect(
                  [
                    for (final unit in units)
                      (unit.name, unit.status, unit.afterLand, unit.heldUntil),
                  ],
                  [
                    ('S80', UnitStatus.review, null, null),
                    ('S82', UnitStatus.working, null, null),
                    ('S81', UnitStatus.queued, 'S80', null),
                    ('S83', UnitStatus.held, null, 'S80'),
                    ('S84', UnitStatus.held, null, null),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given you watching the coordinator\'s state, its project app landing on main, S80 passed, S82 in the server-implementer\'s hand, S81 queued for it after S80\'s land, and S83 held until S80 lands,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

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
              brief: briefOf('S82', 'In hand'),
            );
            await world.watchWith(implementer, 'unit S82 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After S80'),
              afterLand: 'S80',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S83', 'Held until S80'),
            );
            await world.units.hold(coordinator.token, [
              'S83',
            ], untilLand: 'S80');
            await world.units.pass(reviewer.token, 'S80');
            events = await world.watching(coordinator);
          });

          group('when you land S80,', () {
            late StateUnit told;
            late StateUnit released;
            late List<StateUnit> watched;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              // S81 is told again once S80's land has left the queue, its
              // end after S83's release.
              await until(() {
                final ended = events.lastIndexWhere(
                  (event) =>
                      event.kind == StateEventKind.lands &&
                      event.lands!.isEmpty,
                );
                return ended > 0 &&
                    events
                        .skip(ended)
                        .any((event) => event.unit?.name == 'S81');
              });
              told = events
                  .lastWhere((event) => event.unit?.name == 'S81')
                  .unit!;
              released = events
                  .lastWhere((event) => event.unit?.name == 'S83')
                  .unit!;
              watched = (await world.watching(coordinator)).first.units!;
            });

            test(
              'then a unit event tells S81 again once S80\'s land has ended, still queued, waiting for no land.',
              () {
                expect(
                  (told.status, told.afterLand),
                  (UnitStatus.queued, null),
                );
              },
            );

            test(
              'then a unit event tells S83 released, queued, held until no land.',
              () {
                expect(
                  (released.status, released.heldUntil),
                  (UnitStatus.queued, null),
                );
              },
            );

            test(
              'then a new watch carries S80 landed and S81 queued, waiting for no land.',
              () {
                expect(
                  [
                    for (final unit in watched)
                      if (unit.name == 'S80' || unit.name == 'S81')
                        (unit.name, unit.status, unit.afterLand),
                  ],
                  [
                    ('S80', UnitStatus.landed, null),
                    ('S81', UnitStatus.queued, null),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given you watching the coordinator\'s state, its project app landing on main with an after-land script that waits at a gate, S80 passed, S82 in the server-implementer\'s hand, and S81 queued for it after S80\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;
          late String gates;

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
            final scripts = await scratchFolder('after-land');
            gates = (await Directory('$scripts/gates').create()).path;
            await File(
              '$scripts/after.sh',
            ).writeAsString(ownGateCheck(gates, 'after'));
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    after: bash $scripts/after.sh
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
              brief: briefOf('S82', 'In hand'),
            );
            await world.watchWith(implementer, 'unit S82 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After S80'),
              afterLand: 'S80',
            );
            await world.units.pass(reviewer.token, 'S80');
            events = await world.watching(coordinator);
          });

          group(
            'when you land S80 and its after-land script waits at its gate,',
            () {
              late StateUnit told;
              late StateUnit watched;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                final [gate] = await untilGated(gates, 1);
                addTearDown(() async {
                  await sayAt(gate, 'pass');
                  await world.units.lands;
                });
                // S80's landed row tells S81 again after it.
                await until(
                  () => events.any(
                    (event) =>
                        event.unit?.name == 'S80' &&
                        event.unit?.status == UnitStatus.landed,
                  ),
                );
                told = events
                    .lastWhere((event) => event.unit?.name == 'S81')
                    .unit!;
                watched = (await world.watching(
                  coordinator,
                )).first.units!.singleWhere((unit) => unit.name == 'S81');
              });

              test(
                'then a unit event tells S81 again as S80 landed, still queued, waiting for S80\'s land, as its after-land script has yet to end.',
                () {
                  expect(
                    (told.status, told.afterLand),
                    (UnitStatus.queued, 'S80'),
                  );
                },
              );

              test(
                'then a new watch carries S81 queued, waiting for S80\'s land.',
                () {
                  expect(
                    (watched.status, watched.afterLand),
                    (UnitStatus.queued, 'S80'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given you watching the coordinator\'s state, S80 passed, S82 in the server-implementer\'s hand, and S81 queued for it after S80\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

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
              brief: briefOf('S82', 'In hand'),
            );
            await world.watchWith(implementer, 'unit S82 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'After S80'),
              afterLand: 'S80',
            );
            await world.units.pass(reviewer.token, 'S80');
            events = await world.watching(coordinator);
          });

          group('when S80 is marked landed with no land of the queue,', () {
            late StateUnit told;

            setUpAll(() async {
              await world.units.landed(coordinator.chatId, ['S80']);
              await until(
                () => events.any(
                  (event) =>
                      event.unit?.name == 'S80' &&
                      event.unit?.status == UnitStatus.landed,
                ),
              );
              told = events
                  .lastWhere((event) => event.unit?.name == 'S81')
                  .unit!;
            });

            test(
              'then a unit event tells S81 again after S80, still queued, waiting for no land.',
              () {
                expect(
                  (told.status, told.afterLand),
                  (UnitStatus.queued, null),
                );
              },
            );
          });
        },
      );

      group(
        'Given you watching the coordinator\'s state, S80 in review, and S81 queued for the server-implementer after S80\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUp(() async {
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
              brief: briefOf('S81', 'After S80'),
              afterLand: 'S80',
            );
            events = await world.watching(coordinator);
          });

          test(
            'when the coordinator drops S81, '
            'then a unit event tells S81 dropped, waiting for no land.',
            () async {
              await world.units.drop(coordinator.token, 'S81');
              await until(
                () => events.any(
                  (event) =>
                      event.unit?.name == 'S81' &&
                      event.unit?.status == UnitStatus.dropped,
                ),
              );

              final told = events
                  .lastWhere((event) => event.unit?.name == 'S81')
                  .unit!;
              expect(told.afterLand, isNull);
            },
          );

          test(
            'when the coordinator drops S80, '
            'then a new watch still carries S81 queued after S80\'s land, as the server still holds it there.',
            () async {
              await world.units.drop(coordinator.token, 'S80');
              await until(
                () => events.any(
                  (event) =>
                      event.unit?.name == 'S80' &&
                      event.unit?.status == UnitStatus.dropped,
                ),
              );
              final watched = (await world.watching(coordinator)).first.units!;

              final waiting = watched.singleWhere((unit) => unit.name == 'S81');
              expect(
                (waiting.status, waiting.afterLand),
                (UnitStatus.queued, 'S80'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
