@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/losing_proxy.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';

/// A launch whose answer the real hc sent and the server never got (SPEC
/// §12.3), on a scratch core of the test's own behind a proxy that loses
/// it, Claude played from its kit's recorded launch (S183; test/contract):
/// `dart test -P hc`.
void main() {
  final claude = Player(Kit.named('claude'));

  withServerpod(
    'A launch hc ran on a scratch core',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given a scratch core with Claude played from its recorded launch, reached through a proxy that loses the answer to the first launch with its connection,',
        () {
          late ScratchCore core;
          late LosingProxy proxy;
          late AgentService agents;

          setUpAll(() async {
            core = await ScratchCore.start();
            addTearDown(core.stop);
            await claude.onPath(core, 'claude', 'terminal/launch.jsonl');
            proxy = await LosingProxy.start(core.socketPath);
            addTearDown(proxy.stop);
            agents = AgentService(
              gateway: HcGateway(
                socketPath: proxy.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
                minBackoff: const Duration(milliseconds: 50),
                maxBackoff: const Duration(milliseconds: 500),
              ),
              hooksDirectory: '${Directory.current.path}/hooks',
              withSession: <T>(action) => action(sessionBuilder.build()),
            );
            await agents.start();
            addTearDown(agents.close);
            await until(() => agents.gateway.connected);
          });

          group('when Claude is launched and the server reconnects,', () {
            late Object? failure;
            late Chat chat;
            late AgentView? agent;
            late List<String> terminalsOfTheChat;

            setUpAll(() async {
              try {
                await agents.launch(
                  LaunchRequest(kind: AgentKind.claude, cwd: core.home),
                );
                failure = null;
              } catch (error) {
                failure = error;
              }
              await proxy.lost;
              chat = (await Chat.db.find(
                sessionBuilder.build(),
              )).reduce((a, b) => a.id! > b.id! ? a : b);
              final deadline = DateTime.now().add(const Duration(seconds: 30));
              while (agents.agentOf(chat.id!)?.status?.state !=
                      AgentState.idle &&
                  DateTime.now().isBefore(deadline)) {
                await Future<void>.delayed(const Duration(milliseconds: 50));
              }
              agent = agents.agentOf(chat.id!);
              while ((await Chat.db.findById(
                    sessionBuilder.build(),
                    chat.id!,
                  ))?.agentState.hcAddress ==
                  null) {
                if (DateTime.now().isAfter(deadline)) break;
                await Future<void>.delayed(const Duration(milliseconds: 50));
              }
              chat = (await Chat.db.findById(
                sessionBuilder.build(),
                chat.id!,
              ))!;
              // The core's own snapshot after the reconnect.
              terminalsOfTheChat = [
                for (final terminal in agents.gateway.terminals.values)
                  if (terminal.labels['ruddr.chat'] == '${chat.id}')
                    terminal.address,
              ];
            });

            test(
              'then the launch fails as unavailable, saying the chat stays for its agent.',
              () {
                final error = failure as AgentException;

                expect(error.kind, AgentErrorKind.unavailable);
                expect(
                  error.message,
                  endsWith(
                    '; chat ${chat.id} stays, and its agent joins it once hc '
                    'reports it',
                  ),
                );
              },
            );

            test('then hc ran one terminal for the chat.', () {
              expect(terminalsOfTheChat, hasLength(1));
            });

            test(
              'then that terminal is the chat\'s agent, ready, and the row records it.',
              () {
                expect(
                  (agent?.id, agent?.status?.state, chat.agentState.hcAddress),
                  (
                    terminalsOfTheChat.single,
                    AgentState.idle,
                    terminalsOfTheChat.single,
                  ),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
