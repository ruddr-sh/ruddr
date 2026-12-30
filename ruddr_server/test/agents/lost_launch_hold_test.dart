import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

/// A launch whose answer hc lost may still run (§12.3), so the session it
/// brings in stays held until hc settles it: never two agents on one
/// session (§8.5), whether or not the launch's wait for its terminal ended
/// the chat. Bringing it in again replays the launch in that chat, and the
/// first, should hc run it after all, is stopped.
void main() {
  withServerpod('A lost launch\'s session', (sessionBuilder, endpoints) {
    group(
      'Given a Claude session coming in whose launch hc takes but never answers,',
      () {
        const session = '58c266d9-2222-4111-8111-000000000001';
        late OutsideHomes homes;
        late String folder;
        late FakeHcCore core;
        late AgentService agents;
        late TimerGate answer;
        late TimerGate wait;
        late Map<String, Object?> firstRun;
        late Object? Function(String, Map<String, Object?>) normal;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          folder = await homes.folder('lost-launch');
          await homes.claudeSession(session, cwd: folder);
          await homes.claudeRuns(session);
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core, outside: homes.sessions);
          normal = core.onCall;
          var first = true;
          core.onCall = (method, params) {
            if (method == 'terminal.run' && first) {
              first = false;
              firstRun = Map.of(params);
              return FakeHcCore.noReply;
            }
            return normal(method, params);
          };
          answer = TimerGate(const Duration(hours: 1));
          wait = TimerGate(const Duration(hours: 2));
          agents = AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
              minBackoff: const Duration(milliseconds: 10),
              maxBackoff: const Duration(milliseconds: 40),
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            withSession: <T>(action) => action(sessionBuilder.build()),
            outside: OutsideSessions(
              homes: {
                AgentKind.claude: homes.claude,
                AgentKind.codex: homes.codex,
              },
            ),
            runTimeout: answer.delay,
            startLimit: wait.delay,
          );
          addTearDown(agents.close);
          await agents.start();
          await until(() => agents.gateway.connected);
        });

        group(
          'when its answer and its wait for the terminal both run out and it is brought in again,',
          () {
            late int chatId;
            late Object launched;
            late ChatItem? line;
            late List<AgentSession> offered;
            late Object again;

            setUpAll(() async {
              final launching = wait.run(
                () => answer.run(
                  () => _outcome(
                    agents.launch(
                      LaunchRequest(
                        kind: AgentKind.claude,
                        cwd: folder,
                        session: session,
                        stop: true,
                      ),
                    ),
                  ),
                ),
              );
              await until(
                () => core.calls.any((call) => call.$1 == 'terminal.run'),
              );
              chatId = int.parse(
                (firstRun['labels'] as Map)['ruddr.chat'] as String,
              );
              answer.fire();
              launched = await launching;
              await until(() => wait.pending);
              wait.fire();
              await until(() => agents.rowOf(chatId)?.endedAt != null);
              line = agents.bringLine(chatId);
              offered = await agents.sessions(AgentKind.claude, folder);
              again = await _outcome(
                agents.launch(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                  ),
                ),
              );
            });

            test('then the launch failed, its chat kept.', () {
              expect(
                launched,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  contains('chat $chatId stays'),
                ),
              );
            });

            test('then the session isn\'t offered to bring in again.', () {
              expect(offered, isEmpty);
            });

            test(
              'then its chat doesn\'t say the session can be brought in again.',
              () {
                expect(line, isNull);
              },
            );

            test(
              'then bringing it in again launches it again, in that chat.',
              () {
                expect(
                  again,
                  isA<AgentView>().having(
                    (agent) => agent.chatId,
                    'chatId',
                    chatId,
                  ),
                );
              },
            );

            group('and hc runs the first launch after all,', () {
              late List<AgentView> running;

              setUpAll(() async {
                final late =
                    (normal('terminal.run', firstRun) as Map)['address'];
                await until(
                  () => core.calls.any(
                    (call) =>
                        call.$1 == 'terminal.rm' && call.$2['terminal'] == late,
                  ),
                );
                await until(() => agents.agentOf(chatId)?.live ?? false);
                running = [
                  for (final agent in agents.agents.values)
                    if (agent.live) agent,
                ];
              });

              test('then one agent runs the session, in that chat.', () {
                expect(
                  [for (final agent in running) agent.chatId],
                  [chatId],
                );
              });
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
