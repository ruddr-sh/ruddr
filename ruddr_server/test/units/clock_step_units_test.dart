import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A member's next unit comes on a computer whose clock steps back (S674):
/// its agent's lines dated before what they answer, it rests as its turn
/// ends, and is handed what waits for it.
void main() {
  withServerpod(
    'Units on a clock that steps back',
    (sessionBuilder, _) {
      group(
        'Given a coordinator, its server-reviewer, and its server-implementer that your "Read the docs" was typed into,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await world.chats.agents.sendToChat(
              implementer.chatId,
              'Read the docs',
            );
          });

          test(
            'when the clock steps back by 0.7 s, its turn on those words ends, and S79 is added for it, '
            'then S79 is handed to it.',
            () async {
              world.agentClock = () =>
                  DateTime.now().subtract(const Duration(milliseconds: 700));
              await world.endTurn(implementer);
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );

              final line = await world.watchWith(
                implementer,
                'unit S79 is yours',
              );

              expect(line, hasLength(1));
            },
          );

          test(
            'when the clock steps back by 2.4 s, its turn on those words ends, and S79 is added for it, '
            'then S79 is handed to it.',
            () async {
              world.agentClock = () =>
                  DateTime.now().subtract(const Duration(milliseconds: 2400));
              await world.endTurn(implementer);
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S79', 'The first'),
              );

              final line = await world.watchWith(
                implementer,
                'unit S79 is yours',
              );

              expect(line, hasLength(1));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
