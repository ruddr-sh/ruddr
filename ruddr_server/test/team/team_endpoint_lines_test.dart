import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../hc/support/waits.dart';
import 'support/team_support.dart';

/// The one line `ruddr agent start` and `ruddr agent send` print, as the
/// team endpoint gives it to the CLI (SPEC §20): the name, then the chat
/// the call acted on, which the call's team line takes.
void main() {
  withServerpod('The team calls\' lines', (builder, endpoints) {
    group('Given a coordinator, its team served by the endpoints,', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await teamWorld(builder);
        RuddrServices.team = world.team;
        addTearDown(() => RuddrServices.team = null);
        coordinator = await coordinatorIn(world);
      });

      group('when it starts an implementer and sends it a message,', () {
        late String started;
        late int member;
        late String sent;

        setUpAll(() async {
          started = await endpoints.team.start(
            builder,
            coordinator.token,
            'implementer',
            null,
            null,
            'Fix the parser',
          );
          member = memberNamed(world, coordinator.chatId, 'implementer').id!;
          await until(() => world.agents.agentOf(member) != null);
          sent = await endpoints.team.send(
            builder,
            coordinator.token,
            'implementer',
            'Run the tests',
          );
        });

        test('then the start\'s line gives the member\'s name and chat.', () {
          expect(started, 'started implementer, chat $member');
        });

        test(
          'then the send\'s line gives the name and the chat it went to.',
          () {
            expect(sent, 'sent to implementer, chat $member');
          },
        );
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
