import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/pause_world.dart';

void main() {
  withServerpod('Resume across its revival write', (builder, _) {
    group(
      'Given a paused chat whose resumed terminal waits for its revival to be written,',
      () {
        late PauseWorld world;
        late AgentView paused;
        late String resumed;
        late Completer<void> release;
        late Future<AgentView> resuming;
        setUpAll(() async {
          var armed = false;
          final writing = Completer<void>();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          world = await PauseWorld.start(
            builder,
            agentSessions: <T>(Future<T> Function(Session) action) async {
              if (armed && T == Chat) {
                armed = false;
                writing.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          (paused, _) = await world.pausedChat('review-resume-race');
          world.terminals.onRun = (address) {
            resumed = address;
            armed = true;
          };
          resuming = world.agents.resume(paused.chatId);
          await untilDone(writing.future, 'its revival\'s write begun');
          await hcHolds(
            world.agents.gateway,
            shows: (terminal) => terminal.address == resumed,
          );
        });

        group('when a late first launch joins before that write lands,', () {
          late List<String> running;
          late List<String> fleet;

          setUpAll(() async {
            final record = terminalRecord(
              't99',
              labels: {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${paused.chatId}',
              },
            );
            world.terminals.records['t99'] = record;
            world.core.terminals = world.terminals.records.values.toList();
            world.terminals.push('t99', 'created', record);
            await hcHolds(world.agents.gateway, address: 't99');
            release.complete();
            await resuming;
            await pumpEventQueue();
            await world.agents.gateway.get(resumed);
            await world.agents.gateway.get(resumed);
            running = [
              for (final terminal in world.agents.gateway.terminals.values)
                if (terminal.live &&
                    terminal.labels['ruddr.chat'] == '${paused.chatId}')
                  terminal.address,
            ];
            fleet = [
              for (final agent in world.agents.agents.values)
                if (agent.chatId == paused.chatId && agent.live) agent.id,
            ];
          });

          test('then only the kept agent runs after the revival.', () {
            expect(running, [resumed]);
          });

          test('then only the kept agent is in the fleet.', () {
            expect(fleet, [resumed]);
          });
        });
      },
    );

    group(
      'Given a paused chat whose resumed terminal waits for its revival to be written,',
      () {
        late PauseWorld world;
        late AgentView paused;
        late String resumed;
        late Completer<void> release;
        late Future<AgentView> resuming;
        setUpAll(() async {
          var armed = false;
          final writing = Completer<void>();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          world = await PauseWorld.start(
            builder,
            agentSessions: <T>(Future<T> Function(Session) action) async {
              if (armed && T == Chat) {
                armed = false;
                writing.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          (paused, _) = await world.pausedChat('review-resume-end');
          world.terminals.onRun = (address) {
            resumed = address;
            armed = true;
          };
          resuming = world.agents.resume(paused.chatId);
          await untilDone(writing.future, 'its revival\'s write begun');
          await hcHolds(
            world.agents.gateway,
            shows: (terminal) => terminal.address == resumed,
          );
        });

        group(
          'when a resync loses that terminal and hc goes away before the write lands,',
          () {
            late Chat stored;
            late AgentColumns shown;

            setUpAll(() async {
              world.terminals.records.remove(resumed);
              world.core.terminals = world.terminals.records.values.toList();
              final resynced = next<HcResync>(world.agents.gateway);
              world.core.push({
                'method': 'missed',
                'params': {
                  'seq': ++world.core.seq,
                  'terminals': world.core.terminals,
                },
              });
              await resynced;
              await world.core.down();
              await until(() => !world.agents.gateway.connected);
              release.complete();
              await resuming;
              stored = (await Chat.db.findById(
                builder.build(),
                paused.chatId,
              ))!;
              shown = world.stateOf(paused.chatId);
            });

            test('then the stored chat remembers the observed end.', () {
              expect(stored.agentState.endedAt, isNotNull);
            });

            test('then readers see that end while hc is unavailable.', () {
              expect(shown.endedAt, isNotNull);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
