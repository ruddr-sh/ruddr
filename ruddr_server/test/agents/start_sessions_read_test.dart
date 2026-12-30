import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/brought_in.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// The server serves before its start has read the chat rows
/// (lib/server.dart): a session a chat holds is never free then, as right
/// after a restart (SPEC §8.5).
void main() {
  withServerpod(
    'A held session while the server starts',
    (sessionBuilder, _) {
      group('Given a stopped server whose chat holds a Codex session,', () {
        const thread = '0b0e5d9c-5151-4a1a-8a1a-000000000001';
        late OutsideHomes homes;
        late String folder;
        late FakeHcCore core;
        late AgentView held;

        AgentService server({
          WithSession? withSession,
        }) => AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
            minBackoff: const Duration(milliseconds: 10),
            maxBackoff: const Duration(milliseconds: 40),
          ),
          hooksDirectory: '/srv/ruddr/hooks',
          withSession:
              withSession ?? <T>(action) => action(sessionBuilder.build()),
          outside: OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
          ),
        );

        setUpAll(() async {
          homes = await OutsideHomes.create();
          folder = await homes.folder('held-at-start');
          await homes.codexRollout(thread, cwd: folder);
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core, outside: homes.sessions);
          final earlier = server();
          addTearDown(earlier.close);
          await earlier.start();
          await until(() => earlier.gateway.connected);
          held = await codexComesIn(
            earlier,
            homes,
            LaunchRequest(kind: AgentKind.codex, cwd: folder, session: thread),
          );
          await until(() => earlier.agents.containsKey(held.id));
          await earlier.close();
        });

        group(
          'when sessions are listed and that session is launched before the restarted server reads its chats,',
          () {
            late Object listed;
            late Object brought;

            setUpAll(() async {
              final reading = Completer<void>();
              final release = Completer<void>();
              var hold = true;
              final restarted = server(
                withSession: <T>(action) async {
                  final result = await action(sessionBuilder.build());
                  if (hold && result is List<Chat>) {
                    hold = false;
                    reading.complete();
                    await release.future;
                  }
                  return result;
                },
              );
              addTearDown(restarted.close);
              final starting = restarted.start();
              await untilDone(
                reading.future,
                'the restarted server\'s read of its chats',
              );
              final listing = _outcome(
                restarted.sessions(AgentKind.codex, folder),
              );
              final bringing = _outcome(
                restarted.launch(
                  LaunchRequest(
                    kind: AgentKind.codex,
                    cwd: folder,
                    session: thread,
                  ),
                ),
              );
              release.complete();
              await starting;
              listed = await listing;
              brought = await bringing;
            });

            test('then the list doesn\'t offer the held session.', () {
              expect(
                [
                  for (final session in listed as List<AgentSession>)
                    session.id,
                ],
                isNot(contains(thread)),
              );
            });

            test(
              'then bringing it in finds it in its chat, its agent there.',
              () {
                expect(
                  brought,
                  isA<AgentView>()
                      .having((agent) => agent.id, 'id', held.id)
                      .having((agent) => agent.chatId, 'chatId', held.chatId),
                );
              },
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
