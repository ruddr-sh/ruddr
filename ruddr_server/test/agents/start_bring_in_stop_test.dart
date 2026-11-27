import 'dart:async';
import 'dart:convert';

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

void main() {
  withServerpod(
    'A held agent before the startup snapshot',
    (builder, _) {
      group(
        'Given hc holds an idle Claude session that the restarting server has not read yet,',
        () {
          const session = '0b0e5d9c-5151-4a1a-8a1a-000000000003';
          late AgentService restarted;
          late FakeHcCore core;
          late FakeHcClient waiting;
          late OutsideProcess process;
          late String folder;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            folder = await homes.folder('already-in-the-app');
            final path = await homes.claudeSession(session, cwd: folder);
            // Only this scratch Python process can be signalled by the test.
            process = await OutsideProcess.start();
            await homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
              cwd: folder,
              status: 'idle',
            );
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            final terminals = FakeTerminals(core, outside: homes.sessions);
            AgentService server() => AgentService(
              gateway: HcGateway(
                socketPath: core.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
                minBackoff: const Duration(milliseconds: 10),
                maxBackoff: const Duration(milliseconds: 40),
              ),
              hooksDirectory: '/scratch/hooks',
              withSession: <T>(action) => action(builder.build()),
              outside: OutsideSessions(
                homes: {
                  AgentKind.claude: homes.claude,
                  AgentKind.codex: homes.codex,
                },
              ),
            );
            final earlier = server();
            addTearDown(earlier.close);
            await earlier.start();
            await until(() => earlier.gateway.connected);
            final agent = await earlier.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: folder),
            );
            await earlier.close();
            terminals.records[agent.id]!['pid'] = process.pid;
            terminals.label(agent.id, {
              'ruddr.session': session,
              'ruddr.transcript': path,
              'ruddr.s.$session': jsonEncode({
                'path': path,
                'source': 'startup',
                'at': DateTime.now().millisecondsSinceEpoch,
              }),
            });
            core.holdSubscribeReply = true;
            final subscribing = core.nextSubscriber();
            restarted = server();
            addTearDown(restarted.close);
            await restarted.start();
            waiting = await subscribing;
          });

          group('when bring-in with stop is requested before hc answers,', () {
            late bool stillRunning;
            late Object result;

            setUpAll(() async {
              final bringing = outcome(
                restarted.launch(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    stop: true,
                  ),
                ),
              );
              await Future.any<Object>([
                bringing,
                Future<void>.delayed(
                  const Duration(milliseconds: 100),
                ).then<Object>((_) => 'still waiting'),
              ]);
              core.holdSubscribeReply = false;
              waiting.drop();
              await until(() => restarted.gateway.connected);
              result = await bringing;
              stillRunning = process.running;
            });

            test('then the already-held session is refused.', () {
              expect(
                result,
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  anyOf(AgentErrorKind.invalid, AgentErrorKind.unavailable),
                ),
              );
            });

            test('then its existing agent is never signalled to stop.', () {
              expect(stillRunning, isTrue);
            });
          });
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
