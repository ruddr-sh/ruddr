import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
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

void main() {
  withServerpod(
    'A replay known through its reply',
    (builder, _) {
      group(
        'Given a stuck chat whose replay answered with t50 but whose created event was missed and whose revival write waits,',
        () {
          const session = '17210000-0000-4000-8000-000000000001';
          const address = 't50';
          late FakeHcCore core;
          late FakeTerminals terminals;
          late AgentService agents;
          late Chat chat;
          late Future<BringInResult> replay;
          late Completer<void> writing;
          late bool inMirrorBeforeSnapshot;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            final folder = await homes.folder('reply-before-missed');
            await homes.claudeSession(session, cwd: folder);
            chat = await Chat.db.insertRow(
              builder.build(),
              withState(
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: folder,
                  createdAt: DateTime.utc(2026, 11, 8),
                  avatarSeed: 'held chat',
                  sessionId: session,
                ),
                AgentColumns(
                  launchUnanswered: true,
                  endedAt: DateTime.utc(2026, 11, 8, 0, 1),
                ),
              ),
            );
            core = await FakeHcCore.start();
            addTearDown(core.stop);
            terminals = FakeTerminals(core, outside: homes.sessions);
            final normal = core.onCall;
            core.onCall = (method, params) {
              if (method != 'terminal.run') return normal(method, params);
              final record = {
                ...terminalRecord(
                  address,
                  labels: (params['labels'] as Map).cast<String, String>(),
                ),
                'argv': params['argv'],
                'cwd': params['cwd'],
                'created_ms': DateTime.now().millisecondsSinceEpoch,
              };
              terminals.records[address] = record;
              core.terminals = [record];
              // Only the RPC reply arrives. The event channel missed created.
              return record;
            };
            Completer<void>? nextWrite;
            final entered = Completer<void>();
            agents = AgentService(
              gateway: HcGateway(
                socketPath: core.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
              ),
              hooksDirectory: '/scratch/ruddr/hooks',
              outside: OutsideSessions(
                homes: {
                  AgentKind.claude: homes.claude,
                  AgentKind.codex: homes.codex,
                },
              ),
              withSession: <T>(action) async {
                if (nextWrite case final release?) {
                  nextWrite = null;
                  entered.complete();
                  await release.future;
                }
                return action(builder.build());
              },
            );
            addTearDown(agents.close);
            await agents.start();
            await until(() => agents.gateway.connected);
            writing = Completer<void>();
            // The first write after the replay's run: its revival (S168:
            // its record's move to run it again is written before it).
            final running = core.onCall;
            core.onCall = (method, params) {
              if (method == 'terminal.run') nextWrite = writing;
              return running(method, params);
            };
            replay = agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            );
            // This write is reached only after terminal.run's answer arrived.
            await untilDone(entered.future, 'its revival\'s write begun');
            inMirrorBeforeSnapshot = agents.gateway.terminals.containsKey(
              address,
            );
          });

          group(
            'when the later missed snapshot omits t50 and hc disconnects before the write lands,',
            () {
              late Chat stored;
              late AgentColumns shown;

              setUpAll(() async {
                terminals.records.clear();
                core.terminals = [];
                // Created, finished and removed were all missed, but this
                // authoritative snapshot arrives after the successful reply.
                core.seq += 3;
                final resynced = next<HcResync>(agents.gateway);
                core.push({
                  'method': 'missed',
                  'params': {'seq': core.seq, 'terminals': core.terminals},
                });
                await resynced;
                await core.down();
                await until(() => !agents.gateway.connected);
                writing.complete();
                await replay;
                stored = (await Chat.db.findById(builder.build(), chat.id!))!;
                shown = agents.rowOf(chat.id!)!;
              });

              test(
                'then the durable chat ends for the terminal its reply named.',
                () {
                  expect(inMirrorBeforeSnapshot, isFalse);
                  expect(stored.agentState.hcAddress, address);
                  expect(stored.agentState.endedAt, isNotNull);
                },
              );

              test(
                'then readers see the end despite every terminal event being missed.',
                () {
                  expect(shown.endedAt, isNotNull);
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
