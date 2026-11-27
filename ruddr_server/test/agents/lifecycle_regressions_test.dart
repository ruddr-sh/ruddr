import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'agent_service_test.dart' show startedService, hooks, eventually;
import 'support/fake_terminals.dart';

void main() {
  withServerpod('Agent lifecycle races', (sessionBuilder, endpoints) {
    group('Given an agent belonging to a known chat,', () {
      late FakeHcCore core;
      late FakeTerminals terminals;
      late AgentService agents;
      late AgentView agent;

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        agents = await startedService(core, sessionBuilder);
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        agent = await agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
        );
        await until(() => agents.agents.containsKey(agent.id));
      });

      group(
        'when its chat label changes to an unknown chat and Stop is requested,',
        () {
          late bool remainedInFleet;
          late List<String> destructiveCalls;
          Object? failure;

          setUpAll(() async {
            final labels = {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '999999',
            };
            terminals.records[agent.id]!['labels'] = labels;
            terminals.push(agent.id, 'labels', {'labels': labels});
            await hcHolds(
              agents.gateway,
              address: agent.id,
              shows: (terminal) => terminal.labels['ruddr.chat'] == '999999',
            );
            remainedInFleet = agents.agents.containsKey(agent.id);
            try {
              await agents.stop(agent.id);
            } on AgentException catch (error) {
              failure = error;
            }
            destructiveCalls = [
              for (final (method, _) in core.calls)
                if (method == 'terminal.kill' || method == 'terminal.rm')
                  method,
            ];
          });

          test('then the fleet has removed the now unknown terminal.', () {
            expect(remainedInFleet, isFalse);
          });

          test(
            'then Stop refuses it without killing or removing the terminal.',
            () {
              expect(destructiveCalls, isEmpty);
              expect(
                failure,
                isA<AgentException>().having(
                  (e) => e.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              );
            },
          );
        },
      );
    });

    group('Given an ended chat whose terminal is already gone,', () {
      late FakeHcCore core;
      late Chat ended;
      final endedAt = DateTime.utc(2026, 11, 7, 10, 15);

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        ended = await Chat.db.insertRow(
          sessionBuilder.build(),
          withState(
            Chat(
              agentKind: AgentKind.claude,
              cwd: '/work/demo',
              createdAt: endedAt.subtract(const Duration(hours: 1)),
            ),
            AgentColumns(
              hcAddress: 't77',
              endedAt: endedAt,
            ),
          ),
        );
      });

      test(
        'when the core reconnects and the agent service restarts, '
        'then its stored end time and address remain unchanged.',
        () async {
          final first = await startedService(core, sessionBuilder);
          final resynced = next<HcResync>(first.gateway);
          await core.restart(seq: 0, terminals: []);
          await resynced;
          await first.close();
          await startedService(core, sessionBuilder);
          final after = await Chat.db.findById(
            sessionBuilder.build(),
            ended.id!,
          );

          expect(after!.agentState.endedAt, endedAt);
          expect(after.agentState.hcAddress, 't77');
        },
      );
    });

    group(
      'Given a newly launching agent that finishes before its launch reply,',
      () {
        late FakeHcCore core;
        late AgentService agents;
        late Directory folder;
        late Completer<void> releaseEnd;
        late Completer<void> endWaiting;
        late Completer<void> endWritten;

        setUpAll(() async {
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          await Chat.db.deleteWhere(
            sessionBuilder.build(),
            where: (row) => row.id.notEquals(null),
          );
          final terminals = FakeTerminals(core);
          terminals.onRun = (address) {
            final record = terminals.records[address]!;
            record['state'] = 'finished';
            terminals.push(address, 'finished', {
              'finished_ms': DateTime.now().millisecondsSinceEpoch,
              'exit_code': 0,
            });
          };
          releaseEnd = Completer<void>();
          endWaiting = Completer<void>();
          endWritten = Completer<void>();
          addTearDown(() {
            if (!releaseEnd.isCompleted) releaseEnd.complete();
          });
          final gateway = HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          );
          agents = AgentService(
            gateway: gateway,
            hooksDirectory: hooks,
            withSession: <T>(action) async {
              // Hold the end write raised synchronously by the finished event.
              final hold =
                  !endWaiting.isCompleted &&
                  gateway.terminals.values.any((terminal) => !terminal.live);
              if (hold) {
                endWaiting.complete();
                await releaseEnd.future;
              }
              final result = await action(sessionBuilder.build());
              if (hold) endWritten.complete();
              return result;
            },
          );
          await agents.start();
          addTearDown(agents.close);
          await until(() => agents.gateway.connected);
          folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
        });

        // Its record's moves go one at a time (S168): the launch's answer
        // is kept once its end's write lands.
        test(
          'when its end\'s write lands while the launch\'s answer waits behind it, '
          'then the stored chat retains both its address and its end time.',
          () async {
            final pending = agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
            );
            await endWaiting.future.timeout(hangAfter);
            releaseEnd.complete();
            await endWritten.future.timeout(hangAfter);
            final launched = await pending.timeout(hangAfter);
            final chat = await eventually(
              () => Chat.db.findById(sessionBuilder.build(), launched.chatId),
              (chat) => chat?.agentState.endedAt != null,
            );

            expect(chat!.agentState.hcAddress, launched.id);
            expect(chat.agentState.endedAt, isNotNull);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
