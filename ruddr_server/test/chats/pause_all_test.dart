import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/language_servers.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/waits.dart';
import '../languages/support/fake_languages.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// Pause all (S95; SPEC §21; shell.md, A handbrake, not a button): every
/// running agent pauses at once, each as a chat's pause does, at its
/// turn's end or now, a blocked one once it's answered (S168, rule 3 under
/// patches/p1 A), a coordinator beside its members, each chat held by it.
/// Another
/// agent's message to one it holds waits and wakes nobody, and a restart
/// finishes it.
void main() {
  withServerpod(
    'Pause all',
    (builder, _) {
      Future<Object?> outcomeOf(Future<Object?> future) =>
          future.then<Object?>((_) => null, onError: (Object error) => error);

      /// The terminals hc was asked to end in [world], in order.
      List<String> killsIn(PauseWorld world) => [
        for (final (method, params) in world.core.calls)
          if (method == 'terminal.kill') params['terminal']! as String,
      ];

      group(
        'Given three idle Claude chats with their sessions, the second\'s agent asking Allow? for Bash: git push origin fix, and the third\'s blocked on a question,',
        () {
          late PauseWorld world;
          late AgentView first;
          late AgentView second;
          late AgentView third;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (first, _) = await idleChat(world, 'pa-free');
            (second, _) = await idleChat(world, 'pa-asks');
            (third, _) = await idleChat(world, 'pa-question');
            world.terminals.label(second.id, {
              'ruddr.ask.a${DateTime.now().microsecondsSinceEpoch}000':
                  jsonEncode({'tool': 'Bash', 'what': 'git push origin fix'}),
            });
            world.terminals.status(third.id, 'blocked', kind: 'question');
            await until(
              () =>
                  (world.agents.agents[second.id]?.pendingApprovals.length ??
                          0) ==
                      1 &&
                  world.agents.agents[third.id]?.status?.state ==
                      AgentState.blocked,
            );
          });

          group('when you pull Pause all, and the free one is paused,', () {
            late Object? failure;
            late List<String> kills;
            late List<bool> held;

            setUpAll(() async {
              failure = await outcomeOf(world.pauses.pauseAll());
              await world.agents.until(
                first.chatId,
                (record) => record.stand is m.Paused,
              );
              kills = killsIn(world);
              held = [
                for (final agent in [first, second, third])
                  world.stateOf(agent.chatId).inPauseAll,
              ];
            });

            test('then it isn\'t refused.', () {
              expect(failure, isNull);
            });

            test(
              'then each chat is held by it, and only the free one is stopped: the others wait for their answers.',
              () {
                expect(kills, [first.id]);
                expect(held, [true, true, true]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator, idle with its session, its member "implementer" in a turn, and another idle Claude chat with its session,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;
          late AgentView other;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(world, 'pa-team');
            await world.status(member.id, 'working');
            (other, _) = await idleChat(world, 'pa-other');
          });

          group('when you pull Pause all,', () {
            late List<String> kills;
            late Chat storedCoordinator;
            late Chat storedOther;
            late ChatListRow memberRow;

            setUpAll(() async {
              await world.pauses.pauseAll();
              await until(
                () =>
                    world.stateOf(coordinator.chatId).pausedAt != null &&
                    world.stateOf(other.chatId).pausedAt != null,
              );
              kills = killsIn(world);
              storedCoordinator = (await Chat.db.findById(
                builder.build(),
                coordinator.chatId,
              ))!;
              storedOther = (await Chat.db.findById(
                builder.build(),
                other.chatId,
              ))!;
              memberRow = world.list.rowOf(member.chatId)!;
            });

            test(
              'then the coordinator and the other chat end while the member\'s turn still runs.',
              () {
                expect(kills, unorderedEquals([coordinator.id, other.id]));
              },
            );

            test(
              'then both are paused on disk with their sessions, held by Pause all.',
              () {
                expect(
                  (
                    storedCoordinator.agentState.pausedAt != null,
                    storedCoordinator.sessionId,
                    storedCoordinator.agentState.inPauseAll,
                    storedOther.agentState.pausedAt != null,
                    storedOther.sessionId,
                    storedOther.agentState.inPauseAll,
                  ),
                  (true, 'pa-team-c', true, true, 'pa-other', true),
                );
              },
            );

            test(
              'then the member\'s row says it pauses, held by Pause all.',
              () {
                expect(
                  (memberRow.pausing, memberRow.inPauseAll),
                  (true, true),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat reporting session "pa-busy", in the turn of "Go on", which the server typed,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 'pa-busy');
            await world.agents.send(agent.id, 'Go on');
            await world.status(agent.id, 'working');
          });

          group('when you pull Pause all,', () {
            late List<String> calls;
            late AgentColumns chat;

            setUpAll(() async {
              await world.pauses.pauseAll();
              await pumpEventQueue();
              await world.agents.gateway.get(agent.id);
              calls = world.callsTo(agent.id);
              chat = world.stateOf(agent.chatId);
            });

            test(
              'then nothing is interrupted, stopped or marked while its turn runs.',
              () {
                expect(
                  calls,
                  isNot(
                    anyOf(
                      contains('terminal.interrupt'),
                      contains('terminal.kill'),
                    ),
                  ),
                );
                expect(chat.pausing, isFalse);
              },
            );

            test('then its chat is held by Pause all.', () {
              expect(chat.inPauseAll, isTrue);
            });
          });
        },
      );

      group(
        'Given a Claude chat reporting session "pa-ends", in the turn of "Go on", which the server typed, and Pause all pulled,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, path) = await idleChat(world, 'pa-ends');
            await world.agents.send(agent.id, 'Go on');
            await world.status(agent.id, 'working');
            await world.pauses.pauseAll();
          });

          group('when its turn ends,', () {
            late Chat stored;

            setUpAll(() async {
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('going-on', 'Going on.', at, tokens: 41000),
                claudeTurnEnd('going-on-end', at),
              ]);
              // Its pause may end the terminal at once.
              world.terminals.status(agent.id, 'idle');
              await until(() => world.stateOf(agent.chatId).pausedAt != null);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then its chat is paused on disk with its session.', () {
              expect(
                (
                  stored.agentState.pausedAt != null,
                  stored.sessionId,
                  stored.agentState.inPauseAll,
                ),
                (true, 'pa-ends', true),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat reporting session "pa-now", in a turn, which stops at the key,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 'pa-now');
            await world.agents.send(agent.id, 'Go on');
            await world.status(agent.id, 'working');
            world.terminals.onInterrupt = (address) =>
                world.terminals.status(address, 'idle');
          });

          group('when you pull Pause all now,', () {
            late List<String> calls;
            late Chat stored;

            setUpAll(() async {
              await world.pauses.pauseAll(now: true);
              await until(() => world.stateOf(agent.chatId).pausedAt != null);
              calls = world.callsTo(agent.id);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then its turn is interrupted before its terminal ends.', () {
              expect(
                [
                  for (final method in calls)
                    if (method == 'terminal.interrupt' ||
                        method == 'terminal.kill')
                      method,
                ],
                ['terminal.interrupt', 'terminal.kill'],
              );
            });

            test('then its chat is paused on disk with its session.', () {
              expect(
                (stored.agentState.pausedAt != null, stored.sessionId),
                (true, 'pa-now'),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat reporting session "pa-join", in a turn, which stops at the key, and Pause all waiting for its turn\'s end,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 'pa-join');
            await world.agents.send(agent.id, 'Go on');
            await world.status(agent.id, 'working');
            world.terminals.onInterrupt = (address) =>
                world.terminals.status(address, 'idle');
            await world.pauses.pauseAll();
            await until(
              () => world.list.rowOf(agent.chatId)?.pausing ?? false,
            );
          });

          group('when you pull Pause now,', () {
            late List<String> calls;

            setUpAll(() async {
              await world.pauses.pauseAll(now: true);
              await until(() => world.stateOf(agent.chatId).pausedAt != null);
              calls = world.callsTo(agent.id);
            });

            test(
              'then the waiting pause interrupts its turn, then ends its terminal.',
              () {
                expect(
                  [
                    for (final method in calls)
                      if (method == 'terminal.interrupt' ||
                          method == 'terminal.kill')
                        method,
                  ],
                  ['terminal.interrupt', 'terminal.kill'],
                );
              },
            );
          });
        },
      );

      group(
        'Given an idle Claude chat reporting session "pa-asleep", paused by Pause all, and another idle Claude chat started after it,',
        () {
          late PauseWorld world;
          late AgentView asleep;
          late AgentView awake;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (asleep, _) = await idleChat(world, 'pa-asleep');
            await world.pauses.pauseAll();
            await until(() => world.stateOf(asleep.chatId).pausedAt != null);
            (awake, _) = await idleChat(world, 'pa-awake');
          });

          group('when the other chat\'s agent sends it "Wake up",', () {
            late List<(String, HeldState)> held;
            late int runs;

            setUpAll(() async {
              await world.agents.sendToChat(
                asleep.chatId,
                'Wake up',
                caller: awake.id,
              );
              await world.agents.gateway.get(awake.id);
              held = await heldOnDisk(builder, asleep.chatId);
              runs = world.runsOf(asleep.chatId).length;
            });

            test('then it waits on disk for its resume.', () {
              expect(held, [('Wake up', HeldState.waiting)]);
            });

            test('then it resumes nobody.', () {
              expect(runs, 1);
            });
          });
        },
      );

      group(
        'Given a Claude chat reporting session "pa-restart", in the turn of "Go on", held by Pause all as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, path) = await idleChat(before, 'pa-restart');
            await before.agents.send(agent.id, 'Go on');
            await before.status(agent.id, 'working');
            await before.pauses.pauseAll();
            await before.close();
          });

          group('when the server starts again, and its turn then ends,', () {
            late Chat stored;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('going-on', 'Going on.', at, tokens: 41000),
                claudeTurnEnd('going-on-end', at),
              ]);
              before.terminals.status(agent.id, 'idle');
              await until(() => after.stateOf(agent.chatId).pausedAt != null);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then it pauses with its session, still held.', () {
              expect(
                (
                  stored.agentState.pausedAt != null,
                  stored.sessionId,
                  stored.agentState.inPauseAll,
                ),
                (true, 'pa-restart', true),
              );
            });
          });
        },
      );

      group(
        'Given no chat held by Pause all, an idle Claude chat with its session, and what Pause all tells the language servers followed (S161),',
        () {
          late PauseWorld world;
          late List<bool> told;

          setUp(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder);
            await idleChat(world, 'pa-servers');
            told = [];
            final moves = world.pauses.allMoves.listen(told.add);
            addTearDown(moves.cancel);
          });

          test(
            'when you pull Pause all and Resume all, '
            'then the servers are told it holds, then that it ended.',
            () async {
              await world.pauses.pauseAll();
              await world.pauses.resumeAll();

              expect(told, [true, false]);
            },
          );
        },
      );

      group(
        'Given an idle Claude chat with its session, paused by Pause all as the server stopped,',
        () {
          late PauseWorld before;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            final (agent, _) = await idleChat(before, 'pa-servers-restart');
            await before.pauses.pauseAll();
            await until(() => before.stateOf(agent.chatId).pausedAt != null);
            await before.close();
          });

          group('when the server starts again,', () {
            final told = <bool>[];

            setUpAll(() async {
              await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                allMoved: told.add,
              );
            });

            test(
              'then the language servers are told Pause all holds still (S161).',
              () {
                expect(told, [true]);
              },
            );
          });
        },
      );

      group(
        'Given only two idle Claude chats held by Pause all and the language-server pool following its hold,',
        () {
          late PauseWorld before;
          late LanguageServers servers;
          late AgentView first;
          late AgentView last;
          late String folder;
          late Languages languages;

          setUpAll(() async {
            // The chats Pause all held in the scenarios before let go: the
            // hold comes from every chat it holds.
            await holdNoChat(builder);
            final scratch = await Directory.systemTemp.createTemp('s161-held.');
            addTearDown(() => scratch.delete(recursive: true));
            folder = scratch.path;
            languages = Languages([sledLanguage('$folder/server.log')]);
            servers = LanguageServers(languages: languages);
            addTearDown(servers.close);
            before = await PauseWorld.start(
              builder,
              allMoved: (held) =>
                  held ? unawaited(servers.pauseAll()) : servers.resumeAll(),
            );
            (first, _) = await idleChat(before, 'pa-first-individual');
            (last, _) = await idleChat(before, 'pa-last-individual');
            await before.pauses.pauseAll();
            await until(
              () =>
                  before.stateOf(first.chatId).pausedAt != null &&
                  before.stateOf(last.chatId).pausedAt != null,
            );
          });

          group(
            'when the first chat resumes alone, the last chat resumes alone, and the server restarts,',
            () {
              late bool heldWithOne;
              late bool? admittedWithOne;
              late bool heldWithNone;
              late bool? admittedWithNone;
              late bool heldAfterRestart;
              late bool? admittedAfterRestart;

              setUpAll(() async {
                await before.agents.resume(first.chatId);
                await before.readyResumed(first);
                await until(() => !before.stateOf(first.chatId).inPauseAll);
                heldWithOne = servers.pausedAll;
                admittedWithOne = await servers.asking(
                  folder,
                  'sample.sled',
                  (_) async => true,
                  holder: 'files',
                );
                await before.agents.resume(last.chatId);
                await before.readyResumed(last);
                await until(() => !before.stateOf(last.chatId).inPauseAll);
                heldWithNone = servers.pausedAll;
                admittedWithNone = await servers.asking(
                  folder,
                  'sample.sled',
                  (_) async => true,
                  holder: 'files',
                );
                await before.close();
                await servers.close();
                final restarted = LanguageServers(languages: languages);
                addTearDown(restarted.close);
                await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  allMoved: (held) => held
                      ? unawaited(restarted.pauseAll())
                      : restarted.resumeAll(),
                );
                heldAfterRestart = restarted.pausedAll;
                admittedAfterRestart = await restarted.asking(
                  folder,
                  'sample.sled',
                  (_) async => true,
                  holder: 'files',
                );
              });

              test(
                'then language asks stay held while one chat remains in Pause all.',
                () {
                  expect([heldWithOne, admittedWithOne], [true, null]);
                },
              );

              test(
                'then language asks are admitted as soon as the last chat leaves Pause all.',
                () {
                  expect([heldWithNone, admittedWithNone], [false, true]);
                },
              );

              test(
                'then a restart keeps language asks admitted with no chat held.',
                () {
                  expect(
                    [heldAfterRestart, admittedAfterRestart],
                    [false, true],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given only one idle Claude chat held by Pause all and the language-server pool following that hold,',
        () {
          late PauseWorld before;
          late LanguageServers servers;
          late AgentView agent;
          late String folder;
          late Languages languages;

          setUpAll(() async {
            await holdNoChat(builder);
            final scratch = await Directory.systemTemp.createTemp(
              's161-delete.',
            );
            addTearDown(() => scratch.delete(recursive: true));
            folder = scratch.path;
            languages = Languages([sledLanguage('$folder/server.log')]);
            servers = LanguageServers(languages: languages);
            addTearDown(servers.close);
            before = await PauseWorld.start(
              builder,
              allMoved: (held) =>
                  held ? unawaited(servers.pauseAll()) : servers.resumeAll(),
            );
            (agent, _) = await idleChat(before, 'pa-delete-last');
            await before.pauses.pauseAll();
            await until(() => before.stateOf(agent.chatId).pausedAt != null);
          });

          group('when the last held chat is deleted and the server restarts,', () {
            late List<Object?> beforeRestart;
            late List<Object?> afterRestart;

            setUpAll(() async {
              // ChatDeletes.delete calls this real service before the other
              // services forget their per-chat data; Pauses is not among them.
              await before.agents.forget([agent.chatId]);
              beforeRestart = [
                before.agents.chats.values.any(
                  (chat) => before.agents.rowOf(chat.id!)?.inPauseAll ?? false,
                ),
                servers.pausedAll,
                await servers.asking(
                  folder,
                  'sample.sled',
                  (_) async => true,
                  holder: 'files',
                ),
              ];
              await before.close();
              await servers.close();
              final restarted = LanguageServers(languages: languages);
              addTearDown(restarted.close);
              await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                allMoved: (held) => held
                    ? unawaited(restarted.pauseAll())
                    : restarted.resumeAll(),
              );
              afterRestart = [
                restarted.pausedAll,
                await restarted.asking(
                  folder,
                  'sample.sled',
                  (_) async => true,
                  holder: 'files',
                ),
              ];
            });

            test(
              'then no held chat remains and language requests are admitted before restart.',
              () {
                expect(beforeRestart, [false, false, true]);
              },
            );

            test('then a restart keeps language requests admitted.', () {
              expect(afterRestart, [false, true]);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
