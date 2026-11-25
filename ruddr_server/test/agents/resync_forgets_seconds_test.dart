import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// A resync's snapshot is the whole truth (SPEC §8.5, §12.4): what the
/// server kept for a terminal it doesn't list goes, as on its removal, so a
/// second agent stopped and then removed while hc was away is no stopped
/// second for good.
void main() {
  withServerpod('What a resync forgets', (builder, _) {
    group('Given two chats\' agents on one session, '
        'the later one stopped as a second, '
        'its terminal removed while hc was away,', () {
      const session = '17200000-0000-4000-8000-000000000001';
      late FakeHcCore core;
      late FakeTerminals terminals;
      late AgentService agents;
      late AgentView keeper;
      late AgentView second;

      /// What hc was asked to do to [address] to stop it, in order.
      List<String> stops(String address) => [
        for (final (method, params) in core.calls)
          if (params['terminal'] == address &&
              (method == 'terminal.kill' || method == 'terminal.rm'))
            method,
      ];

      setUpAll(() async {
        final homes = await OutsideHomes.create();
        final folder = await homes.folder('forgotten-second');
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          ),
          hooksDirectory: '/scratch/ruddr/hooks',
          withSession: <T>(action) => action(builder.build()),
        );
        addTearDown(agents.close);
        await agents.start();
        await until(() => agents.gateway.connected);
        keeper = await agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder),
        );
        second = await agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder),
        );
        terminals.label(keeper.id, {'ruddr.session': session});
        await agents.gateway.get(keeper.id);
        terminals.label(second.id, {'ruddr.session': session});
        await until(() => stops(second.id).isNotEmpty);
        await until(() => agents.rowOf(second.chatId)?.endedAt != null);
        // hc removes it while the server misses the event: the next
        // snapshot doesn't list it.
        terminals.records.remove(second.id);
        core.terminals = terminals.records.values.toList();
        final resynced = next<HcResync>(agents.gateway);
        core.push({
          'method': 'missed',
          'params': {'seq': ++core.seq, 'terminals': core.terminals},
        });
        await resynced;
      });

      test(
        'when a new terminal at that address reports the session for its chat, '
        'then it is stopped as a second too.',
        () async {
          final record = terminalRecord(
            second.id,
            labels: {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '${second.chatId}',
              'ruddr.session': session,
            },
          );
          terminals.records[second.id] = record;
          core.terminals = terminals.records.values.toList();
          terminals.push(second.id, 'created', record);
          // The created event precedes these answers, so any stop it sends
          // has gone out by the second.
          await agents.gateway.get(keeper.id);
          await agents.gateway.get(keeper.id);

          expect(stops(second.id), ['terminal.kill', 'terminal.kill']);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
