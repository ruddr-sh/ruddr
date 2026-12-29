import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Holding order through storage and refusals',
    (builder, _) {
      group(
        'Given two held sends received in the same millisecond whose inserts complete in reverse order,',
        () {
          late PauseWorld before;
          late AgentView paused;

          setUpAll(() async {
            final clock = DateTime.now().toUtc();
            final writing = Completer<void>();
            final release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            var armed = false;
            before = await PauseWorld.start(
              builder,
              now: () => clock,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (armed && T == HeldMessage) {
                  armed = false;
                  writing.complete();
                  await release.future;
                }
                return action(builder.build());
              },
            );
            (paused, _) = await before.pausedChat('review-durable-order');
            before.terminals.refuseRun = 'spawn_failed';
            armed = true;
            final first = before.agents.sendToChat(paused.chatId, 'First');
            await writing.future;
            await before.agents.sendToChat(paused.chatId, 'Second');
            release.complete();
            await first;
            await until(() => !before.stateOf(paused.chatId).resuming);
            await before.close();
            before.terminals.refuseRun = null;
          });

          group('when the server restarts and their agent becomes ready,', () {
            late List<String> typed;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              final resumed = await after.readyResumed(paused);
              await until(() => after.typedInto(resumed.id).length == 2);
              typed = after.typedInto(resumed.id);
            });

            test('then they are typed in their receipt order.', () {
              expect(typed, ['First', 'Second']);
            });
          });
        },
      );

      group(
        'Given an unreported agent whose first send awaits a still-starting refusal,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Completer<void> release;
          late Future<bool> first;
          late List<String> successful;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              pasteHold: const Duration(seconds: 1),
            );
            agent = await world.launch();
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            final answer = world.core.onCall;
            successful = [];
            final refusing = <String>{'First', 'Second'};
            world.core.onCall = (method, params) async {
              if (method == 'terminal.send') {
                if (refusing.remove(params['text'])) {
                  if (params['text'] == 'First') await release.future;
                  throw FakeHcError('unavailable', 'still starting');
                }
                successful.add(params['text']! as String);
              }
              return answer(method, params);
            };
            first = world.agents.sendToChat(agent.chatId, 'First');
            await until(() => world.typedInto(agent.id).contains('First'));
          });

          group(
            'when a second message arrives before that refusal and the agent then becomes ready,',
            () {
              late List<String> delivered;
              late List<String> attempts;

              setUpAll(() async {
                await world.agents.sendToChat(agent.chatId, 'Second');
                release.complete();
                await first;
                final beforeReady = world.typedInto(agent.id).length;
                await world.status(agent.id, 'idle');
                await until(() => successful.length == 2);
                delivered = List.of(successful);
                attempts = world
                    .typedInto(agent.id)
                    .skip(beforeReady)
                    .take(2)
                    .toList();
              });

              test('then both messages are delivered in receipt order.', () {
                expect(attempts, ['First', 'Second']);
                expect(delivered, ['First', 'Second']);
              });
            },
          );
        },
      );

      group(
        'Given a send refused as still starting whose answer has not reached the server,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Completer<void> release;
          late Future<Object?> sending;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await world.launch();
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            final answer = world.core.onCall;
            var first = true;
            world.core.onCall = (method, params) async {
              if (method == 'terminal.send' && first) {
                first = false;
                await release.future;
                throw FakeHcError('unavailable', 'still starting');
              }
              return answer(method, params);
            };
            sending = world.agents
                .sendToChat(agent.chatId, 'First')
                .then<Object?>((v) => v, onError: (Object e) => e);
            await until(() => world.typedInto(agent.id).isNotEmpty);
          });

          group('when readiness reaches the server before that refusal,', () {
            late Object? result;
            late List<String> attempts;

            setUpAll(() async {
              await world.status(agent.id, 'idle');
              release.complete();
              result = await sending;
              try {
                await until(() => world.typedInto(agent.id).length == 2);
              } on TimeoutException {
                // Capture a message lost between the refusal and readiness.
              }
              attempts = world.typedInto(agent.id);
            });

            test('then the call reports its message held instead of lost.', () {
              expect(result, isTrue);
            });

            test(
              'then the held message is delivered after the refused attempt.',
              () {
                expect(attempts, ['First', 'First']);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
