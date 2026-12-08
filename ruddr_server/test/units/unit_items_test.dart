import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// An item made of the units added under it (S102; state.md, What the
/// agent writes): `--item` puts a unit under its item, a new item taking
/// the first unit's title, a fix with `--fix` and a feature without; the
/// item stands where its units stand: up next while each waits to start,
/// under way once one has, done once each is landed or dropped.
void main() {
  withServerpod(
    'An item made of its units',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose state has no item s102 or s103, its server-implementer at work on S101,',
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
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
          });

          group(
            'when the coordinator adds S102 "Where things stand" for the implementer with --item s102 and --fix, and S103 "The team\'s strip" with --item s103,',
            () {
              late StateBlockView s102;
              late StateBlockView s103;

              setUpAll(() async {
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S102', 'Where things stand'),
                  item: 's102',
                  fix: true,
                );
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S103', 'The team\'s strip'),
                  item: 's103',
                );
                s102 = await world.viewOf(coordinator, 's102');
                s103 = await world.viewOf(coordinator, 's103');
              });

              test(
                'then s102 is a fix up next, titled "Where things stand".',
                () {
                  expect(
                    [s102.kind, s102.upNext, s102.droppedAt, s102.title],
                    [StateItemKind.fix, true, null, 'Where things stand'],
                  );
                },
              );

              test(
                'then s102\'s line says S102 is queued for the server-implementer.',
                () {
                  expect(
                    s102.lines.first.text,
                    'S102 · queued for server-implementer',
                  );
                },
              );

              test(
                'then s103 is a feature up next, titled "The team\'s strip".',
                () {
                  expect(
                    [s103.kind, s103.upNext, s103.droppedAt, s103.title],
                    [StateItemKind.feature, true, null, 'The team\'s strip'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the coordinator\'s item s102 up next since before its team came, with S102 and S103 added under it for its server-implementer, which works on S101,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.next(
              coordinator.token,
              's102',
              kind: StateItemKind.feature,
              title: 'Where things stand',
              line: 'Next: S102 and S103',
            );
            implementer = await world.member(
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
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            for (final (name, title) in [
              ('S102', 'The server\'s reads'),
              ('S103', 'The panel'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
                item: 's102',
              );
            }
          });

          test(
            'when the coordinator drops S101, and the implementer, resting, takes S102, '
            'then s102 is under way, its line saying the implementer works on S102.',
            () async {
              await world.units.drop(coordinator.token, 'S101');
              await world.endTurn(implementer);
              await world.watchWith(implementer, 'unit S102 is yours');

              final s102 = await world.viewOf(coordinator, 's102');
              expect(
                [s102.upNext, s102.droppedAt, s102.lines.first.text],
                [false, null, 'S102 · server-implementer works on it'],
              );
            },
          );

          test(
            'when the coordinator drops S102, '
            'then s102 stays up next, its line saying S102 is dropped.',
            () async {
              await world.units.drop(coordinator.token, 'S102');

              final s102 = await world.viewOf(coordinator, 's102');
              expect(
                [s102.upNext, s102.droppedAt, s102.lines.first.text],
                [true, null, 'S102 · dropped'],
              );
            },
          );

          test(
            'when the coordinator drops S102, then S103, '
            'then s102 is done, its line saying S103 is dropped.',
            () async {
              await world.units.drop(coordinator.token, 'S102');
              await world.units.drop(coordinator.token, 'S103');

              final s102 = await world.viewOf(coordinator, 's102');
              expect(
                [s102.upNext, s102.droppedAt != null, s102.lines.first.text],
                [false, true, 'S103 · dropped'],
              );
            },
          );
        },
      );

      group(
        'Given the coordinator\'s item s102, written before its team came, done, its one unit S102 dropped, and its server-implementer at work on S101,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.state.next(
              coordinator.token,
              's102',
              kind: StateItemKind.feature,
              title: 'Where things stand',
              line: 'Next: S102',
            );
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
              brief: briefOf('S101', 'Before them'),
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S102', 'The server\'s reads'),
              item: 's102',
            );
            await world.units.drop(coordinator.token, 'S102');
          });

          group(
            'when the coordinator adds S103 for the implementer with --item s102,',
            () {
              late StateBlockView s102;

              setUpAll(() async {
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S103', 'The panel'),
                  item: 's102',
                );
                s102 = await world.viewOf(coordinator, 's102');
              });

              test(
                'then s102 is up next again, its line saying S103 is queued for the server-implementer.',
                () {
                  expect(
                    [s102.upNext, s102.droppedAt, s102.lines.first.text],
                    [true, null, 'S103 · queued for server-implementer'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the coordinator\'s item work done, its one unit S102 landed as abc1234, and its server-implementer now working on S103, a unit under no item,',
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
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S102', 'First part'),
              item: 'work',
            );
            await world.watchWith(implementer, 'unit S102 is yours');
            await world.units.done(
              implementer.token,
              'S102',
              await world.patchAdding(coordinator, 'first part'),
              'Built it.',
            );
            await world.watchWith(reviewer, 'unit S102 to review');
            await world.units.pass(reviewer.token, 'S102');
            await world.units.landed(coordinator.chatId, [
              'S102',
            ], commit: 'abc1234');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S103', 'Other work'),
            );
            await world.endTurn(implementer);
            await world.watchWith(implementer, 'unit S103 is yours');
          });

          group(
            'when the coordinator adds S104 for the implementer with --item work,',
            () {
              late StateBlockView work;

              setUpAll(() async {
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S104', 'Next part'),
                  item: 'work',
                );
                work = await world.viewOf(coordinator, 'work');
              });

              test(
                'then work is up next again, S102 landed beside it, its line saying S104 is queued for the server-implementer.',
                () {
                  expect(
                    [work.upNext, work.droppedAt, work.lines.first.text],
                    [true, null, 'S104 · queued for server-implementer'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose state has the fact release, "v3", and its server-implementer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.state.fact(
              coordinator.token,
              'release',
              'Release',
              'v3',
            );
          });

          group('when the coordinator adds S102 with --item release,', () {
            late Object? failure;
            late List<String> units;

            setUpAll(() async {
              failure = await failureOf(
                () => world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S102', 'Where things stand'),
                  item: 'release',
                ),
              );
              units = await world.queueOf(coordinator, 'server-implementer');
            });

            test(
              'then it is refused: release is a fact, and a unit shows under an item.',
              () {
                expect(
                  failure,
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        'release is a fact: a unit shows under an item',
                      ),
                );
              },
            );

            test('then the implementer has no unit.', () {
              expect(units, isEmpty);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
