import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// A pull of an agent's queue and the agent's lane (S57): what the server
/// types into the agent waits for the pull's end, and a pull waits for hc
/// to answer what went in before it.
void main() {
  withServerpod('A pull in the agent\'s lane', (sessionBuilder, _) {
    /// What hc typed into [agentId] in [world], in order.
    List<String> typedInto(ChatWorld world, String agentId) => [
      for (final (method, params) in world.core.calls)
        if (method == 'terminal.send' && params['terminal'] == agentId)
          params['text']! as String,
    ];

    /// Launches a Claude agent in [world] and reports it working.
    Future<AgentView> working(ChatWorld world) async {
      final agent = await world.launch();
      world.terminals.status(agent.id, 'working');
      await until(
        () =>
            world.agents.agents[agent.id]?.status?.state == AgentState.working,
      );
      return agent;
    }

    group(
      'Given a working Claude agent whose queue a pull holds, its work not done,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late Completer<void> pullDone;
        late Future<void> pull;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await working(world);
          pullDone = Completer<void>();
          pull = world.agents.pulling(agent.id, () => pullDone.future);
        });

        group('when you send "Next." meanwhile,', () {
          late List<String> typedDuring;
          late List<String> typedAfter;

          setUpAll(() async {
            final sent = world.agents.sendToChat(agent.chatId, 'Next.');
            // A send written before it would reach hc first.
            await world.agents.gateway.get(agent.id);
            typedDuring = typedInto(world, agent.id);
            pullDone.complete();
            await pull;
            await sent;
            typedAfter = typedInto(world, agent.id);
          });

          test('then hc gets nothing while the pull runs.', () {
            expect(typedDuring, isEmpty);
          });

          test('then it goes in once the pull ends.', () {
            expect(typedAfter, ['Next.']);
          });
        });
      },
    );

    group(
      'Given a working Claude agent, and hc holding its answer to your "Next.",',
      () {
        late ChatWorld world;
        late AgentView agent;
        late Completer<void> answer;
        late Future<void> sent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await working(world);
          answer = Completer<void>();
          world.terminals.answeringSend = (terminal, text) => answer.future;
          sent = world.agents.sendToChat(agent.chatId, 'Next.');
          await until(() => typedInto(world, agent.id).isNotEmpty);
        });

        test(
          'when a pull of its queue begins, '
          'then the pull runs only once hc answers "Next.".',
          () async {
            var ran = false;
            final pull = world.agents.pulling(agent.id, () async {
              ran = true;
            });
            await pumpEventQueue();
            final ranBefore = ran;
            answer.complete();
            await pull;
            await sent;

            expect((ranBefore, ran), (false, true));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
