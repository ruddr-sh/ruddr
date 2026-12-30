import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/held_stops.dart' show HeldWrites;
import 'support/pause_world.dart';

void main() {
  withServerpod('Held sends at the lane boundary', (builder, _) {
    group('Given a paused chat whose first held insert has not completed,', () {
      late PauseWorld world;
      late AgentView paused;
      late Completer<void> release;
      late Future<bool> first;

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
            if (armed && T == HeldMessage) {
              armed = false;
              writing.complete();
              await release.future;
            }
            return action(builder.build());
          },
        );
        (paused, _) = await world.pausedChat('review-held-order');
        armed = true;
        first = world.agents.sendToChat(paused.chatId, 'First');
        await untilDone(writing.future, 'the first message\'s write begun');
      });

      group(
        'when a second send arrives and the agent becomes ready before the first insert completes,',
        () {
          late List<String> sent;

          setUpAll(() async {
            await world.agents.sendToChat(paused.chatId, 'Second');
            final resumed = await world.readyResumed(paused);
            await pumpEventQueue();
            release.complete();
            await first;
            await until(() => world.typedInto(resumed.id).length >= 2);
            sent = world.typedInto(resumed.id);
          });

          test('then the first message is typed before the second.', () {
            expect(sent, ['First', 'Second']);
          });
        },
      );
    });

    group(
      'Given two held messages and hc still answering the first typing,',
      () {
        late PauseWorld world;
        late AgentView paused;
        late Completer<void> reply;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (paused, _) = await world.pausedChat('review-cancel-second');
          reply = Completer<void>();
          addTearDown(() {
            if (!reply.isCompleted) reply.complete();
          });
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' && params['text'] == 'First') {
              await reply.future;
            }
            return answer(method, params);
          };
          await world.agents.sendToChat(paused.chatId, 'First');
          await world.agents.sendToChat(paused.chatId, 'Second');
          final resumed = await world.readyResumed(paused);
          await until(() => world.typedInto(resumed.id).contains('First'));
        });

        group(
          'when you cancel the second message before it is marked going,',
          () {
            late Object? failure;
            late List<(String, HeldState)> held;

            setUpAll(() async {
              final second = world.agents
                  .heldOf(paused.chatId)
                  .singleWhere(
                    (item) => item.text == 'Second',
                  );
              failure = await world.agents
                  .cancelHeld(paused.chatId, second.id)
                  .then<Object?>((_) => null, onError: (Object e) => e);
              held = await heldOnDisk(builder, paused.chatId);
            });

            test('then cancellation succeeds.', () {
              expect(failure, isNull);
            });

            test('then only the first message remains on disk.', () {
              expect(held, [('First', HeldState.going)]);
            });
          },
        );
      },
    );

    group(
      'Given an agent that hc just typed your held "First" into, the server yet to keep that it did,',
      () {
        late HeldWrites writes;
        late PauseWorld world;
        late AgentView agent;
        late ({Future<void> reached, void Function() release}) keeping;

        setUpAll(() async {
          writes = HeldWrites(builder);
          world = await PauseWorld.start(builder, agentSessions: writes.call);
          final (paused, _) = await world.pausedChat('second-as-first-is-kept');
          final typed = Completer<void>();
          world.terminals.answeringSend = (terminal, text) {
            if (text != 'First' || typed.isCompleted) return;
            keeping = writes.hold<HeldMessage>();
            typed.complete();
          };
          await world.agents.sendToChat(paused.chatId, 'First');
          agent = await world.readyResumed(paused);
          await untilDone(typed.future, 'hc typing "First"');
          await untilDone(keeping.reached, 'the server keeping it');
          await until(
            () => world.agents
                .recordOf(agent.chatId)!
                .liveAsks
                .any(
                  (it) =>
                      it.what == m.Typing.held && it.phase == m.AskPhase.typed,
                ),
            what: 'its record told',
          );
        });

        group(
          'when you send it "Second", which its record takes once "First" is kept,',
          () {
            late List<String> typed;

            setUpAll(() async {
              final taking = writes.hold<Chat>();
              final second = world.agents.sendToChat(agent.chatId, 'Second');
              await untilDone(taking.reached, 'its record taking "Second"');
              keeping.release();
              await until(
                () => world.agents.waitingCount(agent.chatId) == 0,
                what: '"First" kept',
              );
              taking.release();
              await second;
              await until(
                () => world.typedInto(agent.id).length >= 2,
                what: '"Second" typed',
              );
              typed = world.typedInto(agent.id);
            });

            test('then "Second" is typed after "First".', () {
              expect(typed, ['First', 'Second']);
            });
          },
        );
      },
    );

    group(
      'Given "First", "Second" and "Third" held for an agent, and "First" being marked as going in,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late ({Future<void> reached, void Function() release}) marking;

        setUp(() async {
          final writes = HeldWrites(builder);
          world = await PauseWorld.start(builder, agentSessions: writes.call);
          final (paused, _) = await world.pausedChat('cancel-as-marked');
          for (final text in ['First', 'Second', 'Third']) {
            await world.agents.sendToChat(paused.chatId, text);
          }
          marking = writes.hold<HeldMessage>();
          agent = await world.readyResumed(paused);
          await untilDone(marking.reached, 'the mark\'s write begun');
        });

        test(
          'when you cancel "First" then, '
          'then "Second" and "Third" go in, in that order.',
          () async {
            final first = world.agents.heldOf(agent.chatId).first;
            await world.agents.cancelHeld(agent.chatId, first.id);
            marking.release();
            await until(
              () => world.typedInto(agent.id).length >= 2,
              what: 'the two behind it typed',
            );

            expect(world.typedInto(agent.id), ['Second', 'Third']);
          },
        );

        test(
          'when you cancel all three then, '
          'then none goes in, and its record waits for no answer to typing one.',
          () async {
            for (final held in world.agents.heldOf(agent.chatId)) {
              await world.agents.cancelHeld(agent.chatId, held.id);
            }
            marking.release();
            await until(
              () => !world.agents
                  .recordOf(agent.chatId)!
                  .liveAsks
                  .any(
                    (it) =>
                        it.what == m.Typing.held &&
                        it.phase == m.AskPhase.asked,
                  ),
              what: 'its record told that nothing went in',
            );

            expect(world.typedInto(agent.id), isEmpty);
          },
        );
      },
    );

    group(
      'Given a new chat without a first task whose agent is still starting,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          agent = await world.launch();
        });

        group('when you send its first message before readiness,', () {
          late Object? outcome;
          late List<(String, HeldState)> held;

          setUpAll(() async {
            outcome = await world.agents
                .sendToChat(agent.chatId, 'Start here')
                .then<Object?>((value) => value, onError: (Object e) => e);
            held = await heldOnDisk(builder, agent.chatId);
          });

          test('then the send reports that it waits.', () {
            expect(outcome, isTrue);
          });

          test('then the message waits on disk for readiness.', () {
            expect(held, [('Start here', HeldState.waiting)]);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
