import 'dart:async';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/timer_gate.dart';

void main() {
  withServerpod('First task boundaries', (sessionBuilder, endpoints) {
    Future<FakeHcCore> newCore() async {
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      return core;
    }

    Future<String> folder() async {
      final directory = await Directory.systemTemp.createTemp('first-task.');
      addTearDown(() => directory.delete(recursive: true));
      return directory.path;
    }

    AgentService service(
      FakeHcCore core, {
      Duration attentionAfter = const Duration(seconds: 20),
      Duration firstTaskRetry = const Duration(milliseconds: 250),
    }) {
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/scratch/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        attentionAfter: attentionAfter,
        firstTaskRetry: firstTaskRetry,
      );
      addTearDown(agents.close);
      return agents;
    }

    List<(String, String)> sends(FakeHcCore core) => [
      for (final (method, params) in core.calls)
        if (method == 'terminal.send')
          (params['terminal'] as String, params['text'] as String),
    ];

    group(
      'Given a kept launch with a first task whose terminal has not appeared by the attention deadline,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late Chat kept;

        setUpAll(() async {
          core = await newCore();
          terminals = FakeTerminals(core);
          final appearance = TimerGate(const Duration(hours: 1));
          agents = service(core, attentionAfter: appearance.delay);
          await agents.start();
          await until(() => agents.gateway.connected);
          final normal = core.onCall;
          core.onCall = (method, params) {
            if (method != 'terminal.run') return normal(method, params);
            core.onCall = normal;
            core.subscribers.single.drop();
            return FakeHcCore.noReply;
          };
          await appearance.run(() async {
            try {
              await agents.launch(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: await folder(),
                  task: 'Check the notes',
                ),
              );
            } on AgentException {
              // S11 keeps this chat after the launch answer is lost.
            }
          });
          await until(() => core.connections >= 2 && agents.gateway.connected);
          kept = agents.chats.values.reduce((a, b) => a.id! > b.id! ? a : b);
          appearance.fire();
          await until(() => agents.rowOf(kept.id!)?.endedAt != null);
        });

        group('when hc finally reports its live terminal ready,', () {
          late List<(String, String)> typed;
          late AgentView? adopted;

          setUpAll(() async {
            final record = terminalRecord(
              't77',
              labels: {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${kept.id}',
              },
              status: {'state': 'idle'},
            );
            terminals.records['t77'] = record;
            core.terminals = [record];
            terminals.push('t77', 'created', record);
            await until(() => agents.agentOf(kept.id!) != null);
            // Marked going on disk first, then typed (§21).
            await until(() => sends(core).isNotEmpty);
            await agents.gateway.get('t77');
            adopted = agents.agentOf(kept.id!);
            typed = sends(core);
          });

          test('then the terminal joins the same kept chat.', () {
            expect((adopted?.id, adopted?.chatId), ('t77', kept.id));
          });

          test('then its first task is typed once on readiness.', () {
            expect(typed, [('t77', 'Check the notes')]);
          });
        });
      },
    );

    group(
      'Given a ready agent whose first task hc refused while the launch settles,',
      () {
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late AgentView agent;
        late TimerGate retry;

        setUpAll(() async {
          core = await newCore();
          terminals = FakeTerminals(core);
          retry = TimerGate(const Duration(hours: 1));
          agents = service(core, firstTaskRetry: retry.delay);
          await retry.run(agents.start);
          await until(() => agents.gateway.connected);
          agent = await agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: await folder(),
              task: 'Only for this chat',
            ),
          );
          terminals.refuseSend = 'unavailable';
          terminals.status(agent.id, 'idle');
          await until(() => retry.pending);
        });

        group('when the terminal becomes a stranger before the retry,', () {
          late List<(String, String)> typedAfterReassignment;
          late bool stillOwned;

          setUpAll(() async {
            terminals.label(agent.id, {'ruddr.chat': '999999'});
            await until(() => !agents.agents.containsKey(agent.id));
            stillOwned = agents.agents.containsKey(agent.id);
            terminals.refuseSend = null;
            core.calls.clear();
            retry.fire();
            // The retry resumes before this round trip; the core receives
            // both RPCs in order on the same socket.
            await Future<void>.delayed(Duration.zero);
            await agents.gateway.get(agent.id);
            typedAfterReassignment = sends(core);
          });

          test('then it leaves this server\'s fleet.', () {
            expect(stillOwned, isFalse);
          });

          test('then the pending task never types into the stranger.', () {
            expect(typedAfterReassignment, isEmpty);
          });
        });
      },
    );

    group('Given a first task whose accepted send reply is lost,', () {
      late FakeHcCore core;
      late FakeTerminals terminals;
      late AgentService agents;
      late AgentView agent;
      late List<String> accepted;

      setUpAll(() async {
        core = await newCore();
        terminals = FakeTerminals(core);
        agents = service(core);
        await agents.start();
        await until(() => agents.gateway.connected);
        agent = await agents.launch(
          LaunchRequest(
            kind: AgentKind.codex,
            cwd: await folder(),
            task: 'Run once',
          ),
        );
        accepted = [];
        final normal = core.onCall;
        core.onCall = (method, params) {
          final result = normal(method, params);
          if (method != 'terminal.send') return result;
          accepted.add(params['text'] as String);
          core.subscribers.single.drop();
          return FakeHcCore.noReply;
        };
      });

      group('when hc reconnects with the same ready terminal,', () {
        late List<String> deliveries;

        setUpAll(() async {
          final resynced = next<HcResync>(agents.gateway);
          terminals.status(agent.id, 'idle');
          await resynced;
          await agents.gateway.get(agent.id);
          deliveries = List.of(accepted);
        });

        test('then the first task is not sent a second time.', () {
          expect(deliveries, ['Run once']);
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
