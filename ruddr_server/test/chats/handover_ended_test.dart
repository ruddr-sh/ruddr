import 'package:ruddr_server/src/agents/agent_machine.dart'
    show AgentRecord, Ended, Paused;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show codexLeftRunning, codexTurnEnd;
import 'support/fake_clock.dart';
import 'support/handover_fixtures.dart';
import 'support/held_sessions.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';
import 'support/resume_world.dart' show ResumeWorld;

/// A move whose next agent ends before your message went in (S738;
/// other-agents.md, *A move that fails*), for each of the four agents as the
/// one moved to: the chat's row, its card, its thread and what its resume
/// starts are the first agent's again, whether the next one's terminal
/// opened or not, and what the move took goes back.
void main() {
  withServerpod(
    'A move whose next agent ends before its first message',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// A new world with [kind] in a chat, idle after a turn on [session],
      /// and [next] picked to take it over (mechanics only).
      Future<(PauseWorld, AgentView)> picked(
        AgentKind kind,
        AgentKind next, {
        required String session,
      }) async {
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
        );
        final first = await idleIn(world, kind, session: session);
        await world.agents.pickAgent(first.chatId, NextAgent(agentKind: next));
        return (world, first);
      }

      /// Waits for the next agent of [first]'s chat to come up, and has hc
      /// say it's blocked on its sign-in: its terminal (mechanics only).
      Future<String> atItsSignIn(PauseWorld world, AgentView first) async {
        await until(
          () =>
              world.agentOf(first.chatId)?.id != first.id &&
              world.agentOf(first.chatId) != null,
          what: 'its next agent',
        );
        final next = world.agentOf(first.chatId)!.id;
        world.terminals.status(next, 'blocked', kind: 'auth', msg: 'Sign in');
        await world.agents.until(
          first.chatId,
          (record) => record.liveTerminal?.status == AgentState.blocked,
          timeout: hangAfter,
        );
        return next;
      }

      /// The agent that comes back in [first]'s chat once its next one ended
      /// in [ended]: its terminal (mechanics only).
      Future<AgentView> backAfter(
        PauseWorld world,
        AgentView first,
        String ended,
      ) async {
        await until(
          () => switch (world.agentOf(first.chatId)) {
            final agent? => agent.id != first.id && agent.id != ended,
            null => false,
          },
          what: 'the first agent, back',
        );
        return world.agentOf(first.chatId)!;
      }

      /// The lines of a move to another agent in [first]'s chat (mechanics
      /// only).
      Future<List<String>> switchesIn(
        PauseWorld world,
        AgentView first,
      ) async => [
        for (final item in (await world.streams.page(first.chatId)).items)
          if (item.kind == ChatItemKind.switchedAgent) item.id,
      ];

      group(
        'Given Codex idle after a turn on session "s738-end1", with Claude picked to take it over, your message "Look again." gone, sent as "s738-end1-send", and Claude standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String next;
          late List<String> gone;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.codex,
              AgentKind.claude,
              session: 's738-end1',
            );
            gone = [];
            final lines = world.agents.linesGone.listen(
              (line) => gone.add(line.id),
            );
            addTearDown(lines.cancel);
            await world.agents.sendToChat(
              first.chatId,
              'Look again.',
              sendId: 's738-end1-send',
            );
            next = await atItsSignIn(world, first);
          });

          group('when Claude\'s process ends there,', () {
            late AgentKind before;
            late List<String> switched;
            late SendFate fate;
            late AgentView back;

            setUpAll(() async {
              before = world.list.rowOf(first.chatId)!.agentKind;
              switched = await switchesIn(world, first);
              world.terminals.exit(next);
              back = await backAfter(world, first, next);
              await until(
                () async =>
                    (await world.agents.sendOnce.fateOf(
                      's738-end1-send',
                    )).kind ==
                    SendFateKind.refused,
                what: 'your message refused',
              );
              fate = await world.agents.sendOnce.fateOf('s738-end1-send');
            });

            test(
              'then the chat\'s row is Codex\'s again, its card naming no other agent.',
              () {
                final row = world.list.rowOf(first.chatId)!;
                expect(
                  [before, row.agentKind, row.nextAgent],
                  [AgentKind.claude, AgentKind.codex, null],
                );
              },
            );

            test(
              'then what resumes is Codex, on session "s738-end1", typed none of your message.',
              () {
                expect(
                  [
                    world.runsOf(first.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    containsAllInOrder(['codex', 'resume', 's738-end1']),
                    isEmpty,
                  ],
                );
              },
            );

            test(
              'then your message is back in its box, saying it couldn\'t move to Claude Code and why.',
              () {
                expect(
                  [fate.kind, fate.reason],
                  [
                    SendFateKind.refused,
                    'this chat couldn\'t move to Claude Code, as its agent didn\'t start',
                  ],
                );
              },
            );

            test('then the line of the move is taken back.', () async {
              expect(
                [switched, gone, await switchesIn(world, first)],
                [hasLength(1), switched, isEmpty],
              );
            });

            test(
              'then the chat is Codex\'s in the database, which the next start reads.',
              () async {
                final kept = await Chat.db.findById(
                  builder.build(),
                  first.chatId,
                );
                expect(
                  [kept?.agentKind, kept?.sessionId],
                  [AgentKind.codex, 's738-end1'],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-end2", with Codex picked to take it over, your message "Look again." gone, sent as "s738-end2-send", and Codex standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String next;
          late List<String> gone;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-end2',
            );
            gone = [];
            final lines = world.agents.linesGone.listen(
              (line) => gone.add(line.id),
            );
            addTearDown(lines.cancel);
            await world.agents.sendToChat(
              first.chatId,
              'Look again.',
              sendId: 's738-end2-send',
            );
            next = await atItsSignIn(world, first);
          });

          group('when Codex\'s process ends there,', () {
            late AgentKind before;
            late List<String> switched;
            late SendFate fate;
            late AgentView back;

            setUpAll(() async {
              before = world.list.rowOf(first.chatId)!.agentKind;
              switched = await switchesIn(world, first);
              world.terminals.exit(next);
              back = await backAfter(world, first, next);
              await until(
                () async =>
                    (await world.agents.sendOnce.fateOf(
                      's738-end2-send',
                    )).kind ==
                    SendFateKind.refused,
                what: 'your message refused',
              );
              fate = await world.agents.sendOnce.fateOf('s738-end2-send');
            });

            test(
              'then the chat\'s row is Claude\'s again, its card naming no other agent.',
              () {
                final row = world.list.rowOf(first.chatId)!;
                expect(
                  [before, row.agentKind, row.nextAgent],
                  [AgentKind.codex, AgentKind.claude, null],
                );
              },
            );

            test(
              'then what resumes is Claude, on session "s738-end2", typed none of your message.',
              () {
                expect(
                  [
                    world.runsOf(first.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    containsAllInOrder(['claude', '--resume', 's738-end2']),
                    isEmpty,
                  ],
                );
              },
            );

            test(
              'then your message is back in its box, saying it couldn\'t move to Codex and why.',
              () {
                expect(
                  [fate.kind, fate.reason],
                  [
                    SendFateKind.refused,
                    'this chat couldn\'t move to Codex, as its agent didn\'t start',
                  ],
                );
              },
            );

            test('then the line of the move is taken back.', () async {
              expect(
                [switched, gone, await switchesIn(world, first)],
                [hasLength(1), switched, isEmpty],
              );
            });

            test(
              'then the chat is Claude\'s in the database, which the next start reads.',
              () async {
                final kept = await Chat.db.findById(
                  builder.build(),
                  first.chatId,
                );
                expect(
                  [kept?.agentKind, kept?.sessionId],
                  [AgentKind.claude, 's738-end2'],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-end3", with Grok picked to take it over, your message "Look again." gone, sent as "s738-end3-send", and Grok standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String next;
          late List<String> gone;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.grok,
              session: 's738-end3',
            );
            gone = [];
            final lines = world.agents.linesGone.listen(
              (line) => gone.add(line.id),
            );
            addTearDown(lines.cancel);
            await world.agents.sendToChat(
              first.chatId,
              'Look again.',
              sendId: 's738-end3-send',
            );
            next = await atItsSignIn(world, first);
          });

          group('when Grok\'s process ends there,', () {
            late AgentKind before;
            late List<String> switched;
            late SendFate fate;
            late AgentView back;

            setUpAll(() async {
              before = world.list.rowOf(first.chatId)!.agentKind;
              switched = await switchesIn(world, first);
              world.terminals.exit(next);
              back = await backAfter(world, first, next);
              await until(
                () async =>
                    (await world.agents.sendOnce.fateOf(
                      's738-end3-send',
                    )).kind ==
                    SendFateKind.refused,
                what: 'your message refused',
              );
              fate = await world.agents.sendOnce.fateOf('s738-end3-send');
            });

            test(
              'then the chat\'s row is Claude\'s again, its card naming no other agent.',
              () {
                final row = world.list.rowOf(first.chatId)!;
                expect(
                  [before, row.agentKind, row.nextAgent],
                  [AgentKind.grok, AgentKind.claude, null],
                );
              },
            );

            test(
              'then what resumes is Claude, on session "s738-end3", typed none of your message.',
              () {
                expect(
                  [
                    world.runsOf(first.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    containsAllInOrder(['claude', '--resume', 's738-end3']),
                    isEmpty,
                  ],
                );
              },
            );

            test(
              'then your message is back in its box, saying it couldn\'t move to Grok Build and why.',
              () {
                expect(
                  [fate.kind, fate.reason],
                  [
                    SendFateKind.refused,
                    'this chat couldn\'t move to Grok Build, as its agent didn\'t start',
                  ],
                );
              },
            );

            test('then the line of the move is taken back.', () async {
              expect(
                [switched, gone, await switchesIn(world, first)],
                [hasLength(1), switched, isEmpty],
              );
            });

            test(
              'then the chat is Claude\'s in the database, which the next start reads.',
              () async {
                final kept = await Chat.db.findById(
                  builder.build(),
                  first.chatId,
                );
                expect(
                  [kept?.agentKind, kept?.sessionId],
                  [AgentKind.claude, 's738-end3'],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-end4", with Antigravity picked to take it over, your message "Look again." gone, sent as "s738-end4-send", and Antigravity standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String next;
          late List<String> gone;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.antigravity,
              session: 's738-end4',
            );
            gone = [];
            final lines = world.agents.linesGone.listen(
              (line) => gone.add(line.id),
            );
            addTearDown(lines.cancel);
            await world.agents.sendToChat(
              first.chatId,
              'Look again.',
              sendId: 's738-end4-send',
            );
            next = await atItsSignIn(world, first);
          });

          group('when Antigravity\'s process ends there,', () {
            late AgentKind before;
            late List<String> switched;
            late SendFate fate;
            late AgentView back;

            setUpAll(() async {
              before = world.list.rowOf(first.chatId)!.agentKind;
              switched = await switchesIn(world, first);
              world.terminals.exit(next);
              back = await backAfter(world, first, next);
              await until(
                () async =>
                    (await world.agents.sendOnce.fateOf(
                      's738-end4-send',
                    )).kind ==
                    SendFateKind.refused,
                what: 'your message refused',
              );
              fate = await world.agents.sendOnce.fateOf('s738-end4-send');
            });

            test(
              'then the chat\'s row is Claude\'s again, its card naming no other agent.',
              () {
                final row = world.list.rowOf(first.chatId)!;
                expect(
                  [before, row.agentKind, row.nextAgent],
                  [AgentKind.antigravity, AgentKind.claude, null],
                );
              },
            );

            test(
              'then what resumes is Claude, on session "s738-end4", typed none of your message.',
              () {
                expect(
                  [
                    world.runsOf(first.chatId).last,
                    world.typedInto(back.id),
                  ],
                  [
                    containsAllInOrder(['claude', '--resume', 's738-end4']),
                    isEmpty,
                  ],
                );
              },
            );

            test(
              'then your message is back in its box, saying it couldn\'t move to Antigravity CLI and why.',
              () {
                expect(
                  [fate.kind, fate.reason],
                  [
                    SendFateKind.refused,
                    'this chat couldn\'t move to Antigravity CLI, as its agent didn\'t start',
                  ],
                );
              },
            );

            test('then the line of the move is taken back.', () async {
              expect(
                [switched, gone, await switchesIn(world, first)],
                [hasLength(1), switched, isEmpty],
              );
            });

            test(
              'then the chat is Claude\'s in the database, which the next start reads.',
              () async {
                final kept = await Chat.db.findById(
                  builder.build(),
                  first.chatId,
                );
                expect(
                  [kept?.agentKind, kept?.sessionId],
                  [AgentKind.claude, 's738-end4'],
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-mail", with Codex picked to take it over, another agent\'s mail "The release is cut." gone, and Codex standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView first;
          late AgentView other;
          late String next;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-mail',
            );
            other = await world.launch();
            await world.agents.sendToChat(
              first.chatId,
              'The release is cut.',
              caller: other.id,
            );
            next = await atItsSignIn(world, first);
          });

          group(
            'when Codex\'s process ends there, and Claude is back idle,',
            () {
              late AgentView back;

              setUpAll(() async {
                world.terminals.exit(next);
                back = await backAfter(world, first, next);
                await world.status(back.id, 'idle');
                await until(
                  () => world.typedInto(back.id).isNotEmpty,
                  what: 'Claude\'s first message',
                );
              });

              test('then Claude is typed that mail alone, once.', () {
                expect(world.typedInto(back.id), [
                  '<hc from="${other.id}">The release is cut.</hc>',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given Codex idle after a turn on session "s738-left", `sleep 300` left running, with Claude picked to take it over, your message "Look again." gone, and Claude standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView first;
          late String next;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
            );
            first = await codexIn(world, session: 's738-left', state: 'idle');
            final at = DateTime.now().toUtc();
            await appendLines(transcriptOf(world, first), [
              ...codexLeftRunning(7381, 'sleep 300', at),
              codexTurnEnd(at),
            ]);
            await world.agents.until(
              first.chatId,
              (record) => record.liveTerminal?.tasks.length == 1,
              timeout: hangAfter,
            );
            await world.agents.pickAgent(
              first.chatId,
              NextAgent(agentKind: AgentKind.claude),
            );
            await world.agents.sendToChat(
              first.chatId,
              'Look again.',
              sendId: 's738-left-send',
            );
            next = await atItsSignIn(world, first);
          });

          group('when Claude\'s process ends there, and Codex is back idle,', () {
            late AgentView back;

            setUpAll(() async {
              world.terminals.exit(next);
              back = await backAfter(world, first, next);
              await world.status(back.id, 'idle');
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'Codex\'s line',
              );
            });

            test(
              'then Codex is told, once, that its terminal\'s end took `sleep 300`.',
              () {
                expect(world.typedInto(back.id), [
                  contains(
                    ', and with it the command you had running, `sleep 300`:',
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-slow", with Codex picked to take it over, your message "Look again." gone, and Codex standing at its sign-in,',
        () {
          late HeldSessions sessions;
          late PauseWorld world;
          late AgentView first;
          late String next;

          setUpAll(() async {
            sessions = HeldSessions(builder);
            addTearDown(sessions.release);
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              agentSessions: sessions.call,
            );
            first = await idleIn(
              world,
              AgentKind.claude,
              session: 's738-slow',
            );
            await world.agents.pickAgent(
              first.chatId,
              NextAgent(agentKind: AgentKind.codex),
            );
            await world.agents.sendToChat(
              first.chatId,
              'Look again.',
              sendId: 's738-slow-send',
            );
            next = await atItsSignIn(world, first);
          });

          group(
            'when Codex\'s process ends there, and the chat\'s row is written back only once Claude\'s resume is asked,',
            () {
              late AgentKind rowMeanwhile;
              late List<List<String>> runs;

              setUpAll(() async {
                // The pause at Codex's end is written first, then the row.
                var asked = 0;
                sessions.hold(
                  picks: () =>
                      world.agents.recordOf(first.chatId)?.kind ==
                          AgentKind.claude &&
                      ++asked == 2,
                );
                world.terminals.exit(next);
                await sessions.held.timeout(hangAfter);
                await world.agents.until(
                  first.chatId,
                  (record) => record.openMove != null,
                  timeout: hangAfter,
                );
                await pumpEventQueue();
                rowMeanwhile = world.chatOf(first.chatId).agentKind;
                sessions.release();
                await until(
                  () => world.runsOf(first.chatId).length == 3,
                  what: 'the resume\'s run',
                );
                runs = world.runsOf(first.chatId);
              });

              test('then the resume waits for the row, and runs Claude.', () {
                expect(
                  [rowMeanwhile, runs.last],
                  [
                    AgentKind.codex,
                    containsAllInOrder(['claude', '--resume', 's738-slow']),
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given Claude\'s process ended after a turn on session "s738-over", with Codex picked to take the chat over, your message "Look again." gone, sent as "s738-over-send", and Codex standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String next;

          setUpAll(() async {
            (world, claude) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-over',
            );
            world.terminals.exit(claude.id);
            await world.agents.until(
              claude.chatId,
              (record) => record.stand is Ended,
              timeout: hangAfter,
            );
            await world.agents.sendToChat(
              claude.chatId,
              'Look again.',
              sendId: 's738-over-send',
            );
            next = await atItsSignIn(world, claude);
          });

          group('when Codex\'s process ends there,', () {
            late SendFate fate;

            setUpAll(() async {
              world.terminals.exit(next);
              await until(
                () async =>
                    (await world.agents.sendOnce.fateOf(
                      's738-over-send',
                    )).kind ==
                    SendFateKind.refused,
                what: 'your message refused',
              );
              fate = await world.agents.sendOnce.fateOf('s738-over-send');
            });

            test(
              'then your message is back in its box, saying it couldn\'t move to Codex and why.',
              () {
                expect(
                  [fate.kind, fate.reason],
                  [
                    SendFateKind.refused,
                    'this chat couldn\'t move to Codex, as its agent didn\'t start',
                  ],
                );
              },
            );

            test('then the chat is Claude\'s, ended as it was.', () {
              expect(
                [
                  world.list.rowOf(claude.chatId)?.agentKind,
                  world.agents.recordOf(claude.chatId)?.stand,
                ],
                [AgentKind.claude, isA<Ended>()],
              );
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-all", with Codex picked to take it over, your message "Look again." gone, and Codex standing at its sign-in,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late String next;

          setUpAll(() async {
            (world, claude) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-all',
            );
            await world.agents.sendToChat(
              claude.chatId,
              'Look again.',
              sendId: 's738-all-send',
            );
            next = await atItsSignIn(world, claude);
          });

          group('when Pause all stops it there, and Resume all goes,', () {
            late AgentRecord held;
            late AgentView back;

            setUpAll(() async {
              await world.pauses.pauseAll();
              held = (await world.agents.until(
                claude.chatId,
                (record) => record.stand is Paused,
                timeout: hangAfter,
              ))!;
              await world.pauses.resumeAll();
              back = await backAfter(world, claude, next);
            });

            test(
              'then Pause all held the chat as Claude\'s until then.',
              () {
                expect(
                  [held.kind, held.heldByAll],
                  [AgentKind.claude, true],
                );
              },
            );

            test('then Claude is back, on session "s738-all".', () {
              expect(
                [
                  world.list.rowOf(claude.chatId)?.agentKind,
                  back.live,
                  world.runsOf(claude.chatId).last,
                ],
                [
                  AgentKind.claude,
                  true,
                  containsAllInOrder(['claude', '--resume', 's738-all']),
                ],
              );
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-check", with Antigravity picked to take it over, your message gone, and Antigravity stopped at its sign-in, its check "Log Antigravity in" open,',
        () {
          late ResumeWorld world;
          late int chatId;
          late int projectId;
          late String next;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(DateTime.now().toUtc()),
              checks: true,
            );
            final claude = await world.idleAgent('s738-check');
            chatId = claude.chatId;
            projectId = world.chats.agents.chat(chatId)!.projectId!;
            await world.chats.agents.pickAgent(
              chatId,
              NextAgent(agentKind: AgentKind.antigravity),
            );
            await world.chats.agents.sendToChat(chatId, 'Look again.');
            await until(
              () => world.runsFor(chatId).last.contains('agy'),
              what: 'Antigravity\'s run',
            );
            next = world.latestTerminalOf(chatId);
            world.chats.terminals.status(
              next,
              'blocked',
              kind: 'auth',
              msg: 'Sign in required',
            );
            await until(
              () => world.interruptionOf(chatId)?.checkId != null,
              what: 'its login\'s check',
            );
          });

          group('when Antigravity\'s process ends there,', () {
            late DecisionState before;

            setUpAll(() async {
              before = world.decisions!
                  .decisionIn(projectId, 'login/c1')!
                  .state;
              world.chats.terminals.exit(next);
              await until(
                () =>
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state ==
                    DecisionState.settled,
                what: 'the check settled',
              );
            });

            test('then the check settles, as no chat waits on that login.', () {
              expect(
                [before, world.interruptionOf(chatId)],
                [DecisionState.waiting, null],
              );
            });
          });
        },
      );
    },
  );
}
