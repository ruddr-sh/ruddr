import 'package:ruddr_server/src/agents/agents_here.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';

/// Which agents this machine has reaches the apps as it changes, with their
/// chats open (A652): an agent added, or signed in, is in their lists at once.
void main() {
  withServerpod(
    'Which agents are here, as it changes',
    (builder, _) {
      group('Given an app following the chats of a PC with Claude alone,', () {
        late PauseWorld world;
        late Set<AgentKind> here;
        late List<ChatListEvent> told;

        /// The agents of the last event that told them.
        List<AgentDescriptor> agentsTold() =>
            told.lastWhere((event) => event.agents != null).agents!;

        setUp(() async {
          here = {AgentKind.claude};
          world = await PauseWorld.start(builder);
          world.agents.here = AgentsHere(
            has: (kind) => here.contains(kind),
            signedOut: () => const [],
          );
          world.list.agentsHereMoved();
          told = [];
          final following = world.list.watchList().listen(told.add);
          addTearDown(following.cancel);
          await until(() => told.isNotEmpty, what: 'the chats told');
        });

        test('when Codex is added, '
            'then the app is told that Codex is there.', () async {
          here.add(AgentKind.codex);
          world.list.agentsHereMoved();
          await until(
            () => told.any((event) => event.kind == ChatListEventKind.agents),
            what: 'the agents told',
          );

          expect(
            agentsTold()
                .singleWhere((agent) => agent.kind == AgentKind.codex)
                .here,
            isTrue,
          );
        });

        test(
          'when the machine is read again with the same agents, then Codex is added, '
          'then the app is told once.',
          () async {
            world.list.agentsHereMoved();
            here.add(AgentKind.codex);
            world.list.agentsHereMoved();
            await until(
              () => told.any((event) => event.kind == ChatListEventKind.agents),
              what: 'the agents told',
            );

            expect(
              told.where((event) => event.kind == ChatListEventKind.agents),
              hasLength(1),
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
