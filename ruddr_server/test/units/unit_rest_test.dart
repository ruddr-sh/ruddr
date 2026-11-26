import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart' show withAskAdded;
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A member whose turn has ended gets its next unit, even across a restart
/// (S207): its record, stored with an ask a server before S207 left open
/// whose turn is over, as chats 9 and 30 held theirs, rests once a later
/// ask of its lane is proven, and its next unit is handed to it.
void main() {
  withServerpod(
    'A member\'s next unit after a stuck ask',
    (sessionBuilder, _) {
      group(
        'Given a team whose server-implementer, reviewed by its server-reviewer, has a stored record that holds a message asked at 16:00 with no line known, its turn ended before hc answered, as chats 9 and 30 held theirs, the server started on it, and S79 added for it,',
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
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.restartServer(
              whileDown: () async {
                final chat = (await Chat.db.findById(
                  sessionBuilder.build(),
                  implementer.chatId,
                ))!;
                await Chat.db.updateRow(
                  sessionBuilder.build(),
                  withAskAdded(
                    chat,
                    (id) => m.AskRec(
                      id,
                      what: m.Typing.message,
                      terminal: implementer.agent.id,
                      at: DateTime.utc(2026, 11, 26, 16),
                      ended: true,
                    ),
                  ),
                  columns: (t) => [t.agentRecord],
                );
              },
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'The first'),
            );
          });

          group(
            'when its coordinator\'s message goes in, and its transcript shows it taken and its turn ended,',
            () {
              late List<String> line;

              setUpAll(() async {
                await world.chats.team.send(
                  coordinator.token,
                  'server-implementer',
                  'Look at S207 first',
                );
                await until(
                  () => world
                      .typedInto(implementer)
                      .contains('Look at S207 first'),
                );
                await world.endTurn(implementer);
                line = await world.watchWith(implementer, 'unit S79');
              });

              test('then the implementer is typed S79\'s line.', () {
                expect(line, [
                  'unit S79 is yours: The first · ruddr unit next',
                ]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
