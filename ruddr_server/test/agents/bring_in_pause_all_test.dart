import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show Asker;
import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_chats.dart'
    show holdNoChat, idleChat, noEarlierChats;
import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/outside_homes.dart';

/// A session you bring in while it runs elsewhere, met by Pause all where
/// it waits (S696; SPEC §8.5, §21): it's held there, whatever becomes of
/// the process that has it, a restart of the server included, and comes in
/// once, after Resume all. One whose agent has yet to load it, or never
/// does (S693), has that agent ended at once, and Resume all brings it in
/// again.
void main() {
  withServerpod(
    'A session coming in under Pause all',
    (builder, _) {
      var brought = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5e55e693-0000-4a1a-8a1b-${'${++brought}'.padLeft(12, '0')}';

      group(
        'Given Codex\'s session open in another process, brought in and waiting for you to close it there, and Pause all pulled,',
        () {
          late OutsideHomes homes;
          late PauseWorld world;
          late OutsideProcess holder;
          late String session;
          late int chatId;
          var sessions = 0;

          setUp(() async {
            await holdNoChat(builder);
            homes = await OutsideHomes.create();
            world = await PauseWorld.start(builder, outside: homes.sessions);
            world.terminals.outside = homes.sessions;
            final folder = await homes.folder('paused-while-coming');
            session = '5e55e540-0697-4a1a-8a1a-00000000000${++sessions}';
            await homes.codexRollout(session, cwd: folder);
            holder = await OutsideProcess.start(
              holding:
                  (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                      .lockOf(session),
            );
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: folder,
                session: session,
              ),
            )).chatId;
            await until(
              () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
              what: 'its session waiting to be closed',
            );
            await world.pauses.pauseAll();
          });

          test(
            'when nothing more comes, '
            'then its row says it\'s paused by Pause all, coming in no more.',
            () {
              final row = world.list.rowOf(chatId)!;

              expect(
                (row.inPauseAll, row.pausedAt != null, row.comingIn),
                (true, true, null),
              );
            },
          );

          test(
            'when you pull Resume all, then close it there, '
            'then it comes in, launched once.',
            () async {
              await world.pauses.resumeAll();
              Process.killPid(holder.pid);
              await until(
                () => world.agents.rowOf(chatId)?.hcAddress != null,
                what: 'its terminal',
              );

              expect(world.runsOf(chatId), hasLength(1));
            },
          );

          test(
            'when the server stops, you close it there, the server starts again, and you pull Resume all, '
            'then it ran nothing till then, and comes in, launched once.',
            () async {
              await world.close();
              Process.killPid(holder.pid);
              await until(() => !holder.running, what: 'it closed there');
              final again = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                outside: homes.sessions,
              );
              await again.agents.ready;
              final before = again.runsOf(chatId).length;
              await again.pauses.resumeAll();
              await until(
                () => again.agents.rowOf(chatId)?.hcAddress != null,
                what: 'its terminal',
              );

              expect([before, again.runsOf(chatId).length], [0, 1]);
            },
          );
        },
      );

      group(
        'Given a Claude session at work in a process of its own, brought in, and Pause all pulled as it waits for that turn\'s end,',
        () {
          late OutsideHomes homes;
          late PauseWorld world;
          late OutsideProcess there;
          late String session;
          late int chatId;

          setUp(() async {
            await holdNoChat(builder);
            homes = await OutsideHomes.create();
            world = await PauseWorld.start(
              builder,
              outside: homes.sessions,
              sessionPoll: const Duration(milliseconds: 20),
            );
            world.terminals.outside = homes.sessions;
            final folder = await homes.folder('at-work-there');
            session = newSession();
            await homes.claudeSession(session, cwd: folder);
            there = await homes.claudeRuns(session, working: true);
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            )).chatId;
            await until(
              () => world.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
              what: 'its session waiting for its turn\'s end',
            );
            await world.pauses.pauseAll();
            await until(
              () => world.agents.heldByAll(chatId),
              what: 'its chat held',
            );
          });

          test(
            'when its turn there ends, and another you bring in after that is in, '
            'then its process there runs on, nothing of it started here.',
            () async {
              await homes.claudeRests(session, there);
              final other = newSession();
              final folder = await homes.folder('brought-in-after');
              await homes.claudeSession(other, cwd: folder);
              final otherThere = await homes.claudeRuns(other, working: true);
              final otherChat = (await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: other,
                ),
              )).chatId;
              await homes.claudeRests(other, otherThere);
              await until(
                () => world.runsOf(otherChat).isNotEmpty,
                what: 'the other in',
              );

              expect(
                (there.running, world.runsOf(chatId).length),
                (true, 0),
              );
            },
          );

          test(
            'when its turn there ends, and you pull Resume all, '
            'then it comes in, launched once, its process there ended.',
            () async {
              await homes.claudeRests(session, there);
              await world.pauses.resumeAll();
              await until(
                () => world.agents.rowOf(chatId)?.hcAddress != null,
                what: 'its terminal',
              );

              expect(
                (there.running, world.runsOf(chatId).length),
                (false, 1),
              );
            },
          );
        },
      );

      test(
        'Given a chat at rest that Pause all holds, and Claude\'s session "Check the build", running nowhere, '
        'when an agent brings that session in, '
        'then it\'s in at rest, nothing of it held or started (S944).',
        () async {
          await holdNoChat(builder);
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('at-rest-under-pause-all');
          final session = newSession();
          await homes.claudeSession(session, cwd: folder);
          final world = await PauseWorld.start(
            builder,
            outside: homes.sessions,
          );
          final (held, _) = await idleChat(world, 's944-held');
          await world.pauses.pauseAll();
          await until(
            () => world.agents.heldByAll(held.chatId),
            what: 'the chat held by Pause all',
          );

          final start = await world.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
            ),
            by: Asker.agent,
          );

          expect(
            (
              start.coming,
              world.agents.asleep(start.chatId),
              world.agents.heldByAll(start.chatId),
              world.runsOf(start.chatId).length,
            ),
            (null, true, false, 0),
          );
        },
      );

      group(
        'Given a Claude session brought in, idle to hc and yet to load, with "Go on." sent to it,',
        () {
          late PauseWorld world;
          late AgentView loading;

          setUp(() async {
            await noEarlierChats(builder);
            final homes = await OutsideHomes.create();
            final folder = await homes.folder('paused-while-loading');
            final session = newSession();
            await homes.claudeSession(session, cwd: folder);
            await homes.claudeRuns(session);
            world = await PauseWorld.start(builder, outside: homes.sessions);
            world.terminals
              ..outside = homes.sessions
              ..nextLoads = false
              ..onRun = (terminal) => world.terminals.status(terminal, 'idle');
            loading = (await world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            )).agent;
            await world.agents.sendToChat(loading.chatId, 'Go on.');
          });

          group('when you pull Pause all,', () {
            setUp(() async {
              await world.pauses.pauseAll();
              await until(
                () => world.list.rowOf(loading.chatId)?.pausedAt != null,
                what: 'its chat paused',
              );
            });

            test('then its agent is ended, nothing typed into it.', () {
              expect(
                [
                  world.agents.agentOf(loading.chatId)?.live ?? false,
                  world.typedInto(loading.id),
                ],
                [false, <String>[]],
              );
            });

            test('then its chat is paused by Pause all.', () {
              expect(world.list.rowOf(loading.chatId)?.inPauseAll, isTrue);
            });

            test('then "Go on." waits in its chat.', () {
              expect(
                [
                  for (final it in world.agents.heldOf(loading.chatId)) it.text,
                ],
                ['Go on.'],
              );
            });
          });

          group('when you pull Pause all, then Resume all,', () {
            late String again;

            setUp(() async {
              await world.pauses.pauseAll();
              await until(
                () => world.list.rowOf(loading.chatId)?.pausedAt != null,
                what: 'its chat paused',
              );
              await world.pauses.resumeAll();
              await until(
                () => switch (world.agents.agentOf(loading.chatId)) {
                  final agent? =>
                    agent.id != loading.id &&
                        world.typedInto(agent.id).isNotEmpty,
                  null => false,
                },
                what: 'the message typed into its next agent',
              );
              again = world.agents.agentOf(loading.chatId)!.id;
            });

            test('then its session comes in, launched once more.', () {
              expect(world.runsOf(loading.chatId), hasLength(2));
            });

            test('then its new agent gets "Go on.".', () {
              expect(world.typedInto(again), ['Go on.']);
            });
          });
        },
      );

      group(
        'Given a Claude session brought in that never loads, its start called with no status,',
        () {
          late PauseWorld world;
          late AgentView silent;

          setUp(() async {
            await noEarlierChats(builder);
            final homes = await OutsideHomes.create();
            final folder = await homes.folder('paused-never-loaded');
            final session = newSession();
            await homes.claudeSession(session, cwd: folder);
            await homes.claudeRuns(session);
            world = await PauseWorld.start(
              builder,
              outside: homes.sessions,
              startLimit: const Duration(milliseconds: 200),
            );
            world.terminals
              ..outside = homes.sessions
              ..nextLoads = false
              ..onRun = (terminal) => world.terminals.status(terminal, 'idle');
            silent = (await world.agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                stop: true,
              ),
            )).agent;
            await until(
              () =>
                  world.list.rowOf(silent.chatId)?.stopped ==
                  AgentStop.noStatus,
              what: 'its start called',
            );
          });

          group('when you pull Pause all,', () {
            setUp(() async {
              await world.pauses.pauseAll();
              await until(
                () => world.list.rowOf(silent.chatId)?.pausedAt != null,
                what: 'its chat paused',
              );
            });

            test('then its agent is ended.', () {
              expect(
                world.agents.agentOf(silent.chatId)?.live ?? false,
                isFalse,
              );
            });

            test('then its chat is paused by Pause all.', () {
              expect(world.list.rowOf(silent.chatId)?.inPauseAll, isTrue);
            });
          });

          test(
            'when you pull Pause all, then Resume all, '
            'then its session comes in, its new agent at rest.',
            () async {
              await world.pauses.pauseAll();
              await until(
                () => world.list.rowOf(silent.chatId)?.pausedAt != null,
                what: 'its chat paused',
              );
              await world.pauses.resumeAll();
              await until(
                () =>
                    world.list.rowOf(silent.chatId)?.status?.state ==
                    AgentState.idle,
                what: 'its new agent at rest',
              );

              expect(world.runsOf(silent.chatId), hasLength(2));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
