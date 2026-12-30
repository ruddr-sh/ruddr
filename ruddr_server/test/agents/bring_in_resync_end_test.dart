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
  withServerpod('A replay ending through resync', (builder, _) {
    group('Given a stuck Claude chat whose replay waits to write its revival,', () {
      const session = '17190000-0000-4000-8000-000000000001';
      late FakeHcCore core;
      late FakeTerminals terminals;
      late AgentService agents;
      late Chat chat;
      late Future<BringInResult> replay;
      late Completer<void> writing;
      late String address;

      setUpAll(() async {
        final homes = await OutsideHomes.create();
        final folder = await homes.folder('removed-in-snapshot');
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
        // The first write after the replay's run: its revival (S168: its
        // record's move to run it again is written before it).
        terminals.onRun = (_) => nextWrite = writing;
        replay = agents.bringIn(
          LaunchRequest(kind: AgentKind.claude, cwd: folder, session: session),
        );
        await untilDone(entered.future, 'its revival\'s write begun');
        address = terminals.records.keys.single;
        await hcHolds(agents.gateway, address: address);
      });

      group(
        'when a missed snapshot omits its terminal and hc disconnects before the write lands,',
        () {
          late Chat stored;
          late AgentColumns shown;
          late bool absent;

          setUpAll(() async {
            // The finished and removed events were missed. The snapshot is
            // authoritative, and is received before hc becomes unavailable.
            terminals.records.clear();
            core.terminals = [];
            final resynced = next<HcResync>(agents.gateway);
            core.push({
              'method': 'missed',
              'params': {'seq': ++core.seq, 'terminals': core.terminals},
            });
            await resynced;
            absent = !agents.gateway.terminals.containsKey(address);
            await core.down();
            await until(() => !agents.gateway.connected);
            writing.complete();
            await replay;
            stored = (await Chat.db.findById(builder.build(), chat.id!))!;
            shown = agents.rowOf(chat.id!)!;
          });

          test(
            'then the durable chat is ended for the terminal the snapshot lost.',
            () {
              expect(absent, isTrue);
              expect(stored.agentState.hcAddress, address);
              expect(stored.agentState.endedAt, isNotNull);
            },
          );

          test('then readers see the end even while hc is unavailable.', () {
            expect(shown.endedAt, isNotNull);
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
