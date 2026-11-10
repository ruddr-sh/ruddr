import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/pause_world.dart';

void release(Completer<void> gate) {
  if (!gate.isCompleted) gate.complete();
}

void main() {
  withServerpod(
    'Resume and done share held messages',
    (builder, _) {
      group(
        'Given an idle coordinator with "Ask @reviewer first" and "Second" waiting on its paused reviewer, whose revival row is written but whose resume has not finished,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late Chat reviewer;
          late String resumed;
          late Completer<void> finishResume;
          late Future<AgentView> resuming;

          setUpAll(() async {
            var armed = false;
            final writingPause = Completer<void>();
            finishResume = Completer<void>();
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (armed && T == ChatPause) {
                  armed = false;
                  writingPause.complete();
                  await finishResume.future;
                }
                return action(builder.build());
              },
            );
            addTearDown(() => release(finishResume));
            coordinator = await world.launch();
            await world.status(coordinator.id, 'idle');
            reviewer = await world.pausedMember(
              coordinator,
              name: 'reviewer',
              session: 'done-after-row',
            );
            world.terminals.onRun = (address) {
              resumed = address;
              armed = true;
            };
            await world.agents.sendToChat(
              coordinator.chatId,
              'Ask @reviewer first',
            );
            await world.agents.sendToChat(coordinator.chatId, 'Second');
            resuming = world.agents.resume(reviewer.id!);
            await writingPause.future;
          });

          group(
            'when done arrives after the revival write and the resume finishes while hc has not answered the first send,',
            () {
              late List<String> beforeAnswer;
              late List<String> typed;

              setUpAll(() async {
                final sending = Completer<void>();
                final answer = Completer<void>();
                addTearDown(() => release(answer));
                final normal = world.core.onCall;
                world.core.onCall = (method, params) async {
                  if (method == 'terminal.send' &&
                      params['terminal'] == coordinator.id &&
                      !sending.isCompleted) {
                    sending.complete();
                    await answer.future;
                  }
                  return normal(method, params);
                };
                final ready = world.agents.readyChats.firstWhere(
                  (id) => id == reviewer.id,
                );
                await world.status(resumed, 'done');
                await sending.future;
                finishResume.complete();
                await resuming;
                await ready;
                beforeAnswer = world.typedInto(coordinator.id);
                answer.complete();
                await untilHeld(builder, coordinator.chatId, [
                  ('Ask @reviewer first', HeldState.typed),
                  ('Second', HeldState.typed),
                ]);
                await until(
                  () => world.agents.waitingCount(coordinator.chatId) == 0,
                );
                typed = world.typedInto(coordinator.id);
              });

              test(
                'then the second wake leaves only the first send awaiting hc.',
                () {
                  expect(beforeAnswer, ['Ask @reviewer first']);
                },
              );

              test('then hc takes both messages once, in receipt order.', () {
                expect(typed, ['Ask @reviewer first', 'Second']);
              });
            },
          );
        },
      );

      group(
        'Given an idle coordinator with "Ask @reviewer first" and "Second" waiting on its paused reviewer, whose revival write is held,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late Chat reviewer;
          late String resumed;
          late Completer<void> writeRevival;
          late Completer<void> finishResume;
          late Completer<void> writingPause;
          late Completer<void> writeGoing;
          late Completer<void> writingGoing;
          late Future<AgentView> resuming;
          var holdGoing = false;

          setUpAll(() async {
            var holdRevival = false;
            var holdPause = false;
            final writingRevival = Completer<void>();
            writeRevival = Completer<void>();
            finishResume = Completer<void>();
            writingPause = Completer<void>();
            writeGoing = Completer<void>();
            writingGoing = Completer<void>();
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              agentSessions: <T>(Future<T> Function(Session) action) async {
                if (holdRevival && T == Chat) {
                  holdRevival = false;
                  writingRevival.complete();
                  await writeRevival.future;
                } else if (holdPause && T == ChatPause) {
                  holdPause = false;
                  writingPause.complete();
                  await finishResume.future;
                } else if (holdGoing && T == HeldMessage) {
                  holdGoing = false;
                  writingGoing.complete();
                  await writeGoing.future;
                }
                return action(builder.build());
              },
            );
            addTearDown(() {
              release(writeRevival);
              release(finishResume);
              release(writeGoing);
            });
            coordinator = await world.launch();
            await world.status(coordinator.id, 'idle');
            reviewer = await world.pausedMember(
              coordinator,
              name: 'reviewer',
              session: 'done-both-sides',
            );
            world.terminals.onRun = (address) {
              resumed = address;
              holdRevival = true;
              holdPause = true;
            };
            await world.agents.sendToChat(
              coordinator.chatId,
              'Ask @reviewer first',
            );
            await world.agents.sendToChat(coordinator.chatId, 'Second');
            resuming = world.agents.resume(reviewer.id!);
            await writingRevival.future;
            await until(() => world.agents.agents.containsKey(resumed));
          });

          group(
            'when done arrives before and after the revival write, the resume finishes while the first going mark waits, and "Third" arrives before hc answers that send,',
            () {
              late List<String> beforeRevival;
              late List<String> beforeGoing;
              late List<String> beforeAnswer;
              late List<String> typed;

              setUpAll(() async {
                await world.status(resumed, 'done');
                beforeRevival = world.typedInto(coordinator.id);
                await world.status(resumed, 'working');
                writeRevival.complete();
                await writingPause.future;

                final sending = Completer<void>();
                final answer = Completer<void>();
                addTearDown(() => release(answer));
                final normal = world.core.onCall;
                world.core.onCall = (method, params) async {
                  if (method == 'terminal.send' &&
                      params['terminal'] == coordinator.id &&
                      !sending.isCompleted) {
                    sending.complete();
                    await answer.future;
                  }
                  return normal(method, params);
                };
                holdGoing = true;
                await world.status(resumed, 'done');
                await writingGoing.future;
                final ready = world.agents.readyChats.firstWhere(
                  (id) => id == reviewer.id,
                );
                finishResume.complete();
                await resuming;
                await ready;
                beforeGoing = world.typedInto(coordinator.id);
                writeGoing.complete();
                await sending.future;
                await world.agents.sendToChat(coordinator.chatId, 'Third');
                beforeAnswer = world.typedInto(coordinator.id);
                answer.complete();
                await untilHeld(builder, coordinator.chatId, [
                  ('Ask @reviewer first', HeldState.typed),
                  ('Second', HeldState.typed),
                  ('Third', HeldState.typed),
                ]);
                await until(
                  () => world.agents.waitingCount(coordinator.chatId) == 0,
                );
                typed = world.typedInto(coordinator.id);
              });

              test(
                'then neither wake types before the revival and going writes.',
                () {
                  expect(beforeRevival, isEmpty);
                  expect(beforeGoing, isEmpty);
                },
              );

              test(
                'then the newer message also waits for hc to take the first.',
                () {
                  expect(beforeAnswer, ['Ask @reviewer first']);
                },
              );

              test('then hc takes all three once, in receipt order.', () {
                expect(typed, ['Ask @reviewer first', 'Second', 'Third']);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
