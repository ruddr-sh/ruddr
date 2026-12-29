import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

void main() {
  withServerpod('Recovering a team member', (builder, _) {
    group(
      'Given a member start whose answer and terminal waits have expired,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late int chatId;
        late Map<String, Object?> pending;
        late Object? Function(String, Map<String, Object?>) normal;

        setUpAll(() async {
          final answer = TimerGate(const Duration(hours: 1));
          final arrival = TimerGate(AgentMachine.noTerminalAfter);
          world = await teamWorld(builder, runTimeout: answer.delay);
          coordinator = await coordinatorIn(world);
          normal = world.core.onCall;
          var captured = false;
          world.core.onCall = (method, params) {
            if (method == 'terminal.run') {
              pending = Map.of(params);
              captured = true;
              return FakeHcCore.noReply;
            }
            return normal(method, params);
          };
          final launch = arrival.run(
            () => answer.run(
              () => failureOf(
                () => world.team.start(
                  coordinator.token,
                  role: 'implementer',
                  name: 'parser',
                  task: 'Fix the parser',
                ),
              ),
            ),
          );
          await until(() => captured);
          answer.fire();
          await launch;
          chatId = int.parse(
            (pending['labels'] as Map)['ruddr.chat'] as String,
          );
          await until(() => arrival.pending);
          arrival.fire();
          await until(() => world.agents.rowOf(chatId)?.endedAt != null);
          world.core.onCall = normal;
        });

        group(
          'when the same name is requested before hc reports the first launch,',
          () {
            late Object? refusal;
            late List<int> live;

            setUpAll(() async {
              refusal = await failureOf(
                () => world.team.start(
                  coordinator.token,
                  role: 'implementer',
                  name: 'parser',
                  task: 'Fix the parser again',
                ),
              );
              final record = normal('terminal.run', pending) as Map;
              await until(
                () =>
                    world.agents.rowOf(chatId)?.hcAddress == record['address'],
              );
              live = [
                for (final chat in world.agents.chats.values)
                  if (chat.coordinatorChatId == coordinator.chatId &&
                      chat.memberName == 'parser' &&
                      (world.agents.agentOf(chat.id!)?.live ?? false))
                    chat.id!,
              ];
            });

            test('then the unanswered start still holds its name.', () {
              expect(refusal, isA<AgentException>());
            });

            test('then that team has only one live parser.', () {
              expect(live, [chatId]);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
