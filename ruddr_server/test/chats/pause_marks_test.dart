import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/language_servers.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// Pause all's marks belong to operations (S161, rule B; Chat.pauseMarkBy):
/// each Pause all, Resume all, and pause or resume of one chat takes the
/// marks of the chats it acts on, owed until its step there ends, and acts
/// only while it still owns them; Resume all lets go of every chat it holds
/// as it's pulled; Pause all's hold is read from the marks, a deletion
/// included; and a restart takes up only the steps still owed, a pause
/// still finishing before the resume owed after it.
void main() {
  withServerpod(
    'Pause all\'s marks',
    (builder, _) {
      group(
        'Given no chat held by Pause all, two idle Claude chats with their sessions, both paused by Pause all, and what Pause all tells the language servers followed,',
        () {
          late PauseWorld world;
          late AgentView first;
          late AgentView second;
          late List<bool> told;

          setUpAll(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder);
            (first, _) = await idleChat(world, 'pm-at-once-1');
            (second, _) = await idleChat(world, 'pm-at-once-2');
            await world.pauses.pauseAll();
            await until(
              () =>
                  world.stateOf(first.chatId).pausedAt != null &&
                  world.stateOf(second.chatId).pausedAt != null,
            );
            told = [];
            final moves = world.pauses.allMoves.listen(told.add);
            addTearDown(moves.cancel);
          });

          group('when you pull Resume all,', () {
            late List<(bool, bool)> rows;
            late List<bool> toldThen;

            setUpAll(() async {
              await world.pauses.resumeAll();
              rows = [
                for (final agent in [first, second])
                  (
                    world.stateOf(agent.chatId).inPauseAll,
                    world.stateOf(agent.chatId).pausedAt != null,
                  ),
              ];
              toldThen = [...told];
            });

            test(
              'then both chats leave Pause all at once, before either is back.',
              () {
                expect(rows, [(false, true), (false, true)]);
              },
            );

            test(
              'then the language servers, told that it held as they followed it, are told at once that it ended.',
              () {
                expect(toldThen, [true, false]);
              },
            );
          });
        },
      );

      group(
        'Given no chat held by Pause all, two idle Claude chats held by Pause all, both paused, and the language-server pool following its hold,',
        () {
          late PauseWorld world;
          late LanguageServers servers;
          late AgentView deleted;
          late String folder;

          setUpAll(() async {
            await holdNoChat(builder);
            final scratch = await Directory.systemTemp.createTemp('s161-one.');
            addTearDown(() => scratch.delete(recursive: true));
            folder = scratch.path;
            servers = LanguageServers(
              languages: Languages([sledLanguage('$folder/server.log')]),
            );
            addTearDown(servers.close);
            world = await PauseWorld.start(
              builder,
              allMoved: (held) =>
                  held ? unawaited(servers.pauseAll()) : servers.resumeAll(),
            );
            final (kept, _) = await idleChat(world, 'pm-delete-kept');
            (deleted, _) = await idleChat(world, 'pm-delete-gone');
            await world.pauses.pauseAll();
            await until(
              () =>
                  world.stateOf(kept.chatId).pausedAt != null &&
                  world.stateOf(deleted.chatId).pausedAt != null,
            );
          });

          group('when one of them is deleted,', () {
            late bool held;
            late bool? admitted;

            setUpAll(() async {
              await world.agents.forget([deleted.chatId]);
              held = servers.pausedAll;
              admitted = await servers.asking(
                folder,
                'sample.sled',
                (_) async => true,
                holder: 'files',
              );
            });

            test(
              'then the pool still holds for the other, a language ask not admitted.',
              () {
                expect([held, admitted], [true, null]);
              },
            );
          });
        },
      );

      group(
        'Given no chat held by Pause all, an idle Claude chat with its session in a turn, held by Pause all, its pause waiting for the turn\'s end,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 'pm-called-off');
            await world.agents.sendToChat(agent.chatId, 'Go on');
            await world.status(agent.id, 'working');
            await world.pauses.pauseAll();
            await until(() => world.list.rowOf(agent.chatId)?.pausing ?? false);
          });

          group(
            'when you pull Resume all, and its step for the chat ends,',
            () {
              late Chat stored;
              late bool live;

              setUpAll(() async {
                await world.pauses.resumeAll();
                await until(
                  () => !owesStep(world.agents.recordOf(agent.chatId)),
                );
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
                live = world.agentOf(agent.chatId)?.live ?? false;
              });

              test(
                'then the chat runs on, no longer held, nothing owed to it on disk.',
                () {
                  expect(
                    (
                      live,
                      stored.agentState.pausedAt,
                      stored.agentState.inPauseAll,
                      owesStepOnDisk(stored),
                    ),
                    (true, null, false, false),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given no chat held by Pause all, an idle Claude chat with its session in a turn, held by Pause all, its pause waiting for the turn\'s end,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 'pm-own-resume');
            await world.agents.sendToChat(agent.chatId, 'Go on');
            await world.status(agent.id, 'working');
            await world.pauses.pauseAll();
            await until(() => world.list.rowOf(agent.chatId)?.pausing ?? false);
          });

          group(
            'when you resume it, and its row no longer says it pauses,',
            () {
              late Chat stored;
              late bool live;
              late int kills;

              setUpAll(() async {
                await world.agents.resume(agent.chatId);
                await until(
                  () => !(world.list.rowOf(agent.chatId)?.pausing ?? true),
                );
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
                live = world.agentOf(agent.chatId)?.live ?? false;
                kills = [
                  for (final (method, params) in world.core.calls)
                    if (method == 'terminal.kill' &&
                        params['terminal'] == agent.id)
                      method,
                ].length;
              });

              test(
                'then its pause for Pause all is called off, the chat running on, no longer held.',
                () {
                  expect(
                    (
                      live,
                      kills,
                      stored.agentState.pausedAt,
                      stored.agentState.inPauseAll,
                    ),
                    (true, 0, null, false),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given no chat held by Pause all, an idle Claude chat with its session in a turn, held by Pause all, its pause waiting for the turn\'s end, and Pause all pulled once more, its step waiting on that pause,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 'pm-twice');
            await world.agents.sendToChat(agent.chatId, 'Go on');
            await world.status(agent.id, 'working');
            await world.pauses.pauseAll();
            await until(() => world.list.rowOf(agent.chatId)?.pausing ?? false);
            // The second's step shares the pause under way, its record's.
            await world.pauses.pauseAll();
            await until(
              () =>
                  world.agents.recordOf(agent.chatId)?.openPause?.cause ==
                  m.PauseCause.pauseAll,
            );
          });

          group(
            'when you resume it, and its row no longer says it pauses,',
            () {
              late Chat stored;
              late bool live;

              setUpAll(() async {
                await world.agents.resume(agent.chatId);
                await until(
                  () => !(world.list.rowOf(agent.chatId)?.pausing ?? true),
                );
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
                live = world.agentOf(agent.chatId)?.live ?? false;
              });

              test(
                'then neither Pause all pauses it, the chat running on, no longer held.',
                () {
                  expect(
                    (
                      live,
                      stored.agentState.pausedAt,
                      stored.agentState.inPauseAll,
                    ),
                    (true, null, false),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given no chat held by Pause all, an idle Claude chat with its session held by Pause all and paused, and hc refusing its next run,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder);
            (agent, _) = await idleChat(world, 'pm-own-failed');
            await world.pauses.pauseAll();
            await until(() => world.stateOf(agent.chatId).pausedAt != null);
            final answer = world.core.onCall;
            world.core.onCall = (method, params) =>
                method == 'terminal.run' &&
                    (params['labels'] as Map?)?['ruddr.chat'] ==
                        '${agent.chatId}'
                ? throw FakeHcError('refused', 'no room for it')
                : answer(method, params);
          });

          group('when you resume it alone, and hc refuses its run,', () {
            late Object? failure;
            late Chat stored;
            late List<String> yours;

            setUpAll(() async {
              failure = await world.agents
                  .resume(agent.chatId)
                  .then<Object?>((_) => null, onError: (Object error) => error);
              stored = (await Chat.db.findById(
                builder.build(),
                agent.chatId,
              ))!;
              await world.agents.keepLog();
              yours = [
                for (final row in await AgentLog.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                  orderBy: (t) => t.id,
                ))
                  if (row.who == 'you') row.move,
              ];
            });

            test('then the resume fails.', () {
              expect(failure, isNotNull);
            });

            test(
              'then the chat stays paused and held by Pause all, its resume owed no longer, on disk.',
              () {
                expect(
                  (
                    stored.agentState.pausedAt != null,
                    stored.agentState.inPauseAll,
                    // Your resume was the last step taken: its record's.
                    yours.lastOrNull == 'resume',
                    owesStepOnDisk(stored),
                  ),
                  (true, true, true, false),
                );
              },
            );
          });
        },
      );

      group(
        'Given no chat held by Pause all, a coordinator idle with its session, `sleep 600` left running, and its member "implementer" in a turn, both held by Pause all, the coordinator paused and the member\'s pause waiting for its turn\'s end, and hc holding the coordinator\'s next run and the member\'s terminal end,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;
          late Completer<void> letRun;
          late Completer<void> letEnd;

          setUpAll(() async {
            await holdNoChat(builder);
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, member) = await teamOf(
              world,
              'pm-older',
              leftRunning: 'sleep 600',
            );
            await world.status(member.id, 'working');
            await world.pauses.pauseAll();
            await until(
              () => world.stateOf(coordinator.chatId).pausedAt != null,
            );
            letRun = Completer<void>();
            letEnd = Completer<void>();
            addTearDown(() {
              if (!letRun.isCompleted) letRun.complete();
              if (!letEnd.isCompleted) letEnd.complete();
            });
            final answer = world.core.onCall;
            world.core.onCall = (method, params) =>
                method == 'terminal.run' &&
                    (params['labels'] as Map?)?['ruddr.chat'] ==
                        '${coordinator.chatId}'
                ? letRun.future.then((_) => answer(method, params))
                : method == 'terminal.kill' && params['terminal'] == member.id
                ? letEnd.future.then((_) => answer(method, params))
                : answer(method, params);
          });

          group(
            'when you pull Resume all, pull Pause all again while the coordinator\'s run waits, release that run, and end the member\'s turn before releasing its terminal end,',
            () {
              late AgentColumns stored;

              setUpAll(() async {
                await world.pauses.resumeAll();
                await until(
                  () => world.runsOf(coordinator.chatId).length == 2,
                );
                await until(
                  () => !(world.list.rowOf(member.chatId)?.pausing ?? true),
                );
                await world.pauses.pauseAll();
                letRun.complete();
                // Met on its way, it stops as it's up (S696).
                await until(
                  () => world.stateOf(coordinator.chatId).pausedAt != null,
                  what: 'the coordinator paused again',
                );
                await turnEnded(world, member, 'pm-older-m-2', later: true);
                // Keep its terminal until the transcript's turn end was
                // observed, so pausing cannot remove that transient row first.
                world.terminals.status(member.id, 'idle');
                letEnd.complete();
                await until(
                  () =>
                      world.stateOf(member.chatId).pausedAt != null &&
                      !owesStep(world.agents.recordOf(member.chatId)),
                );
                stored = world.stateOf(member.chatId);
              });

              test(
                'then the member stays held, paused by the newer Pause all, the older Resume all bringing it nowhere.',
                () {
                  expect(
                    (
                      stored.pausedAt != null,
                      stored.resuming,
                      stored.inPauseAll,
                    ),
                    (true, false, true),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given no chat held by Pause all, and four idle Claude chats with their sessions as the server stops: "pm-paused-again", held by Pause all, `sleep 600` left running, brought back by Resume all, then paused by you; "pm-failed", held by Pause all, `sleep 600` left running, whose resume by Resume all hc refused; "pm-owed-all", held by Pause all, `sleep 600` left running, its terminal still ending as Resume all took it; and "pm-owed-own", paused by you, its terminal still ending as you resumed it, before its resume was marked,',
        () {
          late PauseWorld before;
          late AgentView pausedAgain;
          late AgentView failed;
          late AgentView owedAll;
          late AgentView owedOwn;
          late int pausedAgainRuns;
          late int failedRuns;

          setUpAll(() async {
            await holdNoChat(builder);
            before = await PauseWorld.start(
              builder,
              stopWithin: const Duration(seconds: 1),
            );
            final answer = before.core.onCall;

            final String againPath;
            (pausedAgain, againPath) = await idleChat(
              before,
              'pm-paused-again',
              leftRunning: 'sleep 600',
            );
            await before.pauses.pauseAll();
            await until(
              () => before.stateOf(pausedAgain.chatId).pausedAt != null,
            );
            await before.pauses.resumeAll();
            final back = await before.readyResumed(pausedAgain);
            await until(
              () => !owesStep(before.agents.recordOf(pausedAgain.chatId)),
            );
            await before.labelSession(
              back.id,
              sessionId: 'pm-paused-again',
              path: againPath,
            );
            await before.status(back.id, 'idle');
            await before.pauses.pause(pausedAgain.chatId);

            (failed, _) = await idleChat(
              before,
              'pm-failed',
              leftRunning: 'sleep 600',
            );
            await before.pauses.pauseAll();
            await until(() => before.stateOf(failed.chatId).pausedAt != null);
            before.core.onCall = (method, params) =>
                method == 'terminal.run' &&
                    (params['labels'] as Map?)?['ruddr.chat'] ==
                        '${failed.chatId}'
                ? throw FakeHcError('refused', 'no room for it')
                : answer(method, params);
            await before.pauses.resumeAll();
            await until(
              () => !owesStep(before.agents.recordOf(failed.chatId)),
            );

            (owedAll, _) = await idleChat(
              before,
              'pm-owed-all',
              leftRunning: 'sleep 600',
            );
            final ending = <String>{owedAll.id};
            before.core.onCall = (method, params) =>
                method == 'terminal.kill' && ending.contains(params['terminal'])
                ? FakeHcCore.noReply
                : answer(method, params);
            await before.pauses.pauseAll();
            await until(() => before.stateOf(owedAll.chatId).pausing);
            await before.pauses.resumeAll();
            // Resume all took its pause under way: it resumes after it.
            await until(
              () =>
                  before.agents.recordOf(owedAll.chatId)?.openPause?.goal ==
                  m.PauseGoal.resume,
            );

            (owedOwn, _) = await idleChat(before, 'pm-owed-own');
            ending.add(owedOwn.id);
            await before.pauses.begin(owedOwn.chatId);
            await until(() => before.stateOf(owedOwn.chatId).pausing);
            unawaited(
              before.agents
                  .resume(owedOwn.chatId)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
            // Your resume took its pause under way: it resumes after it.
            await until(
              () =>
                  before.agents.recordOf(owedOwn.chatId)?.openPause?.goal ==
                  m.PauseGoal.resume,
            );
            pausedAgainRuns = before.runsOf(pausedAgain.chatId).length;
            failedRuns = before.runsOf(failed.chatId).length;
            await before.close();
            before.core.onCall = answer;
          });

          group(
            'when the server starts again, hc ends the two terminals, and the two owed resumes are back,',
            () {
              late PauseWorld after;
              late Map<int, Chat> stored;
              late Map<int, List<List<String>>> runs;
              late bool endedBeforeRun;

              setUpAll(() async {
                after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await after.readyResumed(owedAll);
                await after.readyResumed(owedOwn);
                await until(
                  () =>
                      after.agents.recordOf(owedAll.chatId)?.stand
                          is m.Running &&
                      after.agents.recordOf(owedOwn.chatId)?.stand is m.Running,
                  what: 'the two back, their ways back over',
                );
                stored = {
                  for (final agent in [pausedAgain, failed, owedAll, owedOwn])
                    agent.chatId: (await Chat.db.findById(
                      builder.build(),
                      agent.chatId,
                    ))!,
                };
                runs = {
                  for (final agent in [pausedAgain, failed, owedAll, owedOwn])
                    agent.chatId: after.runsOf(agent.chatId),
                };
                final calls = after.core.calls;
                endedBeforeRun =
                    calls.lastIndexWhere(
                      (call) =>
                          call.$1 == 'terminal.kill' &&
                          call.$2['terminal'] == owedAll.id,
                    ) <
                    calls.lastIndexWhere(
                      (call) =>
                          call.$1 == 'terminal.run' &&
                          (call.$2['labels'] as Map?)?['ruddr.chat'] ==
                              '${owedAll.chatId}',
                    );
              });

              test('then "pm-paused-again" stays paused, as you left it.', () {
                final chat = stored[pausedAgain.chatId]!.agentState;
                expect(
                  (
                    chat.pausedAt != null,
                    chat.resuming,
                    runs[pausedAgain.chatId]!.length,
                  ),
                  (true, false, pausedAgainRuns),
                );
              });

              test('then "pm-failed" stays paused, no longer held.', () {
                final chat = stored[failed.chatId]!.agentState;
                expect(
                  (
                    chat.pausedAt != null,
                    chat.inPauseAll,
                    runs[failed.chatId]!.length,
                  ),
                  (true, false, failedRuns),
                );
              });

              test(
                'then "pm-owed-all" ended its terminal before it came back with its session.',
                () {
                  expect(
                    (
                      endedBeforeRun,
                      stored[owedAll.chatId]!.agentState.pausedAt,
                    ),
                    (true, null),
                  );
                  expect(
                    runs[owedAll.chatId]!.last,
                    containsAllInOrder(['--resume', 'pm-owed-all']),
                  );
                },
              );

              test('then "pm-owed-own" came back with its session.', () {
                expect(stored[owedOwn.chatId]!.agentState.pausedAt, isNull);
                expect(
                  runs[owedOwn.chatId]!.last,
                  containsAllInOrder(['--resume', 'pm-owed-own']),
                );
              });

              test(
                'then neither owed resume is owed any longer, on disk.',
                () {
                  expect(
                    (
                      owesStepOnDisk(stored[owedAll.chatId]!),
                      owesStepOnDisk(stored[owedOwn.chatId]!),
                    ),
                    (false, false),
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
