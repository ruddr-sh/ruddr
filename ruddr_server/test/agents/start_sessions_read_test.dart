import 'dart:async';

import 'package:command_server/src/agents/agent_service.dart';
import 'package:command_server/src/agents/outside_sessions.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/gateway.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// The server serves before its start has read the chat rows
/// (lib/server.dart): a session a chat holds is never free then, as right
/// after a restart (SPEC §8.5).
void main() {
  withServerpod(
    'A held session while the server starts',
    (sessionBuilder, _) {
      group('Given a Codex session an earlier server brought into a chat, '
          'that server now stopped,', () {
        const thread = '0b0e5d9c-5151-4a1a-8a1a-000000000001';
        late OutsideHomes homes;
        late String folder;
        late FakeHcCore core;

        AgentService server({
          WithSession? withSession,
        }) => AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            minBackoff: const Duration(milliseconds: 10),
            maxBackoff: const Duration(milliseconds: 40),
          ),
          hooksDirectory: '/srv/command/hooks',
          withSession:
              withSession ?? <T>(action) => action(sessionBuilder.build()),
          outside: OutsideSessions(
            claudeHome: homes.claude,
            codexHome: homes.codex,
          ),
        );

        setUpAll(() async {
          homes = await OutsideHomes.create();
          folder = await homes.folder('held-at-start');
          await homes.codexRollout(thread, cwd: folder);
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core);
          final earlier = server();
          addTearDown(earlier.close);
          await earlier.start();
          await until(() => earlier.gateway.connected);
          final agent = await earlier.launch(
            LaunchRequest(kind: AgentKind.codex, cwd: folder, session: thread),
          );
          await until(() => earlier.agents.containsKey(agent.id));
          await earlier.close();
        });

        group(
          'when the bring-in lists the folder\'s sessions and brings that one in '
          'while a restarted server\'s start still reads the chats,',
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
              await reading.future;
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

            test('then bringing it in is refused as invalid.', () {
              expect(
                brought,
                isA<AgentException>().having(
                  (e) => e.kind,
                  'kind',
                  AgentErrorKind.invalid,
                ),
              );
            });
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
