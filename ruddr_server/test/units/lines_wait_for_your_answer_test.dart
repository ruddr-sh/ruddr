import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// What Ruddr has for an agent that waits on you, on an Allow? or a question
/// of its own, waits with it (S916): a unit's lines and the wakes it asked
/// for go in as one message, once you answered.
void main() {
  withServerpod(
    'Lines for an agent that waits on you',
    (sessionBuilder, _) {
      group(
        'Given a coordinator that asks you a question, S82 at work with its light-implementer, and a wake asked for that one\'s rest,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate light;
          late String patch;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('S82', 'A light one'),
            );
            await world.watchWith(light, 'unit S82 is yours');
            await world.status(light, 'working');
            patch = await world.patchAdding(coordinator, 'from S82');
            await world.wakes.rest(coordinator.token, 'light-implementer');
            await world.status(coordinator, 'idle');
            await world.status(coordinator, 'blocked');
          });

          test(
            'when the unit is done, its member rests, and you answer the question, with which the coordinator works on, '
            'then both lines go in at work, as one message, and none before.',
            () async {
              final before = world.watchesOf(coordinator).length;

              await world.units.done(
                light.token,
                'S82',
                patch,
                'Captures: two.',
              );
              await world.status(light, 'idle');
              await world.endTurn(light);
              await until(
                () =>
                    world.units.owes(coordinator.chatId) &&
                    world.wakes.owes(coordinator.chatId),
                what: 'both lines owed',
              );
              await world.status(coordinator, 'working');
              await until(
                () => world.watchesOf(coordinator).length > before,
                what: 'the lines typed',
              );
              final first = world.watchesOf(coordinator)[before];

              expect(
                [
                  first.any((line) => line.startsWith('unit S82 done')),
                  first.any((line) => line.startsWith('wake w')),
                ],
                [true, true],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
