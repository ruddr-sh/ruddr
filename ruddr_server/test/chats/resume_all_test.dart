import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart'
    show AgentColumns, Paused;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/fake_clock.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// Resume all, and Pause all's Cancel (S95; SPEC §21; shell.md, A
/// handbrake, not a button): the Pause all ends, each of its pauses short
/// of its mark is called off and its agent runs on, and each agent it
/// stopped resumes with its session, a coordinator before its members; the
/// call answers those chats at once.
void main() {
  withServerpod(
    'Resume all',
    (builder, _) {
      group(
        'Given an idle Claude chat reporting session "ra-idle" with `sleep 600` left running, and one in the turn of "Go on" reporting "ra-busy", Pause all pulled, the idle one paused and the other waiting for its turn\'s end,',
        () {
          late PauseWorld world;
          late AgentView idle;
          late AgentView busy;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (idle, _) = await idleChat(
              world,
              'ra-idle',
              leftRunning: 'sleep 600',
            );
            (busy, _) = await idleChat(world, 'ra-busy');
            await world.agents.sendToChat(busy.chatId, 'Go on');
            await world.status(busy.id, 'working');
            await world.pauses.pauseAll();
            await until(() => world.stateOf(idle.chatId).pausedAt != null);
          });

          group('when you cancel it with Resume all,', () {
            late List<int> answered;
            late List<String> idleRun;
            late List<String> busyCalls;
            late AgentColumns busyChat;
            late ChatListRow busyRow;

            setUpAll(() async {
              answered = await world.pauses.resumeAll();
              await until(() => world.runsOf(idle.chatId).length == 2);
              await until(
                () =>
                    !world.stateOf(busy.chatId).inPauseAll &&
                    !(world.list.rowOf(busy.chatId)?.pausing ?? true),
              );
              idleRun = world.runsOf(idle.chatId).last;
              busyCalls = world.callsTo(busy.id);
              busyChat = world.stateOf(busy.chatId);
              busyRow = world.list.rowOf(busy.chatId)!;
            });

            test('then it answers the paused chat alone.', () {
              expect(answered, [idle.chatId]);
            });

            test('then the paused one resumes with its session.', () {
              expect(idleRun, containsAllInOrder(['--resume', 'ra-idle']));
            });

            test(
              'then the busy one runs on, never stopped, its pause called off.',
              () {
                expect(
                  busyCalls,
                  isNot(
                    anyOf(
                      contains('terminal.interrupt'),
                      contains('terminal.kill'),
                    ),
                  ),
                );
                expect(
                  (
                    busyChat.pausing,
                    busyChat.pausedAt,
                    busyChat.inPauseAll,
                    busyRow.pausing,
                  ),
                  (false, null, false, false),
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator and its member "implementer", both idle with their sessions, and another idle Claude chat reporting "ra-other", each with `sleep 600` left running, all paused by Pause all,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;
          late AgentView other;

          setUpAll(() async {
            await noEarlierChats(builder);
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(
              world,
              'ra-team',
              leftRunning: 'sleep 600',
            );
            (other, _) = await idleChat(
              world,
              'ra-other',
              leftRunning: 'sleep 600',
            );
            await world.pauses.pauseAll();
            await until(
              () => [
                coordinator,
                member,
                other,
              ].every((agent) => world.stateOf(agent.chatId).pausedAt != null),
            );
          });

          group('when you pull Resume all,', () {
            late List<int> answered;
            late Map<int, List<String>> runs;
            late List<int> order;
            late List<bool> held;

            setUpAll(() async {
              answered = await world.pauses.resumeAll();
              final agents = [coordinator, member, other];
              await until(
                () => agents.every(
                  (agent) =>
                      world.stateOf(agent.chatId).pausedAt == null &&
                      world.runsOf(agent.chatId).length == 2,
                ),
              );
              runs = {
                for (final agent in agents)
                  agent.chatId: world.runsOf(agent.chatId).last,
              };
              order = [
                for (final (method, params) in world.core.calls)
                  if (method == 'terminal.run' &&
                      (params['argv'] as List).contains('--resume'))
                    int.parse(
                      (params['labels'] as Map)['ruddr.chat']! as String,
                    ),
              ];
              held = [
                for (final agent in agents)
                  world.stateOf(agent.chatId).inPauseAll,
              ];
            });

            test('then it answers the three chats.', () {
              expect(
                answered,
                unorderedEquals([
                  coordinator.chatId,
                  member.chatId,
                  other.chatId,
                ]),
              );
            });

            test('then each resumes with its session.', () {
              expect(runs, {
                coordinator.chatId: containsAllInOrder([
                  '--resume',
                  'ra-team-c',
                ]),
                member.chatId: containsAllInOrder(['--resume', 'ra-team-m']),
                other.chatId: containsAllInOrder(['--resume', 'ra-other']),
              });
            });

            test('then the coordinator resumes before its member.', () {
              expect(
                order.indexOf(coordinator.chatId),
                lessThan(order.indexOf(member.chatId)),
              );
            });

            test('then none is held by Pause all once back.', () {
              expect(held, [false, false, false]);
            });
          });
        },
      );

      group(
        'Given an idle Claude chat reporting session "ra-marked" with `sleep 600` left running, marked to pause by Pause all as the server stopped, and the restarted server ending its terminal, hc yet to answer,',
        () {
          late PauseWorld after;
          late AgentView agent;
          late Completer<void> letEnd;

          setUpAll(() async {
            await noEarlierChats(builder);
            final before = await PauseWorld.start(builder);
            (agent, _) = await idleChat(
              before,
              'ra-marked',
              leftRunning: 'sleep 600',
            );
            final answer = before.core.onCall;
            before.core.onCall = (method, params) => method == 'terminal.kill'
                ? FakeHcCore.noReply
                : answer(method, params);
            await before.pauses.pauseAll();
            await until(() => before.stateOf(agent.chatId).pausing);
            await before.close();

            final ending = Completer<void>();
            letEnd = Completer<void>();
            addTearDown(() {
              if (!letEnd.isCompleted) letEnd.complete();
            });
            before.core.onCall = (method, params) async {
              if (method == 'terminal.kill') {
                if (!ending.isCompleted) ending.complete();
                await letEnd.future;
              }
              return answer(method, params);
            };
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await untilDone(ending.future, 'hc asked to end its terminal');
          });

          group('when you pull Resume all, and hc then ends its terminal,', () {
            late List<int> answered;
            late List<List<String>> runs;
            late AgentColumns chat;

            setUpAll(() async {
              answered = await after.pauses.resumeAll();
              letEnd.complete();
              // Its step for it ended, back or left paused: Resume all lets
              // go of it as it's pulled (S161, rule B).
              await until(
                () => !owesStep(after.agents.recordOf(agent.chatId)),
              );
              runs = after.runsOf(agent.chatId);
              chat = after.stateOf(agent.chatId);
            });

            test('then it answers that chat.', () {
              expect(answered, [agent.chatId]);
            });

            test('then it resumes with its session.', () {
              expect(runs, hasLength(2));
              expect(runs.last, containsAllInOrder(['--resume', 'ra-marked']));
            });

            test('then it is neither paused nor held by Pause all.', () {
              expect((chat.pausedAt, chat.inPauseAll), (null, false));
            });
          });
        },
      );

      group(
        'Given a chat in the turn of "Go on" that Pause all cut at its minute, and no read of how that turn ended,',
        () {
          late FakeClock clock;
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            clock = FakeClock(DateTime.now().toUtc());
            world = await PauseWorld.start(builder, pullClock: clock);
            final String path;
            (agent, path) = await idleChat(world, 'ra-cut');
            await typedTurn(world, agent, path, 'Go on');
            await world.pauses.pauseAll();
            final minuteAt = clock.now().add(world.pauses.stopWithin);
            await until(
              () => clock.waiting.contains(minuteAt),
              what: 'its minute to be waited for',
            );
            clock.moveTo(minuteAt);
            await until(
              () => switch (world.agents.recordOf(agent.chatId)) {
                final record? => record.stand is Paused && record.lossToRead,
                null => false,
              },
              what: 'its turn to be cut',
            );
          });

          test(
            'when you pull Resume all, and the ten seconds it waits for that read pass, '
            'then it resumes with its session.',
            () async {
              final answering = world.pauses.resumeAll();
              final boundAt = clock.now().add(world.pauses.cutReadWithin);
              await until(
                () => clock.waiting.contains(boundAt),
                what: 'that read to be waited for',
              );
              clock.moveTo(boundAt);
              final answered = await untilDone(
                answering,
                'Resume all to answer',
              );
              await until(
                () => world.runsOf(agent.chatId).length == 2,
                what: 'its resume',
              );

              expect(answered, [agent.chatId]);
              expect(
                world.runsOf(agent.chatId).last,
                containsAllInOrder(['--resume', 'ra-cut']),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
