import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Agents follow the launch (SPEC §8.6): a live agent launched under an
/// older launch than the server's is relaunched under this one at its next
/// idle moment, its turn ended and nothing it started still running, and
/// comes back as it ran (§8.5): the same chat and session, with the model,
/// effort and permission mode its session last ran with (S48), and a token
/// of its own. No pause
/// shows in its chat, a coordinator goes once its members did, and a
/// relaunch hc doesn't take is resumed once hc is back.
void main() {
  withServerpod('Agents follow the launch', (builder, _) {
    /// The index in hc's calls of its first kill of [agentId], or -1.
    int killIndex(PauseWorld world, String agentId) =>
        world.core.calls.indexWhere(
          (call) =>
              call.$1 == 'terminal.kill' && call.$2['terminal'] == agentId,
        );

    /// Claude's line of a Bash call's result that runs task [taskId] in
    /// the background, at [at].
    String backgroundStarted(String taskId, DateTime at) => jsonEncode({
      'type': 'user',
      'uuid': 'started-$taskId',
      'timestamp': at.toIso8601String(),
      'message': {
        'content': [
          {
            'type': 'tool_result',
            'tool_use_id': 'toolu_$taskId',
            'content': 'Command running in background with ID: $taskId.',
          },
        ],
      },
      'toolUseResult': {
        'stdout': '',
        'stderr': '',
        'interrupted': false,
        'backgroundTaskId': taskId,
      },
    });

    /// Claude's line where the agent takes task [taskId]'s notification at
    /// rest, at [at].
    String backgroundEnded(String taskId, DateTime at) => jsonEncode({
      'type': 'user',
      'uuid': 'ended-$taskId',
      'timestamp': at.toIso8601String(),
      'origin': {'kind': 'task-notification'},
      'message': {
        'content':
            '<task-notification>\n'
            '<task-id>$taskId</task-id>\n'
            '<tool-use-id>toolu_$taskId</tool-use-id>\n'
            '<status>completed</status>\n'
            '<summary>Background command "Sleep" completed (exit code 0)'
            '</summary>\n'
            '</task-notification>',
      },
    });

    group(
      'Given Claude launched before the token with --model opus --effort max, reporting session "s39-old", its turn ended, its reply by claude-opus-5-5, '
      'and Claude launched under the launch now, its turn ended,',
      () {
        late PauseWorld before;
        late AgentView old;
        late AgentView current;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          old = await claudeIn(
            before,
            session: 's39-old',
            model: 'opus',
            effort: 'max',
            replyModel: 'claude-opus-5-5',
            state: 'done',
          );
          current = await claudeIn(before, session: 's39-now', state: 'done');
          await asLaunchedBefore(builder, before, old);
          await before.close();
        });

        group('when the server starts with the launch now,', () {
          late PauseWorld after;
          late List<String> resumed;
          late ChatPage page;
          late Chat row;
          late Chat caller;

          setUpAll(() async {
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            await until(
              () =>
                  after.resumedAgentOf(old) != null &&
                  after.stateOf(old.chatId).hcAddress ==
                      after.resumedAgentOf(old)!.id,
            );
            resumed = after.runsOf(old.chatId).last;
            page = await after.streams.page(old.chatId);
            row = (await Chat.db.findById(builder.build(), old.chatId))!;
            caller = await after.team.callerOf(tokenOf(after.core, old.chatId));
          });

          test(
            'then its agent comes back on its session, on the claude-opus-5-5 it ran with and its launch\'s effort max.',
            () {
              expect(
                resumed,
                containsAllInOrder([
                  '--model',
                  'claude-opus-5-5',
                  '--effort',
                  'max',
                  '--resume',
                  's39-old',
                ]),
              );
            },
          );

          test('then its old agent was stopped.', () {
            expect(after.callsTo(old.id), contains('terminal.kill'));
          });

          test(
            'then the agent that came back calls the agents\' CLI as its chat, with a token of its own.',
            () {
              expect(caller.id, old.chatId);
            },
          );

          test('then its terminal is labelled with the launch now.', () {
            expect(
              (runOf(after.core, old.chatId)['labels'] as Map)['ruddr.launch'],
              '${LaunchRecipe.version}',
            );
          });

          test('then its chat shows no pause or resume line.', () {
            expect(
              page.items.where(
                (item) =>
                    item.kind == ChatItemKind.paused ||
                    item.kind == ChatItemKind.resumed,
              ),
              isEmpty,
            );
          });

          test(
            'then its chat keeps the model claude-opus-5-5 and the effort max, and its mark is gone.',
            () {
              expect(
                (
                  row.model,
                  row.effort,
                  row.launchKept,
                  row.agentState.relaunching,
                ),
                ('claude-opus-5-5', 'max', true, false),
              );
            },
          );

          test(
            'then the agent launched under the launch now runs on, untouched.',
            () {
              expect(
                (
                  after.callsTo(current.id).contains('terminal.kill'),
                  after.runsOf(current.chatId).length,
                ),
                (false, 1),
              );
            },
          );
        });
      },
    );

    group(
      'Given two Claude agents launched before the token: "s39-busy", mid-turn, and "s39-idle", its turn ended,',
      () {
        late PauseWorld before;
        late AgentView busy;
        late AgentView idle;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          busy = await claudeIn(before, session: 's39-busy', state: 'working');
          idle = await claudeIn(before, session: 's39-idle', state: 'done');
          await asLaunchedBefore(builder, before, busy);
          await asLaunchedBefore(builder, before, idle);
          await before.close();
        });

        group('when the server starts with the launch now,', () {
          late PauseWorld after;

          setUpAll(() async {
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            await until(() => after.resumedAgentOf(idle) != null);
          });

          test(
            'then the one whose turn ended is relaunched, and the one mid-turn runs on.',
            () {
              expect(
                (killIndex(after, idle.id) >= 0, killIndex(after, busy.id)),
                (true, -1),
              );
            },
          );

          group('and the one mid-turn ends its turn after it,', () {
            late int endedAt;

            setUpAll(() async {
              endedAt = after.core.calls.length;
              // Not waited for in the fleet: its relaunch may end it at once.
              after.terminals.status(busy.id, 'done');
              await until(() => after.resumedAgentOf(busy) != null);
            });

            test('then it is relaunched once its turn ended.', () {
              expect(killIndex(after, busy.id), greaterThanOrEqualTo(endedAt));
            });
          });
        });
      },
    );

    group(
      'Given two Claude agents launched before the token, their turns ended: '
      '"s39-bg" with a background task still running, and "s39-free",',
      () {
        late PauseWorld before;
        late AgentView running;
        late AgentView free;
        late String path;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 4),
          );
          running = await claudeIn(
            before,
            session: 's39-bg',
            state: 'done',
            lines: [backgroundStarted('b39task', at)],
          );
          path =
              (before.terminals.records[running.id]!['labels']
                      as Map)['ruddr.transcript']
                  as String;
          free = await claudeIn(before, session: 's39-free', state: 'done');
          await asLaunchedBefore(builder, before, running);
          await asLaunchedBefore(builder, before, free);
          await before.close();
        });

        group('when the server starts with the launch now,', () {
          late PauseWorld after;

          setUpAll(() async {
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            await until(() => after.resumedAgentOf(free) != null);
          });

          test(
            'then the one with nothing running is relaunched, and the other runs on.',
            () {
              expect(
                (killIndex(after, free.id) >= 0, killIndex(after, running.id)),
                (true, -1),
              );
            },
          );

          group(
            'and the other takes its task\'s notification, and its turn ends after it,',
            () {
              late int endedAt;

              setUpAll(() async {
                endedAt = after.core.calls.length;
                final noticeAt = DateTime.now().toUtc();
                // The notice begins a turn of its own, which its transcript
                // ends, as Claude's does (compaction.md, At rest).
                await appendLines(path, [
                  backgroundEnded('b39task', noticeAt),
                ]);
                await after.status(running.id, 'working');
                await appendLines(path, [
                  claudeTurnEnd(
                    'e39',
                    noticeAt.add(const Duration(seconds: 1)),
                  ),
                ]);
                // Not waited for in the fleet: its relaunch may end it at once.
                after.terminals.status(running.id, 'done');
                await until(() => after.resumedAgentOf(running) != null);
              });

              test('then it is relaunched once its task ended.', () {
                expect(
                  killIndex(after, running.id),
                  greaterThanOrEqualTo(endedAt),
                );
              });
            },
          );
        });
      },
    );

    group(
      'Given a coordinator and its member "reviewer", both launched before the token, their turns ended,',
      () {
        late PauseWorld before;
        late AgentView coordinator;
        late AgentView member;

        setUpAll(() async {
          before = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await claudeIn(
            before,
            session: 's39-coordinator',
            state: 'done',
          );
          final named = await before.team.start(
            tokenOf(before.core, coordinator.chatId),
            role: 'implementer',
            task: 'Fix the parser',
            name: 'reviewer',
          );
          final chat = before.agents.chats.values.singleWhere(
            (chat) =>
                chat.coordinatorChatId == coordinator.chatId &&
                chat.memberName == named,
          );
          await until(() => before.agents.agentOf(chat.id!) != null);
          member = before.agents.agentOf(chat.id!)!;
          final path = '${(await scratchFolder()).path}/s39-member.jsonl';
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          await writeLines(path, [
            claudeReply('reply-member', 'Fixed.', at, tokens: 30000),
            claudeTurnEnd('end-member', at),
          ]);
          await before.labelSession(
            member.id,
            sessionId: 's39-member',
            path: path,
          );
          await before.status(member.id, 'done');
          await until(() => before.agents.waitingCount(chat.id!) == 0);
          // Its task went in and its turn ended: its line, then its end
          // (S207).
          final ended = DateTime.now().toUtc();
          await appendLines(path, [
            claudePrompt('task-member', 'Fix the parser', ended),
            claudeTurnEnd('task-end-member', ended),
          ]);
          await rowRead(
            before.list,
            chat.id!,
            (row) => row.lastTurnEndedAt == ended,
          );
          await asLaunchedBefore(builder, before, coordinator);
          await asLaunchedBefore(builder, before, member);
          await before.close();
        });

        group('when the server starts with the launch now,', () {
          late PauseWorld after;
          late int memberBack;

          setUpAll(() async {
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            await until(
              () => after.logLines.contains(
                'chat ${coordinator.chatId}\'s relaunch waits for its members',
              ),
            );
            await until(() => after.resumedAgentOf(member) != null);
            memberBack = after.core.calls.lastIndexWhere(
              (call) =>
                  call.$1 == 'terminal.run' &&
                  (call.$2['labels'] as Map)['ruddr.chat'] ==
                      '${member.chatId}',
            );
            await until(() => after.resumedAgentOf(coordinator) != null);
          });

          test(
            'then the coordinator is relaunched once its member came back from its own.',
            () {
              expect(killIndex(after, coordinator.id), greaterThan(memberBack));
            },
          );

          test('then the member comes back as a child that outlives it.', () {
            expect(
              runOf(after.core, member.chatId)['outlive_parent'],
              isTrue,
            );
          });
        });
      },
    );

    group(
      'Given a coordinator mid-turn and its member "reviewer", both launched before the token, the member\'s turn ended, '
      'and hc holding the member\'s resume,',
      () {
        late PauseWorld before;
        late AgentView coordinator;
        late AgentView member;
        late Completer<void> release;

        setUpAll(() async {
          before = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await claudeIn(
            before,
            session: 's39-busy-coordinator',
            state: 'working',
          );
          final named = await before.team.start(
            tokenOf(before.core, coordinator.chatId),
            role: 'implementer',
            task: 'Fix the parser',
            name: 'reviewer',
          );
          final chat = before.agents.chats.values.singleWhere(
            (chat) =>
                chat.coordinatorChatId == coordinator.chatId &&
                chat.memberName == named,
          );
          await until(() => before.agents.agentOf(chat.id!) != null);
          member = before.agents.agentOf(chat.id!)!;
          final path = '${(await scratchFolder()).path}/s39-away.jsonl';
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          await writeLines(path, [
            claudeReply('reply-away', 'Fixed.', at, tokens: 30000),
            claudeTurnEnd('end-away', at),
          ]);
          await before.labelSession(
            member.id,
            sessionId: 's39-away',
            path: path,
          );
          await before.status(member.id, 'done');
          await until(() => before.agents.waitingCount(chat.id!) == 0);
          // Its task went in and its turn ended: its line, then its end
          // (S207).
          final ended = DateTime.now().toUtc();
          await appendLines(path, [
            claudePrompt('task-away', 'Fix the parser', ended),
            claudeTurnEnd('task-end-away', ended),
          ]);
          await rowRead(
            before.list,
            chat.id!,
            (row) => row.lastTurnEndedAt == ended,
          );
          await asLaunchedBefore(builder, before, coordinator);
          await asLaunchedBefore(builder, before, member);
          await before.close();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final normal = before.core.onCall;
          before.core.onCall = (method, params) =>
              method == 'terminal.run' &&
                  (params['labels'] as Map)['ruddr.chat'] == '${member.chatId}'
              ? release.future.then((_) => normal(method, params))
              : normal(method, params);
        });

        group(
          'when the server starts with the launch now, and the coordinator\'s turn ends while its member\'s resume waits,',
          () {
            late PauseWorld after;
            late int answered;

            setUpAll(() async {
              after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                relaunching: true,
              );
              await until(() => after.runsOf(member.chatId).length == 2);
              await after.status(coordinator.id, 'done');
              await until(
                () => after.logLines.contains(
                  'chat ${coordinator.chatId}\'s relaunch waits for its members',
                ),
              );
              answered = after.core.calls.length;
              release.complete();
              await until(() => after.resumedAgentOf(coordinator) != null);
            });

            test(
              'then the coordinator is relaunched only once its member\'s resume was answered.',
              () {
                expect(
                  killIndex(after, coordinator.id),
                  greaterThanOrEqualTo(answered),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude launched before the token, reporting session "s39-held", its turn ended, '
      'its relaunch under way with hc yet to answer the resume,',
      () {
        late PauseWorld after;
        late AgentView old;
        late Completer<void> release;

        setUpAll(() async {
          final before = await PauseWorld.start(builder);
          old = await claudeIn(before, session: 's39-held', state: 'done');
          await asLaunchedBefore(builder, before, old);
          await before.close();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final normal = before.core.onCall;
          before.core.onCall = (method, params) => method == 'terminal.run'
              ? release.future.then((_) => normal(method, params))
              : normal(method, params);
          after = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            relaunching: true,
          );
          await until(() => after.runsOf(old.chatId).length == 2);
        });

        test(
          'when you send "Go on", and its agent comes back and is ready, '
          'then "Go on" goes into the agent that came back.',
          () async {
            await after.agents.sendToChat(old.chatId, 'Go on');
            release.complete();
            final back = await after.readyResumed(old);
            await until(() => after.typedInto(back.id).isNotEmpty);

            expect(after.typedInto(back.id), ['Go on']);
          },
        );
      },
    );

    group(
      'Given Claude launched before the token, reporting session "s39-refused", its turn ended, '
      'and hc refusing to run anything,',
      () {
        late PauseWorld before;
        late AgentView old;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          old = await claudeIn(before, session: 's39-refused', state: 'done');
          await asLaunchedBefore(builder, before, old);
          await before.close();
          before.terminals.refuseRun = 'spawn_failed';
        });

        group('when the server starts with the launch now,', () {
          late PauseWorld after;
          late Chat row;

          setUpAll(() async {
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            await until(
              () => after.logLines.any(
                (line) =>
                    line.startsWith('could not resume chat ${old.chatId}'),
              ),
            );
            row = (await Chat.db.findById(builder.build(), old.chatId))!;
          });

          test('then its chat is left paused, marked relaunching.', () {
            expect(
              (row.agentState.pausedAt != null, row.agentState.relaunching),
              (true, true),
            );
          });

          group('and hc is back,', () {
            setUpAll(() async {
              after.terminals.refuseRun = null;
              final connections = after.core.connections;
              await after.core.down();
              await until(() => !after.agents.gateway.connected);
              await after.core.restart(
                seq: 0,
                terminals: after.terminals.records.values.toList(),
              );
              await until(() => after.core.connections > connections);
              await until(() => after.resumedAgentOf(old) != null);
            });

            test('then its agent comes back on its session.', () {
              expect(
                after.runsOf(old.chatId).last,
                containsAllInOrder(['--resume', 's39-refused']),
              );
            });
          });
        });
      },
    );

    group(
      'Given Claude launched before the token, reporting session "s39-lane", its turn ended, '
      'and the server started with the launch now, its look for the agent\'s background tasks held,',
      () {
        late PauseWorld after;
        late AgentView old;
        final looked = Completer<void>();
        final release = Completer<bool>();

        setUpAll(() async {
          final before = await PauseWorld.start(builder);
          old = await claudeIn(before, session: 's39-lane', state: 'done');
          await asLaunchedBefore(builder, before, old);
          await before.close();
          after = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            relaunching: true,
            backgroundRunning: (chatId) async {
              if (looked.isCompleted) return false;
              looked.complete();
              return release.future;
            },
          );
          addTearDown(() {
            if (!release.isCompleted) release.complete(false);
          });
          await looked.future;
        });

        group('when you send "Go on" before the look ends,', () {
          setUpAll(() async {
            await after.agents.sendToChat(old.chatId, 'Go on');
            await until(() => after.typedInto(old.id).contains('Go on'));
            release.complete(false);
            await until(
              () => after.logLines.contains(
                'chat ${old.chatId}\'s relaunch waits for its next idle moment',
              ),
            );
          });

          test('then "Go on" goes into its agent.', () {
            expect(after.typedInto(old.id), ['Go on']);
          });

          test('then its agent runs on, not relaunched for now.', () {
            expect(killIndex(after, old.id), -1);
          });
        });
      },
    );

    group(
      'Given a Claude chat launched with --model opus --effort max, marked relaunching and paused to resume session "s39-stopped", '
      'as a server that stopped before its agent came back left it,',
      () {
        late Chat stopped;

        setUpAll(() async {
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
          stopped = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder.path,
                createdAt: DateTime.now().toUtc(),
                avatarSeed: 'r3r9',
                sessionId: 's39-stopped',
                model: 'opus',
                effort: 'max',
                launchKept: true,
              ),
              AgentColumns(
                pausedAt: DateTime.now().toUtc(),
                relaunching: true,
              ),
            ),
          );
        });

        group('when the server starts,', () {
          late PauseWorld world;
          late List<ChatItemKind> lines;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            await until(() => world.agentOf(stopped.id!)?.live ?? false);
            await until(() => !world.stateOf(stopped.id!).relaunching);
            lines = [
              for (final item in (await world.streams.page(stopped.id!)).items)
                if (item.kind == ChatItemKind.paused ||
                    item.kind == ChatItemKind.resumed)
                  item.kind,
            ];
          });

          test(
            'then its agent comes back with --model opus --effort max on its session.',
            () {
              expect(world.runsOf(stopped.id!).single.sublist(10), [
                '--model',
                'opus',
                '--effort',
                'max',
                '--resume',
                's39-stopped',
              ]);
            },
          );

          test('then its chat shows no pause.', () {
            expect(lines, isEmpty);
          });
        });
      },
    );

    group(
      'Given a Claude chat marked relaunching and resuming session "s39-joins", '
      'as a server that stopped before hc answered its resume left it, '
      'and the terminal hc ran for it under the launch now,',
      () {
        late Chat chat;
        late FakeHcCore core;

        setUpAll(() async {
          final folder = await Directory.systemTemp.createTemp('work.');
          addTearDown(() => folder.delete(recursive: true));
          chat = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder.path,
                createdAt: DateTime.now().toUtc(),
                avatarSeed: 'r3j1',
                sessionId: 's39-joins',
              ),
              AgentColumns(
                pausedAt: DateTime.now().toUtc(),
                resuming: true,
                relaunching: true,
              ),
            ),
          );
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          core.terminals = [
            terminalRecord(
              't41',
              labels: {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${chat.id}',
                'ruddr.launch': '${LaunchRecipe.version}',
                'ruddr.session': 's39-joins',
                'ruddr.s.s39-joins': jsonEncode({
                  'path': '/scratch/s39-joins.jsonl',
                  'source': 'resume',
                  'at': 1794034700000,
                }),
              },
              status: {'state': 'idle'},
            ),
          ];
          // Run for its resume, so after its pause (S168: an unlabelled
          // terminal made before it isn't the resume's).
          core.terminals.single['created_ms'] =
              DateTime.now().millisecondsSinceEpoch;
        });

        group('when the server starts again,', () {
          late PauseWorld world;
          late Chat stored;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              core: core,
              relaunching: true,
            );
            await until(() => world.stateOf(chat.id!).hcAddress == 't41');
            await until(() => !world.stateOf(chat.id!).relaunching);
            stored = (await Chat.db.findById(builder.build(), chat.id!))!;
          });

          test(
            'then that terminal joins the chat, no longer paused or marked relaunching on disk.',
            () {
              expect(
                (
                  stored.agentState.hcAddress,
                  stored.agentState.pausedAt,
                  stored.agentState.relaunching,
                ),
                ('t41', null, false),
              );
            },
          );

          test('then hc is asked to run nothing.', () {
            expect(world.runsOf(chat.id!), isEmpty);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
