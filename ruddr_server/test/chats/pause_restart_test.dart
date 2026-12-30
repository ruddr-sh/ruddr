import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../agents/support/outside_homes.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'What waits across a pause\'s mark and a restart',
    (builder, _) {
      /// Launches Claude in [world], idle, reporting [session], with a
      /// turn that ended 5 seconds ago.
      Future<AgentView> idleChat(PauseWorld world, String session) async {
        final agent = await world.launch();
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', at, tokens: 40000),
          claudeTurnEnd('end', at),
        ]);
        await world.labelSession(agent.id, sessionId: session, path: path);
        await world.status(agent.id, 'idle');
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.lastTurnEndedAt == at,
        );
        return agent;
      }

      /// Leaves hc's answers to `terminal.kill` unsent, and returns how to
      /// answer them again from then on.
      void Function() unansweredKills(PauseWorld world) {
        final answer = world.core.onCall;
        world.core.onCall = (method, params) => method == 'terminal.kill'
            ? FakeHcCore.noReply
            : answer(method, params);
        return () => world.core.onCall = answer;
      }

      Future<Object?> outcomeOf(Future<Object?> future) =>
          future.then<Object?>((_) => null, onError: (Object error) => error);

      group(
        'Given an idle Claude chat reporting session "pr-live", marked pausing as the server stopped, its terminal still running,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            agent = await idleChat(before, 'pr-live');
            final answerKills = unansweredKills(before);
            unawaited(outcomeOf(before.pauses.pause(agent.chatId)));
            // Its kill reached hc, which never answers it.
            await until(
              () => before.callsTo(agent.id).contains('terminal.kill'),
            );
            await before.close();
            answerKills();
          });

          group('when the server starts again,', () {
            late Chat stored;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.stateOf(agent.chatId).pausedAt != null);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then it ends the terminal and finishes the pause.', () {
              expect(
                (
                  stored.agentState.pausedAt != null,
                  stored.agentState.pausing,
                  stored.sessionId,
                ),
                (true, false, 'pr-live'),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat paused to resume session "pr-wakes", with "First" waiting for it as the server stopped, its resume refused by hc,',
        () {
          late PauseWorld before;
          late AgentView paused;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (paused, _) = await before.pausedChat('pr-wakes');
            before.terminals.refuseRun = 'spawn_failed';
            await before.agents.sendToChat(paused.chatId, 'First');
            await until(
              () => before.logLines.any(
                (line) => line.startsWith(
                  'could not resume chat ${paused.chatId} for its message',
                ),
              ),
            );
            await before.close();
            before.terminals.refuseRun = null;
          });

          group('when the server starts again,', () {
            late List<List<String>> runs;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.runsOf(paused.chatId).length == 3);
              runs = after.runsOf(paused.chatId);
            });

            test('then it resumes the chat for it, with its session.', () {
              expect(runs.last, containsAllInOrder(['--resume', 'pr-wakes']));
            });
          });
        },
      );

      group(
        'Given an idle Claude chat reporting session "pr-send", marked pausing, its terminal\'s end unanswered,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await idleChat(world, 'pr-send');
            unansweredKills(world);
            unawaited(outcomeOf(world.pauses.pause(agent.chatId)));
            await until(() => world.stateOf(agent.chatId).pausing);
          });

          group('when you send its agent "Via send",', () {
            late List<String> typed;
            late List<(String, HeldState)> held;

            setUpAll(() async {
              await world.agents.sendToChat(agent.chatId, 'Via send');
              await world.agents.gateway.get(agent.id);
              typed = world.typedInto(agent.id);
              held = await heldOnDisk(builder, agent.chatId);
            });

            test('then nothing is typed into it.', () {
              expect(typed, isEmpty);
            });

            test('then it waits on disk.', () {
              expect(held, [('Via send', HeldState.waiting)]);
            });
          });
        },
      );

      group(
        'Given an idle Claude chat reporting session "pr-compact", marked pausing, its terminal\'s end unanswered,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await idleChat(world, 'pr-compact');
            unansweredKills(world);
            unawaited(outcomeOf(world.pauses.pause(agent.chatId)));
            await until(() => world.stateOf(agent.chatId).pausing);
          });

          group('when you compact it,', () {
            late List<m.CompactionRec> waiting;
            late List<String> typed;

            setUpAll(() async {
              await world.compactor.compact(agent.chatId);
              // After any typing a /compact would start.
              await pumpEventQueue();
              await world.agents.gateway.get(agent.id);
              // Yours waits on its record, which keeps what waits (S168):
              // its row is written once it's handed to hc.
              waiting = [
                for (final it
                    in world.agents.recordOf(agent.chatId)!.compactions)
                  if (it.open) it,
              ];
              typed = world.typedInto(agent.id);
            });

            test(
              'then no /compact is recorded or typed after the mark: yours waits, asked (S165).',
              () {
                expect(
                  waiting.map((it) => (it.cause, it.typedAt)).toList(),
                  [(m.CompactionFor.you, null)],
                );
                expect(typed, isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator, idle with its session, and "Ask @reviewer for a second pass" waiting in its chat for its paused member "reviewer", whose resume hc refuses,',
        () {
          late PauseWorld world;
          late AgentView coordinator;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            coordinator = await idleChat(world, 'pr-coord');
            final name = await world.team.start(
              tokenOf(world.core, coordinator.chatId),
              role: 'implementer',
              name: 'reviewer',
              task: 'Review the change',
            );
            final reviewer = world.agents.chats.values.singleWhere(
              (chat) =>
                  chat.coordinatorChatId == coordinator.chatId &&
                  chat.memberName == name,
            );
            await until(() => world.agentOf(reviewer.id!) != null);
            final member = world.agentOf(reviewer.id!)!;
            await world.status(member.id, 'idle');
            final path = '${(await scratchFolder()).path}/pr-reviewer.jsonl';
            await writeLines(path, []);
            await world.labelSession(
              member.id,
              sessionId: 'pr-reviewer',
              path: path,
            );
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('task', 'Review the change', at),
              claudeReply('reviewed', 'Reviewed.', at, tokens: 40000),
              claudeTurnEnd('reviewed-end', at),
            ]);
            await until(() => world.agents.heldOf(reviewer.id!).isEmpty);
            await rowRead(
              world.list,
              reviewer.id!,
              (row) => row.lastTurnEndedAt == at,
            );
            await world.pauses.pause(reviewer.id!);
            world.terminals.refuseRun = 'spawn_failed';
            await world.agents.sendToChat(
              coordinator.chatId,
              'Ask @reviewer for a second pass',
            );
            await until(
              () => world.logLines.any(
                (line) =>
                    line.startsWith('could not resume chat ${reviewer.id}'),
              ),
            );
          });

          group('when you pause the coordinator,', () {
            late bool paused;
            late List<String> typed;
            late List<String?> waiting;

            setUpAll(() async {
              await world.pauses.pause(coordinator.chatId).timeout(hangAfter);
              paused = world.stateOf(coordinator.chatId).pausedAt != null;
              typed = world.typedInto(coordinator.id);
              waiting = [
                for (final item in world.agents.heldOf(coordinator.chatId))
                  item.text,
              ];
            });

            test('then it pauses, not kept up by the message (S685).', () {
              expect(paused, isTrue);
            });

            test('then the message waits in its chat still.', () {
              expect(
                [typed, waiting],
                [
                  isEmpty,
                  ['Ask @reviewer for a second pass'],
                ],
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat marked resuming session "pr-running" as the server stopped, of which hc runs nothing, and a live Claude process whose record names that session,',
        () {
          late Chat chat;
          late OutsideHomes homes;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            final folder = await homes.folder('still-running');
            await homes.claudeSession('pr-running', cwd: folder);
            final process = await OutsideProcess.start();
            await homes.record(
              process.pid,
              sessionId: 'pr-running',
              procStart: process.procStart,
              cwd: folder,
            );
            chat = await Chat.db.insertRow(
              builder.build(),
              withState(
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: folder,
                  createdAt: DateTime.now().toUtc(),
                  avatarSeed: 'a3c4',
                  sessionId: 'pr-running',
                ),
                AgentColumns(
                  pausedAt: DateTime.now().toUtc(),
                  resuming: true,
                ),
              ),
            );
          });

          group('when the server starts again,', () {
            late PauseWorld world;
            late List<List<String>> runs;
            late Chat stored;

            setUpAll(() async {
              world = await PauseWorld.start(
                builder,
                outside: OutsideSessions(
                  homes: {
                    AgentKind.claude: homes.claude,
                    AgentKind.codex: homes.codex,
                  },
                ),
              );
              await until(
                () => world.logLines.any(
                  (line) => line.startsWith('could not resume chat ${chat.id}'),
                ),
              );
              runs = world.runsOf(chat.id!);
              stored = (await Chat.db.findById(builder.build(), chat.id!))!;
            });

            test('then it runs nothing that process may still run.', () {
              expect(runs, isEmpty);
            });

            test('then the chat stays paused, its resume still marked.', () {
              expect(
                (
                  stored.agentState.pausedAt != null,
                  stored.agentState.resuming,
                ),
                (true, true),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
