import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// A test's wait for what hc's mirror holds of a terminal (S739): it counts
/// every state the mirror held from the moment it's called, so one held and
/// dropped between two looks counts too, as a label that has the server end
/// its terminal at once; and it never waits on for a terminal that's gone.
void main() {
  withServerpod(
    'A wait for what hc\'s mirror holds of a terminal',
    (sessionBuilder, _) {
      group('Given an agent on a terminal of hc\'s,', () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
        });

        test(
          'when hc tells it labelled "atlas" and, at once, removes it, and the mirror is waited on to hold that label, '
          'then the wait ends on the terminal as it was labelled.',
          () async {
            world.terminals
              ..label(agent.id, {'kind': 'atlas'})
              ..remove(agent.id);
            final held = await hcHolds(
              world.agents.gateway,
              address: agent.id,
              shows: (terminal) => terminal.labels['kind'] == 'atlas',
            );

            expect(
              (held.address, held.labels['kind']),
              (agent.id, 'atlas'),
            );
          },
        );

        test(
          'when hc removes it with no label told, and the mirror is waited on to hold one, '
          'then the wait fails, saying hc removed it first.',
          () async {
            world.terminals.remove(agent.id);
            final waited = await hcHolds(
              world.agents.gateway,
              address: agent.id,
              shows: (terminal) => terminal.labels['kind'] == 'atlas',
              what: 'its label',
            ).then<Object>((held) => held, onError: (Object error) => error);

            expect(
              waited,
              isA<StateError>().having(
                (error) => error.message,
                'message',
                'waited for its label, and hc removed it first',
              ),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
