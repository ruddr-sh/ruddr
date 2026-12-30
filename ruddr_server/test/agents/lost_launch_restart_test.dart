import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

void main() {
  withServerpod(
    'An uncertain launch across a restart',
    (builder, _) {
      group(
        'Given a Claude resume whose answer and terminal appearance both timed out,',
        () {
          const session = '58c266d9-3333-4111-8111-000000000001';
          late OutsideHomes homes;
          late String folder;
          late FakeHcCore core;
          late AgentService first;
          late Map<String, Object?> firstRun;
          late Object? Function(String, Map<String, Object?>) normal;
          late int chatId;

          AgentService server() => AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            withSession: <T>(action) => action(builder.build()),
            outside: OutsideSessions(
              homes: {
                AgentKind.claude: homes.claude,
                AgentKind.codex: homes.codex,
              },
            ),
            runTimeout: const Duration(hours: 1),
            startLimit: const Duration(hours: 2),
          );

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('restart-lost-launch');
            await homes.claudeSession(session, cwd: folder);
            await homes.claudeRuns(session);
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            FakeTerminals(core, outside: homes.sessions);
            normal = core.onCall;
            var holdFirst = true;
            core.onCall = (method, params) {
              if (method == 'terminal.run' && holdFirst) {
                holdFirst = false;
                firstRun = Map.of(params);
                return FakeHcCore.noReply;
              }
              return normal(method, params);
            };
            first = server();
            addTearDown(first.close);
            await first.start();
            await until(() => first.gateway.connected);
            final answer = TimerGate(const Duration(hours: 1));
            final appearance = TimerGate(const Duration(hours: 2));
            final launching = appearance.run(
              () => answer.run(
                () => outcome(
                  first.launch(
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
            answer.fire();
            await launching;
            await until(() => appearance.pending);
            appearance.fire();
            chatId = int.parse(
              (firstRun['labels'] as Map)['ruddr.chat'] as String,
            );
            await until(() => first.rowOf(chatId)?.endedAt != null);
            // The persisted ended row must be visible before starting its reader.
            while ((await Chat.db.findById(
                  builder.build(),
                  chatId,
                ))?.agentState.endedAt ==
                null) {
              await Future<void>.delayed(const Duration(milliseconds: 1));
            }
          });

          group(
            'when the server restarts before hc reports the launch and the session is brought in again, '
            'and hc then runs the first launch,',
            () {
              late AgentService restarted;
              late List<AgentSession> offered;
              late Object retry;
              late List<int> writers;
              late ChatItem? line;

              setUpAll(() async {
                await first.close();
                restarted = server();
                addTearDown(restarted.close);
                await restarted.start();
                await until(() => restarted.gateway.connected);
                offered = await restarted.sessions(AgentKind.claude, folder);
                line = restarted.bringLine(chatId);
                retry = await outcome(
                  restarted.launch(
                    LaunchRequest(
                      kind: AgentKind.claude,
                      cwd: folder,
                      session: session,
                    ),
                  ),
                );
                final late =
                    (normal('terminal.run', firstRun) as Map)['address'];
                await until(
                  () => core.calls.any(
                    (call) =>
                        call.$1 == 'terminal.rm' && call.$2['terminal'] == late,
                  ),
                );
                await until(() => restarted.agentOf(chatId)?.live ?? false);
                writers = [
                  for (final agent in restarted.agents.values)
                    if (agent.live) agent.chatId,
                ];
              });

              test(
                'then the session remains held and is not offered again.',
                () {
                  expect(offered, isEmpty);
                  expect(line, isNull);
                },
              );

              test(
                'then the retry launches it again in that chat, and one agent runs the session.',
                () {
                  expect(writers, [chatId]);
                  expect(
                    retry,
                    isA<AgentView>().having(
                      (agent) => agent.chatId,
                      'chatId',
                      chatId,
                    ),
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

Future<Object> outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
