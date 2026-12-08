import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// The land queue in a coordinator's state (S367; state-r3/p2 A; state.md,
/// Today and Next: the coordinator's lane holds it, and To land lists it):
/// its stream carries the lands that wait or are being checked, in their
/// order, each with its units, whether it's being checked and since when,
/// and when it was queued; one that lands, fails or moves comes as a
/// change of the whole queue.
void main() {
  withServerpod('The land queue in the state', (sessionBuilder, _) {
    group(
      'Given a team whose project app lands on main, its check waiting at a gate, passing once the gate says long, '
      'and S80, a fix, landing since 12:00, its check waiting at the gate since then, then S82 queued behind it at 12:01 and S81 at 12:02,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String scripts;
        var clock = DateTime.utc(2026, 12, 7, 12);

        setUpAll(() async {
          world = await UnitWorld.start(
            sessionBuilder,
            team: quietTeam,
            now: () => clock,
          );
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
          scripts = await gatedFolder();
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''');
          for (final (name, file, fix) in [
            ('S80', 's80.txt', true),
            ('S81', 's81.txt', false),
            ('S82', 's82.txt', false),
          ]) {
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              name,
              await world.patchWriting(coordinator, {file: '$name\n'}),
              fix: fix,
            );
          }
          await world.units.land(coordinator.token, [
            'S80',
          ], message: 'fix: Add S80');
          await untilChecking(scripts);
          clock = DateTime.utc(2026, 12, 7, 12, 1);
          await world.units.land(coordinator.token, [
            'S82',
          ], message: 'feat: Add S82');
          clock = DateTime.utc(2026, 12, 7, 12, 2);
          await world.units.land(coordinator.token, [
            'S81',
          ], message: 'feat: Add S81');
        });

        test(
          'when the app starts watching the coordinator\'s state, '
          'then the snapshot holds S80, being checked since 12:00, then S82 and S81, waiting, each with when it was queued (state-r3/p2 A).',
          () async {
            final events = await world.watching(coordinator);

            expect(
              [
                for (final land in events.first.lands!)
                  [
                    for (final unit in land.units)
                      [unit.name, unit.title, unit.kind],
                    land.checking,
                    land.checkingAt,
                    land.queuedAt,
                  ],
              ],
              [
                [
                  ['S80', 'Reviewed', StateItemKind.fix],
                  true,
                  DateTime.utc(2026, 12, 7, 12),
                  DateTime.utc(2026, 12, 7, 12),
                ],
                [
                  ['S82', 'Reviewed', StateItemKind.feature],
                  false,
                  null,
                  DateTime.utc(2026, 12, 7, 12, 1),
                ],
                [
                  ['S81', 'Reviewed', StateItemKind.feature],
                  false,
                  null,
                  DateTime.utc(2026, 12, 7, 12, 2),
                ],
              ],
            );
          },
        );

        test(
          'when the chat\'s model is read, '
          'then it holds the same queue: S80, being checked since 12:00, then S82 and S81 (state-r3/p2 A).',
          () async {
            final (state: model, told: _) = await world.state.stateOf(
              coordinator.chatId,
            );

            expect(
              [
                for (final land in model.lands!)
                  (
                    land.units.single.name,
                    land.checking,
                    land.checkingAt,
                  ),
              ],
              [
                ('S80', true, DateTime.utc(2026, 12, 7, 12)),
                ('S82', false, null),
                ('S81', false, null),
              ],
            );
          },
        );

        group(
          'when the app watches the coordinator\'s state and the gate says long to S80\'s check at 12:05, so S80 lands and S82\'s check starts,',
          () {
            late List<StateEvent> events;

            setUpAll(() async {
              events = await world.watching(coordinator);
              clock = DateTime.utc(2026, 12, 7, 12, 5);
              await sayThenUntilNext(scripts, 'long');
              await until(
                () => events.any(
                  (event) =>
                      event.kind == StateEventKind.lands &&
                      event.lands!.first.units.single.name == 'S82' &&
                      event.lands!.first.checking,
                ),
                what: 'S82 checking in the state',
              );
            });

            test(
              'then the coordinator\'s state is told the queue without S80: S82, being checked since 12:05, then S81 (state-r3/p2 A).',
              () {
                final told = events.lastWhere(
                  (event) => event.kind == StateEventKind.lands,
                );
                expect(
                  [
                    for (final land in told.lands!)
                      (
                        land.units.single.name,
                        land.checking,
                        land.checkingAt,
                      ),
                  ],
                  [
                    ('S82', true, DateTime.utc(2026, 12, 7, 12, 5)),
                    ('S81', false, null),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on main, its check passing at once and its after-land script waiting at a gate, '
      'and S80, a fix, passed, and the app watching the coordinator\'s state,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String afters;
        late List<StateEvent> events;

        setUpAll(() async {
          world = await UnitWorld.start(
            sessionBuilder,
            team: quietTeam,
            now: () => DateTime.utc(2026, 12, 7, 12),
          );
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
          final scripts = await scratchFolder('land');
          afters = '$scripts/after';
          await Directory(afters).create();
          await File(
            '$scripts/after.sh',
          ).writeAsString('${ownGateCheck(afters, 'after')}\n');
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: 'true'
    after: bash $scripts/after.sh
''');
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S80',
            await world.patchWriting(coordinator, {'s80.txt': 'S80\n'}),
            fix: true,
          );
          events = await world.watching(coordinator);
        });

        group(
          'when you land S80 at 12:00, its check passes, and it commits, its after-land script waiting at its gate,',
          () {
            late List<GatedCheck> after;
            late StateEvent told;
            late List<String> queues;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'fix: Add S80');
              after = await untilGated(afters, 1);
              told = events.lastWhere(
                (event) => event.kind == StateEventKind.lands,
              );
              queues = [
                for (final event in events)
                  if (event.kind == StateEventKind.lands)
                    '${[for (final land in event.lands!) (land.units.single.name, land.checking, land.checkingAt)]}',
              ];
            });

            test(
              'then the coordinator\'s state was last told S80, being checked since 12:00, as its commit runs (state-r3/p2 A).',
              () {
                expect(
                  [
                    for (final land in told.lands!)
                      (
                        land.units.single.name,
                        land.checking,
                        land.checkingAt,
                      ),
                  ],
                  [('S80', true, DateTime.utc(2026, 12, 7, 12))],
                );
              },
            );

            test(
              'then each queue it was told differs from the one told before it, as its check gave way to its commit (state-r3/p2 A).',
              () {
                expect(
                  [
                    for (var at = 1; at < queues.length; at++)
                      if (queues[at] == queues[at - 1]) queues[at],
                  ],
                  isEmpty,
                );
              },
            );

            group('and its after-land script ends, so S80 lands,', () {
              late List<StateLand> lands;

              setUpAll(() async {
                await sayAt(after.single, 'pass');
                await until(
                  () => world.units
                      .unitsOf(coordinator.chatId)
                      .any(
                        (unit) =>
                            unit.name == 'S80' &&
                            unit.status == UnitStatus.landed,
                      ),
                  what: 'S80 landed',
                );
                await until(
                  () => events
                      .lastWhere(
                        (event) => event.kind == StateEventKind.lands,
                      )
                      .lands!
                      .isEmpty,
                  what: 'the queue told empty',
                );
                lands = List.of(
                  events
                      .lastWhere((event) => event.kind == StateEventKind.lands)
                      .lands!,
                );
              });

              test(
                'then the coordinator\'s state was last told no land (state-r3/p2 A).',
                () {
                  expect(lands, isEmpty);
                },
              );
            });
          },
        );
      },
    );

    group(
      'Given a team whose project app lands on main, its check waiting at a gate, '
      'and S80 landing, its check waiting at the gate, and S81 then S82 queued behind it, '
      'and the app watching the coordinator\'s state,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String scripts;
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
          scripts = await gatedFolder();
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''');
          for (final (name, file) in [
            ('S80', 's80.txt'),
            ('S81', 's81.txt'),
            ('S82', 's82.txt'),
          ]) {
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              name,
              await world.patchWriting(coordinator, {file: '$name\n'}),
            );
          }
          for (final name in ['S80', 'S81', 'S82']) {
            await world.units.land(coordinator.token, [
              name,
            ], message: 'feat: Add $name');
            if (name == 'S80') await untilChecking(scripts);
          }
          events = await world.watching(coordinator);
        });

        test(
          'when you move S82 first, '
          'then the coordinator\'s state is told the queue S80, S82, S81 (state-r3/p2 A).',
          () async {
            await world.units.move(coordinator.token, 'S82', first: true);
            await until(
              () => events.any((event) => event.kind == StateEventKind.lands),
              what: 'the queue told',
            );

            final told = events.lastWhere(
              (event) => event.kind == StateEventKind.lands,
            );
            expect(
              [for (final land in told.lands!) land.units.single.name],
              ['S80', 'S82', 'S81'],
            );
          },
        );

        test(
          'when you take S81 back out of the queue, '
          'then the coordinator\'s state is told the queue S80, S82 (state-r3/p2 A).',
          () async {
            await world.units.move(coordinator.token, 'S81', out: true);
            await until(
              () => events.any((event) => event.kind == StateEventKind.lands),
              what: 'the queue told',
            );

            final told = events.lastWhere(
              (event) => event.kind == StateEventKind.lands,
            );
            expect(
              [for (final land in told.lands!) land.units.single.name],
              ['S80', 'S82'],
            );
          },
        );

        test(
          'when the gate says short to S80\'s check, so it fails and S80 goes back to its member, '
          'then the coordinator\'s state is told the queue without S80: S81, being checked, then S82 (state-r3/p2 A).',
          () async {
            await sayThenUntilNext(scripts, 'short');
            await until(
              () => events.any(
                (event) =>
                    event.kind == StateEventKind.lands &&
                    event.lands!.first.units.single.name == 'S81' &&
                    event.lands!.first.checking,
              ),
              what: 'S81 checking in the state',
            );

            final told = events.lastWhere(
              (event) => event.kind == StateEventKind.lands,
            );
            expect(
              [
                for (final land in told.lands!)
                  (land.units.single.name, land.checking),
              ],
              [('S81', true), ('S82', false)],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator with no land,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
        });

        test(
          'when the app starts watching its state, '
          'then the snapshot holds no land (state-r3/p2 A).',
          () async {
            final events = await world.watching(coordinator);

            expect(events.first.lands, isEmpty);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
