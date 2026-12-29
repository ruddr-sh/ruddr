import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/fake_clock.dart';
import 'support/held_sessions.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// Pause all pulled again while its agents come back (S776; SPEC §21):
/// whatever step their return is at, that pull stops every one of them, and
/// the return before it brings back nobody. The machine's own cases are
/// agent_machine_overtaken_test's.
void main() {
  withServerpod(
    'Pause all pulled again',
    (builder, _) {
      late PauseWorld world;
      late HeldSessions sessions;

      setUp(() async {
        await noEarlierChats(builder);
        sessions = HeldSessions(builder);
        world = await PauseWorld.start(
          builder,
          pullClock: FakeClock(DateTime.utc(2026, 12, 25, 18, 42)),
          roles: await teamRoles(),
          agentSessions: sessions.call,
        );
      });

      /// Waits until each of [chats] is paused (mechanics only).
      Future<void> untilPaused(List<AgentView> chats) => until(
        () => chats.every(
          (chat) => world.agents.recordOf(chat.chatId)?.stand is m.Paused,
        ),
        what: 'each paused',
      );

      /// Waits until each of [chats] has a new terminal (mechanics only).
      Future<void> untilUp(List<AgentView> chats) => until(
        () => chats.every(
          (chat) => world.agents.recordOf(chat.chatId)?.liveTerminal != null,
        ),
        what: 'each in its new terminal',
      );

      /// Waits until each of [chats]' records took all it was asked by now,
      /// and what that asked in turn (mechanics only).
      Future<void> settled(List<AgentView> chats) async {
        for (var turn = 0; turn < 5; turn++) {
          await pumpEventQueue();
          for (final chat in chats) {
            await world.agents.recordHeard(chat.chatId);
          }
        }
      }

      /// Holds chat [chatId]'s launches in hc from now on, until what it returns is
      /// called (mechanics only).
      void Function() holdRunOf(int chatId) {
        final released = Completer<void>();
        void release() {
          if (!released.isCompleted) released.complete();
        }

        addTearDown(release);
        final answer = world.core.onCall;
        world.core.onCall = (method, params) =>
            method == 'terminal.run' &&
                (params['labels'] as Map?)?['ruddr.chat'] == '$chatId'
            ? released.future.then((_) => answer(method, params))
            : answer(method, params);
        return release;
      }

      /// Pulls Pause all at the very moment [chat]'s record takes [step], and
      /// completes once that pull is under way (mechanics only).
      Future<void> pullAsTaken<T extends m.AgentMove>(AgentView chat) async {
        final pulled = Completer<void>();
        final moves = world.agents.moved.listen((event) {
          if (event.chatId != chat.chatId ||
              event.move is! T ||
              pulled.isCompleted) {
            return;
          }
          pulled.complete(world.pauses.pauseAll());
        });
        addTearDown(moves.cancel);
        await untilDone(pulled.future, 'the second pull');
      }

      /// Which of [chats] have an agent up (mechanics only).
      List<int> runningOf(List<AgentView> chats) => [
        for (final chat in chats)
          if (world.agents.recordOf(chat.chatId)?.liveTerminal != null)
            chat.chatId,
      ];

      /// Which of [chats] Pause all holds, as their rows say (mechanics
      /// only).
      List<int> heldOf(List<AgentView> chats) => [
        for (final chat in chats)
          if (world.stateOf(chat.chatId).inPauseAll) chat.chatId,
      ];

      group(
        'Given a coordinator, its member and a chat alone, each with `sleep 600` left running, that Pause all paused,',
        () {
          late AgentView lead;
          late AgentView member;
          late AgentView alone;
          late List<AgentView> chats;
          late List<int> all;

          setUp(() async {
            (lead, member) = await teamOf(
              world,
              's776',
              leftRunning: 'sleep 600',
            );
            (alone, _) = await idleChat(
              world,
              's776-alone',
              leftRunning: 'sleep 600',
            );
            chats = [lead, member, alone];
            all = [for (final chat in chats) chat.chatId];
            await world.pauses.pauseAll();
            await untilPaused(chats);
          });

          test(
            'when you pull Resume all, and Pause all again before hc launched the coordinator, '
            'then Pause all holds all three, and none runs.',
            () async {
              final letRun = holdRunOf(lead.chatId);
              await world.pauses.resumeAll();
              await until(
                () => world.runsOf(lead.chatId).length == 2,
                what: 'its launch asked',
              );
              await world.pauses.pauseAll();
              letRun();
              await untilPaused(chats);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, and Pause all again as hc answers the coordinator\'s launch, '
            'then Pause all holds all three, and none runs.',
            () async {
              final pulled = pullAsTaken<m.Launched>(lead);
              await world.pauses.resumeAll();
              await pulled;
              await untilPaused(chats);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, and Pause all again once the coordinator is up, '
            'then Pause all holds all three, and none runs.',
            () async {
              await world.pauses.resumeAll();
              await untilUp([lead]);
              await world.pauses.pauseAll();
              await untilPaused(chats);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, and Pause all again as it lets the member go, '
            'then Pause all holds all three, and none runs.',
            () async {
              final pulled = pullAsTaken<m.LetGo>(member);
              await world.pauses.resumeAll();
              await pulled;
              await untilPaused(chats);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, and Pause all again once all three are up, '
            'then Pause all holds all three, and none runs.',
            () async {
              await world.pauses.resumeAll();
              await untilUp(chats);
              await world.pauses.pauseAll();
              await untilPaused(chats);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, and Pause all twice as hc answers the coordinator\'s launch, '
            'then Pause all holds all three, and none runs.',
            () async {
              final pulled = pullAsTaken<m.Launched>(lead);
              await world.pauses.resumeAll();
              await pulled;
              await world.pauses.pauseAll();
              await untilPaused(chats);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, Pause all again as hc answers the coordinator\'s launch, and Cancel at once, '
            'then all three run, and Pause all holds none.',
            () async {
              final pulled = pullAsTaken<m.Launched>(lead);
              await world.pauses.resumeAll();
              await pulled;
              await world.pauses.resumeAll();
              await untilUp([lead, alone]);
              await untilUp([member]);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [isEmpty, all]);
            },
          );

          test(
            'when you pull Resume all and Pause all again in one moment, '
            'then Pause all holds all three, and none runs.',
            () async {
              final resumed = world.pauses.resumeAll();
              final pulled = world.pauses.pauseAll();
              await resumed;
              await pulled;
              await untilPaused(chats);
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, Pause all again as hc answers the coordinator\'s launch, and hc goes and comes back, '
            'then Pause all holds all three, and none runs.',
            () async {
              final pulled = pullAsTaken<m.Launched>(lead);
              await world.pauses.resumeAll();
              await pulled;
              await untilPaused(chats);
              final followed = world.core.subscribers.single..drop();
              await until(
                () => world.core.subscribers.any((it) => it != followed),
                what: 'hc back',
              );
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );

          test(
            'when you pull Resume all, Pause all again as hc answers the coordinator\'s launch, and the coordinator\'s agent wrote to its member, '
            'then Pause all holds all three, and none runs.',
            () async {
              final pulled = pullAsTaken<m.Launched>(lead);
              await world.pauses.resumeAll();
              await pulled;
              await untilPaused(chats);
              await world.agents.sendToChat(
                member.chatId,
                'Go on',
                caller: lead.id,
              );
              await settled(chats);

              expect([heldOf(chats), runningOf(chats)], [all, isEmpty]);
            },
          );
        },
      );

      group(
        'Given a coordinator and its two members, each with `sleep 600` left running, that Pause all paused,',
        () {
          late AgentView lead;
          late AgentView first;
          late AgentView second;
          late List<AgentView> chats;

          setUp(() async {
            (lead, first) = await teamOf(
              world,
              's776-two',
              leftRunning: 'sleep 600',
            );
            final chat = await idleMember(
              world,
              lead,
              'second',
              's776-two-second',
              leftRunning: 'sleep 600',
            );
            second = world.agentOf(chat.id!)!;
            chats = [lead, first, second];
            await world.pauses.pauseAll();
            await untilPaused(chats);
          });

          test(
            'when you pull Resume all, and Pause all again with the first member up and hc yet to launch the second, '
            'then Pause all holds all three, and none runs.',
            () async {
              final letRun = holdRunOf(second.chatId);
              await world.pauses.resumeAll();
              await untilUp([lead, first]);
              await until(
                () => world.runsOf(second.chatId).length == 2,
                what: 'its launch asked',
              );
              await world.pauses.pauseAll();
              letRun();
              await untilPaused(chats);
              await settled(chats);

              expect(
                [heldOf(chats), runningOf(chats)],
                [
                  [for (final chat in chats) chat.chatId],
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group('Given a coordinator, its member and a chat alone, at rest,', () {
        late List<AgentView> chats;

        setUp(() async {
          final (lead, member) = await teamOf(world, 's776-at-rest');
          final (alone, _) = await idleChat(world, 's776-at-rest-alone');
          chats = [lead, member, alone];
        });

        test(
          'when you pull Pause all, Cancel, and pull it again, all in one moment, '
          'then Pause all holds all three, and none runs.',
          () async {
            final pulled = world.pauses.pauseAll();
            final canceled = world.pauses.resumeAll();
            final again = world.pauses.pauseAll();
            await Future.wait([pulled, canceled, again]);
            await settled(chats);
            await untilPaused(chats);

            expect(
              [heldOf(chats), runningOf(chats)],
              [
                [for (final chat in chats) chat.chatId],
                isEmpty,
              ],
            );
          },
        );
      });

      group('Given a coordinator and its member, archived,', () {
        late AgentView lead;
        late AgentView member;

        setUp(() async {
          (lead, member) = await teamOf(world, 's776-archived');
          await world.pauses.archive(lead.chatId);
          await untilPaused([lead, member]);
        });

        test(
          'when you reopen it, and pull Pause all before hc launched the coordinator, '
          'then Pause all holds both, and neither runs.',
          () async {
            final answerLaunch = holdRunOf(lead.chatId);
            final reopening = world.pauses.reopen(lead.chatId);
            await until(
              () => world.runsOf(lead.chatId).length == 2,
              what: 'the coordinator launch request',
            );
            await world.pauses.pauseAll();
            answerLaunch();
            await reopening;
            await untilPaused([lead, member]);
            await settled([lead, member]);

            expect(
              [
                heldOf([lead, member]),
                runningOf([lead, member]),
              ],
              [
                [lead.chatId, member.chatId],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when you reopen it, pull Pause all before hc launched the coordinator, and pull Resume all, '
          'then both run.',
          () async {
            final answerLaunch = holdRunOf(lead.chatId);
            final reopening = world.pauses.reopen(lead.chatId);
            await until(
              () => world.runsOf(lead.chatId).length == 2,
              what: 'the coordinator launch request',
            );
            await world.pauses.pauseAll();
            answerLaunch();
            await reopening;
            await untilPaused([lead, member]);
            await settled([lead, member]);
            await world.pauses.resumeAll();
            await untilUp([lead, member]);

            expect(runningOf([lead, member]), [lead.chatId, member.chatId]);
          },
        );
      });

      group(
        'Given a coordinator that Pause all paused, and two members it started under it, yet to start,',
        () {
          late AgentView lead;
          late List<int> members;

          setUp(() async {
            lead = await world.launch();
            await world.status(lead.id, 'idle');
            await turnEnded(world, lead, 's776-new');
            // Another keeps Pause all standing as the coordinator is back.
            final (alone, _) = await idleChat(world, 's776-new-alone');
            await world.pauses.pauseAll();
            await untilPaused([lead, alone]);
            final back = await world.agents.resume(lead.chatId);
            await world.labelSession(
              back.id,
              sessionId: 's776-new',
              path: '${(await scratchFolder()).path}/s776-new.jsonl',
            );
            await world.status(back.id, 'idle');
            final token = tokenOf(world.core, lead.chatId);
            for (final name in ['one', 'two']) {
              await world.team.start(
                token,
                role: 'implementer',
                name: name,
                task: 'Fix the parser',
              );
            }
            members = [
              for (final chat in world.agents.chats.values)
                if (chat.coordinatorChatId == lead.chatId) chat.id!,
            ]..sort();
            await world.pauses.pauseAll();
            await untilPaused([lead]);
          });

          test(
            'when you pull Resume all, Pause all again while hc launches the first, and Resume all again, that launch answered before the coordinator\'s, '
            'then both members run.',
            () async {
              final letFirst = holdRunOf(members.first);
              await world.pauses.resumeAll();
              await until(
                () => world.runsOf(members.first).isNotEmpty,
                what: 'the first member\'s launch',
              );
              final letLead = holdRunOf(lead.chatId);
              await world.pauses.pauseAll();
              await untilPaused([lead]);
              await world.pauses.resumeAll();
              letFirst();
              await until(
                () =>
                    world.agents.recordOf(members.first)?.liveTerminal != null,
                what: 'the first member\'s launch answered',
              );
              await settled([lead]);
              letLead();
              // On its way back, and not in the terminal the pull ends.
              await until(
                () => members.every((id) {
                  final record = world.agents.recordOf(id);
                  return record?.stand is m.Moving &&
                      record?.liveTerminal != null;
                }),
                what: 'both members in their new terminals',
              );
              await settled([lead]);

              expect(
                [
                  for (final id in members)
                    if (world.agents.recordOf(id)?.liveTerminal != null) id,
                ],
                members,
              );
            },
          );
        },
      );

      group(
        'Given a coordinator and its member that Pause all paused, "Ask @implementer for a look" waiting in the coordinator\'s chat for that member,',
        () {
          late AgentView lead;
          late AgentView member;

          setUp(() async {
            (lead, member) = await teamOf(world, 's776-named');
            await world.pauses.pause(member.chatId);
            final letRun = holdRunOf(member.chatId);
            await world.agents.sendToChat(
              lead.chatId,
              'Ask @implementer for a look',
            );
            await world.pauses.pauseAll();
            letRun();
            await untilPaused([lead, member]);
          });

          test(
            'when you resume the coordinator, and pull Pause all as hc\'s answer to its launch is being stored, '
            'then Pause all holds both, and neither runs.',
            () async {
              final letLead = holdRunOf(lead.chatId);
              final before = world.agents.pullOfAll;
              final resuming = world.agents
                  .resume(lead.chatId)
                  .then<Object?>(
                    (_) => null,
                    onError: (Object error) => error,
                  );
              await until(
                () => world.runsOf(lead.chatId).length == 2,
                what: 'its launch asked',
              );
              sessions.hold();
              addTearDown(sessions.release);
              letLead();
              await sessions.held;
              final pulled = world.pauses.pauseAll();
              await until(
                () => world.agents.pullOfAll > before,
                what: 'the pull made',
              );
              sessions.release();
              final resumeError = await resuming;
              await pulled;
              await untilPaused([lead, member]);
              await settled([lead, member]);

              expect(resumeError, isA<AgentException>());
              expect(
                [
                  heldOf([lead, member]),
                  runningOf([lead, member]),
                ],
                [
                  [lead.chatId, member.chatId],
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat whose turn an overloaded API cut short, its tries given up,',
        () {
          late AgentView stopped;

          setUp(() async {
            (stopped, _) = await idleChat(world, 's776-gave-up');
            final at = DateTime.utc(2026, 12, 25, 18, 40);
            await world.agents.ask(
              stopped.chatId,
              m.TurnFailed(
                stopped.id,
                Interruption(
                  cause: InterruptionCause.capacity,
                  since: at,
                  lastAt: at,
                  attempt: 0,
                ),
              ),
            );
            await world.agents.giveUp(stopped.chatId);
            await until(
              () => world.agents.recordOf(stopped.chatId)?.stand is m.Stopped,
              what: 'its tries given up',
            );
          });

          test(
            'when you pull Pause all, and its try comes as that is being stored, '
            'then Pause all holds it, and it doesn\'t run.',
            () async {
              sessions.hold(picks: () => world.agents.isMoving(stopped.chatId));
              addTearDown(sessions.release);
              final pulled = world.pauses.pauseAll();
              await untilDone(sessions.held, 'the pause being stored');
              final trying = world.agents.tryAgain(stopped.chatId);
              sessions.release();
              await trying;
              await pulled;
              await untilPaused([stopped]);
              await settled([stopped]);

              expect(
                [
                  heldOf([stopped]),
                  runningOf([stopped]),
                ],
                [
                  [stopped.chatId],
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group('Given a chat you had paused,', () {
        late AgentView paused;

        setUp(() async {
          (paused, _) = await idleChat(world, 's776-yours');
          await world.pauses.pause(paused.chatId);
        });

        test(
          'when you resume it, and pull Pause all as that is being stored, '
          'then Pause all holds it, and it doesn\'t run.',
          () async {
            final resumed = world.agents.ask(paused.chatId, const m.Resume());
            await world.pauses.pauseAll();
            await resumed;
            await untilPaused([paused]);
            await settled([paused]);

            expect(
              [
                heldOf([paused]),
                runningOf([paused]),
              ],
              [
                [paused.chatId],
                isEmpty,
              ],
            );
          },
        );
      });

      group('Given a chat at rest,', () {
        late AgentView resting;

        setUp(() async {
          (resting, _) = await idleChat(world, 's776-rests');
        });

        test(
          'when you start another, and pull Pause all before its chat is made, '
          'then it is paused by Pause all as it comes up.',
          () async {
            final folder = (await scratchFolder()).path;
            final starting = world.agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                task: 'Read the notes.',
              ),
            );
            final pulled = world.pauses.pauseAll();
            final started = await starting;
            await pulled;
            await untilPaused([resting, started]);

            expect(heldOf([resting, started]), [
              resting.chatId,
              started.chatId,
            ]);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
