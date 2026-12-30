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
            await untilDone(writing.future, 'the first message\'s write begun');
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
        'Given an agent that has yet to give its first word, hc taking all it\'s asked to type,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              pasteHold: const Duration(seconds: 1),
            );
            agent = await world.launch();
          });

          group(
            'when you send it "First" and "Second", and it comes to rest,',
            () {
              late List<String> beforeItsWord;

              setUpAll(() async {
                await world.agents.sendToChat(agent.chatId, 'First');
                await world.agents.sendToChat(agent.chatId, 'Second');
                beforeItsWord = world.typedInto(agent.id);
                await world.status(agent.id, 'idle');
                await until(
                  () => world.typedInto(agent.id).length == 2,
                  what: 'both typed',
                );
              });

              test('then nothing was typed before its first word (S899).', () {
                expect(beforeItsWord, isEmpty);
              });

              test('then both are typed, in the order you sent them.', () {
                expect(world.typedInto(agent.id), ['First', 'Second']);
              });
            },
          );
        },
      );

      group(
        'Given a send to an agent at rest, which hc refuses as still starting, its answer not in the server yet,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Completer<void> release;
          late Future<Object?> sending;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await world.launch();
            await world.status(agent.id, 'idle');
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

          group('when it works and rests again before that refusal,', () {
            late Object? result;
            late List<String> attempts;

            setUpAll(() async {
              await world.status(agent.id, 'working');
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
