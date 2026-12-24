import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/looked_units.dart';
import 'support/unit_world.dart';

/// What follows a member's row looks at that member's units alone (S711): a
/// row moves several times a line its agent writes, and the units that
/// landed or dropped only grow. Each member's units go with every write of
/// one: moved to another member, held, released, dropped, landed, or
/// renamed with its member, across a restart too.
void main() {
  withServerpod(
    'A member\'s own units',
    (sessionBuilder, _) {
      /// Starts a world whose units note each one looked at, in [looked],
      /// where [coordinator]'s team has, from before, [landed] units of its
      /// light-implementer's, landed, and [others] of its
      /// server-implementer's, queued, a member not started; and has its
      /// light-implementer hold L1, with L2 queued after it. Returns the
      /// world and the light-implementer (mechanics only).
      Future<(UnitWorld, Teammate)> withUnits(
        LookedUnits Function() looked, {
        required int landed,
        required int others,
      }) async {
        final world = await UnitWorld.start(
          sessionBuilder,
          team: quietTeam,
          held: looked,
        );
        final coordinator = await world.coordinator();
        TeamUnit before(
          String name, {
          required String member,
          required UnitStatus status,
        }) => TeamUnit(
          coordinatorChatId: coordinator.chatId,
          name: name,
          title: 'From before',
          member: member,
          lane: 'light',
          status: status,
          place: 1,
          round: 0,
          addedAt: DateTime.utc(2026, 12, 1),
          steppedAt: DateTime.utc(2026, 12, 1),
        );
        await world.restart(
          whileDown: () => TeamUnit.db.insert(sessionBuilder.build(), [
            for (var n = 1; n <= landed; n++)
              before(
                'E$n',
                member: 'light-implementer',
                status: UnitStatus.landed,
              ),
            for (var n = 1; n <= others; n++)
              before(
                'Q$n',
                member: 'server-implementer',
                status: UnitStatus.queued,
              ),
          ]),
        );
        final implementer = await world.member(
          coordinator,
          'implementer',
          name: 'light-implementer',
        );
        for (final name in ['L1', 'L2']) {
          await world.units.add(
            coordinator.token,
            member: 'light-implementer',
            brief: briefOf(name, 'A light one'),
          );
        }
        await world.watchWith(implementer, 'unit L1 is yours');
        return (world, implementer);
      }

      group(
        'Given a team whose light-implementer holds L1, with L2 queued after it, 20 units queued for its server-implementer, and none that ended,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late LookedUnits rows;

          setUpAll(() async {
            (world, implementer) = await withUnits(
              () => rows = LookedUnits(),
              landed: 0,
              others: 20,
            );
          });

          test(
            'when the light-implementer ends its turn and rests, '
            'then the units looked at are its own, L1 and L2.',
            () async {
              rows.looked.clear();
              await world.endTurn(implementer);
              await until(
                () => world.units.rests(implementer.chatId),
                what: 'its rest',
              );

              expect(rows.looked, {'L1', 'L2'});
            },
          );
        },
      );

      group(
        'Given a team whose light-implementer holds L1, with L2 queued after it, 20 units queued for its server-implementer, and 1,500 of the light-implementer\'s that landed,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late LookedUnits rows;

          setUpAll(() async {
            (world, implementer) = await withUnits(
              () => rows = LookedUnits(),
              landed: 1500,
              others: 20,
            );
          });

          test(
            'when the light-implementer ends its turn and rests, '
            'then the units looked at are L1 and L2, as with none that ended.',
            () async {
              rows.looked.clear();
              await world.endTurn(implementer);
              await until(
                () => world.units.rests(implementer.chatId),
                what: 'its rest',
              );

              expect(rows.looked, {'L1', 'L2'});
            },
          );
        },
      );

      group(
        'Given a server-implementer, working on something else, with S79, S80, S81, S82 and S83 queued, and a light-implementer, working too, with none,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            for (final name in ['server-implementer', 'light-implementer']) {
              await world.status(
                await world.member(coordinator, 'implementer', name: name),
                'working',
              );
            }
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            for (final name in ['S79', 'S80', 'S81', 'S82', 'S83']) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, 'One of five'),
              );
            }
          });

          group(
            'when S79 moves to the light-implementer, S80 is held, S81 is held and released, S82 is dropped and S83 lands,',
            () {
              late Map<String, List<String>> queues;
              late Map<String, List<String>> restarted;

              setUpAll(() async {
                Future<Map<String, List<String>>> read() async => {
                  for (final member in [
                    'server-implementer',
                    'light-implementer',
                  ])
                    member: await world.queueOf(coordinator, member),
                };
                final token = coordinator.token;
                await world.units.move(token, 'S79', to: 'light-implementer');
                await world.units.hold(token, ['S80']);
                await world.units.hold(token, ['S81']);
                await world.units.release(token, ['S81']);
                await world.units.drop(token, 'S82');
                await world.units.landed(coordinator.chatId, ['S83']);
                queues = await read();
                await world.restart();
                restarted = await read();
              });

              test(
                'then the server-implementer has S80 and S81, and the light-implementer S79.',
                () {
                  expect(queues, {
                    'server-implementer': ['S80', 'S81'],
                    'light-implementer': ['S79'],
                  });
                },
              );

              test('then each has the same after a restart.', () {
                expect(restarted, {
                  'server-implementer': ['S80', 'S81'],
                  'light-implementer': ['S79'],
                });
              });
            },
          );
        },
      );

      group(
        'Given a server-implementer, working on something else, with S79 queued,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            await world.status(
              await world.member(
                coordinator,
                'implementer',
                name: 'server-implementer',
              ),
              'working',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
          });

          group('when the coordinator renames it app-builder,', () {
            late List<String> queue;
            late List<String> restarted;

            setUpAll(() async {
              await world.house().renameChat(
                coordinator.token,
                'server-implementer',
                'app-builder',
              );
              queue = await world.queueOf(coordinator, 'app-builder');
              await world.restart();
              restarted = await world.queueOf(coordinator, 'app-builder');
            });

            test('then S79 is app-builder\'s.', () {
              expect(queue, ['S79']);
            });

            test('then it\'s app-builder\'s after a restart.', () {
              expect(restarted, ['S79']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
