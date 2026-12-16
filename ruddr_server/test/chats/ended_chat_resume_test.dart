import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/pause_chats.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A message of yours to an ended chat resumes it as one to a paused chat
/// does (S111; the owner, 2026-11-15: "If we load its jsonl, we can know
/// its session, right?"): paused at its end, on the session it ran last,
/// its newest transcript's whose file is there, else its row's, on the
/// model and effort its row keeps, then resumed, the message going in once
/// it's ready. So does your @ naming an ended member. One with no such
/// session is refused, saying why; an archived chat, and another agent's
/// message, keep what they did.
void main() {
  withServerpod('A message to an ended chat', (builder, _) {
    /// Stops [agent] in [world] and waits for its chat to end, its
    /// transcripts' rows written.
    Future<void> stopped(PauseWorld world, AgentView agent) async {
      await world.transcripts.transcriptsOf(agent.chatId);
      await world.agents.stop(agent.id);
      await until(() => world.stateOf(agent.chatId).endedAt != null);
    }

    /// Ends [agent] in [world] as its program's exit does, hc keeping its
    /// finished terminal, and waits for its chat to end, its transcripts'
    /// rows written.
    Future<void> exited(PauseWorld world, AgentView agent) async {
      await world.transcripts.transcriptsOf(agent.chatId);
      world.terminals.exit(agent.id);
      await until(() => world.stateOf(agent.chatId).endedAt != null);
    }

    /// Holds hc's answer to [method], on [terminal] when given, until the
    /// second completer completes, the first completing once hc is asked.
    /// Each completes by the test's end.
    (Completer<void>, Completer<void>) holdAnswers(
      PauseWorld world,
      String method, {
      String? terminal,
    }) {
      final (asked, let) = (Completer<void>(), Completer<void>());
      addTearDown(() {
        if (!let.isCompleted) let.complete();
      });
      final answer = world.core.onCall;
      world.core.onCall = (called, params) {
        if (called != method ||
            (terminal != null && params['terminal'] != terminal)) {
          return answer(called, params);
        }
        if (!asked.isCompleted) asked.complete();
        return let.future.then((_) => answer(called, params));
      };
      return (asked, let);
    }

    /// How [row] reads: paused, resuming, live or ended.
    String stateOf(ChatListRow row) => row.resuming ?? false
        ? 'resuming'
        : row.pausedAt != null
        ? 'paused'
        : row.agentId != null
        ? 'live'
        : 'ended';

    group(
      'Given Claude launched on claude-opus-5-5 at high, that ran session "s111-ran", its reply by claude-haiku-5-5, and was stopped, so it ended with that session in its transcripts alone, none on its row, as a server from before S218 left it, '
      'and the server started again since,',
      () {
        late PauseWorld world;
        late AgentView old;
        late DateTime endedAt;

        setUpAll(() async {
          final before = await PauseWorld.start(builder);
          old = await claudeIn(
            before,
            session: 's111-ran',
            model: 'claude-opus-5-5',
            effort: 'high',
            replyModel: 'claude-haiku-5-5',
            state: 'idle',
          );
          await stopped(before, old);
          await before.close();
          final chat = (await Chat.db.findById(builder.build(), old.chatId))!;
          await Chat.db.updateRow(
            builder.build(),
            chat.copyWith(sessionId: null),
            columns: (t) => [t.sessionId],
          );
          // As its row keeps it, to the millisecond.
          endedAt = chat.agentState.endedAt!;
          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
          );
          await until(() => world.list.rowOf(old.chatId) != null);
        });

        group('when you send it "Go on",', () {
          late List<String> run;
          late List<String> typedBeforeReady;
          late List<String> typed;
          late List<String> states;
          late List<ChatItem> lines;

          setUpAll(() async {
            // From how it reads as you send it, as the server's start may
            // tell its row again meanwhile.
            final rows = [stateOf(world.list.rowOf(old.chatId)!)];
            final listening = world.list.changes.listen((event) {
              if (event.row case final row? when row.chatId == old.chatId) {
                final state = stateOf(row);
                if (rows.lastOrNull != state) rows.add(state);
              }
            });
            await world.agents.sendToChat(old.chatId, 'Go on');
            await until(() => world.resumedAgentOf(old) != null);
            final resumed = world.resumedAgentOf(old)!;
            run = world.runsOf(old.chatId).last;
            typedBeforeReady = world.typedInto(resumed.id);
            await world.status(resumed.id, 'idle');
            await until(() => world.typedInto(resumed.id).isNotEmpty);
            await until(() => rows.lastOrNull == 'live');
            await listening.cancel();
            // Its resume's line comes once its record is written.
            await until(
              () => world.agents
                  .pauseLinesOf(old.chatId)
                  .any((line) => line.kind == ChatItemKind.resumed),
            );
            typed = world.typedInto(resumed.id);
            states = rows;
            lines = world.agents.pauseLinesOf(old.chatId);
          });

          test(
            'then its agent resumes session s111-ran, on the claude-opus-5-5 at high its row keeps.',
            () {
              expect(
                run,
                containsAllInOrder([
                  '--model',
                  'claude-opus-5-5',
                  '--effort',
                  'high',
                  '--resume',
                  's111-ran',
                ]),
              );
            },
          );

          test(
            'then the message goes in once its resumed agent is ready, not before.',
            () {
              expect(
                [typedBeforeReady, typed],
                [
                  <String>[],
                  ['Go on'],
                ],
              );
            },
          );

          test(
            'then its row reads ended, then paused, resuming and live, in that order.',
            () {
              expect(states, ['ended', 'paused', 'resuming', 'live']);
            },
          );

          test(
            'then its chat shows it paused at its end and resumed after.',
            () {
              expect(
                [
                  [for (final line in lines) line.kind],
                  lines.first.at,
                ],
                [
                  [ChatItemKind.paused, ChatItemKind.resumed],
                  endedAt.toUtc(),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat that ended with session "s111-row" on its row and no transcript, as the server stopped,',
      () {
        late PauseWorld before;
        late AgentView old;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          old = await before.launch();
          await stopped(before, old);
          await before.close();
          final chat = (await Chat.db.findById(builder.build(), old.chatId))!;
          await Chat.db.updateRow(
            builder.build(),
            chat.copyWith(sessionId: 's111-row'),
            columns: (t) => [t.sessionId],
          );
        });

        group('when the server starts again and you send it "Go on",', () {
          late List<String> run;

          setUpAll(() async {
            final after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await after.agents.sendToChat(old.chatId, 'Go on');
            await until(() => after.runsOf(old.chatId).length == 2);
            run = after.runsOf(old.chatId).last;
          });

          test('then its agent resumes session s111-row.', () {
            expect(run, containsAllInOrder(['--resume', 's111-row']));
          });
        });
      },
    );

    group(
      'Given a Claude chat whose row has session "s170-before" and no record, as a backup restored from before its record has it (S167), its state columns gone (S170),',
      () {
        late PauseWorld before;
        late AgentView old;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          old = await before.launch();
          await stopped(before, old);
          await before.close();
          final chat = (await Chat.db.findById(builder.build(), old.chatId))!;
          await Chat.db.updateRow(
            builder.build(),
            chat.copyWith(sessionId: 's170-before', agentRecord: null),
            columns: (t) => [t.sessionId, t.agentRecord],
          );
        });

        group('when the server starts again and you send it "Go on",', () {
          late List<String> run;

          setUpAll(() async {
            final after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await after.agents.sendToChat(old.chatId, 'Go on');
            await until(() => after.runsOf(old.chatId).length == 2);
            run = after.runsOf(old.chatId).last;
          });

          test('then its agent resumes session s170-before.', () {
            expect(run, containsAllInOrder(['--resume', 's170-before']));
          });
        });
      },
    );

    group(
      'Given Claude that ran session "s111-gone" and was stopped, so it ended, its transcript\'s file gone since,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(world, session: 's111-gone', state: 'idle');
          final path = transcriptOf(world, old);
          await stopped(world, old);
          await File(path).delete();
        });

        group('when you send it "Go on",', () {
          late Object? failure;
          late AgentColumns row;
          late int runs;

          setUpAll(() async {
            failure = await failureOf(
              () => world.agents.sendToChat(old.chatId, 'Go on'),
            );
            row = world.stateOf(old.chatId);
            runs = world.runsOf(old.chatId).length;
          });

          test(
            'then it is refused: it has no session to resume, and Start fresh starts a new one.',
            () {
              expect(
                failure,
                agentError(
                  AgentErrorKind.stopped,
                  'chat ${old.chatId} has no session to resume: Start fresh '
                  'starts a new one',
                ),
              );
            },
          );

          test('then it stays ended, nothing run for it again.', () {
            expect((row.endedAt != null, row.pausedAt, runs), (true, null, 1));
          });
        });
      },
    );

    group(
      'Given a live Claude chat reporting session "s111-wsl", as the server stopped, hc keeping its terminal finished for the reason stopped_by_restart and its row ended since, as the WSL restart of 2026-11-13 left them,',
      () {
        late PauseWorld before;
        late AgentView old;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          old = await claudeIn(before, session: 's111-wsl', state: 'idle');
          await before.transcripts.transcriptsOf(old.chatId);
          await before.close();
          before.terminals.finishedAway(old.id, reason: 'stopped_by_restart');
          final chat = (await Chat.db.findById(builder.build(), old.chatId))!;
          // Its record written by hand, as its columns were (S170).
          await Chat.db.updateRow(
            builder.build(),
            withState(
              chat,
              chat.agentState.copyWith(endedAt: DateTime.now().toUtc()),
            ),
            columns: (t) => [t.agentRecord],
          );
        });

        group('when the server starts again and you send it "Go on",', () {
          late PauseWorld after;
          late List<String> run;

          setUpAll(() async {
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
            );
            await after.agents.sendToChat(old.chatId, 'Go on');
            await until(() => after.runsOf(old.chatId).length == 2);
            run = after.runsOf(old.chatId).last;
          });

          test('then its agent resumes session s111-wsl.', () {
            expect(run, containsAllInOrder(['--resume', 's111-wsl']));
          });

          test(
            'then hc\'s finished terminal of it is removed, as a pause\'s own end removes one.',
            () {
              expect(after.callsTo(old.id), contains('terminal.rm'));
            },
          );
        });
      },
    );

    group(
      'Given Claude that ran session "s111-left", started fresh on session "s111-fresh" and stopped since, so it ended,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          old = await claudeIn(world, session: 's111-left', state: 'idle');
          final fresh = await world.agents.startFresh(old.chatId);
          final path = '${(await scratchFolder()).path}/s111-fresh.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            fresh.id,
            sessionId: 's111-fresh',
            path: path,
          );
          await world.status(fresh.id, 'idle');
          await stopped(world, fresh);
        });

        group('when you send it "Go on",', () {
          late List<String> run;

          setUpAll(() async {
            final runs = world.runsOf(old.chatId).length;
            await world.agents.sendToChat(old.chatId, 'Go on');
            await until(() => world.runsOf(old.chatId).length == runs + 1);
            run = world.runsOf(old.chatId).last;
          });

          test(
            'then its agent resumes s111-fresh, the session it ran last, not the one it left.',
            () {
              expect(run, containsAllInOrder(['--resume', 's111-fresh']));
            },
          );
        });
      },
    );

    group(
      'Given a coordinator, idle, and its member "reviewer" that ran session "s111-member" and was stopped, so it ended,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          reviewer = await idleMember(
            world,
            coordinator,
            'reviewer',
            's111-member',
          );
          await stopped(world, world.agentOf(reviewer.id!)!);
        });

        group(
          'when you send "Ask @reviewer for a second pass" to the coordinator,',
          () {
            late List<List<String>> reviewerRuns;
            late List<ChatItem> waiting;

            setUpAll(() async {
              await world.agents.sendToChat(
                coordinator.chatId,
                'Ask @reviewer for a second pass',
              );
              await until(() => world.runsOf(reviewer.id!).length == 2);
              reviewerRuns = world.runsOf(reviewer.id!);
              waiting = world.agents.heldOf(coordinator.chatId);
            });

            test('then the reviewer resumes session s111-member.', () {
              expect(
                reviewerRuns.last,
                containsAllInOrder(['--resume', 's111-member']),
              );
            });

            test('then the message waits for the reviewer.', () {
              expect(
                [for (final item in waiting) (item.text, item.toName)],
                [('Ask @reviewer for a second pass', 'reviewer')],
              );
            });
          },
        );
      },
    );

    group(
      'Given a coordinator, idle, and its member "reviewer" that ran session "s111-member-gone" and was stopped, so it ended, its transcript\'s file gone since,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          reviewer = await idleMember(
            world,
            coordinator,
            'reviewer',
            's111-member-gone',
          );
          final agent = world.agentOf(reviewer.id!)!;
          final path = transcriptOf(world, agent);
          await stopped(world, agent);
          await File(path).delete();
        });

        group(
          'when you send "Ask @reviewer for a second pass" to the coordinator,',
          () {
            late List<String> typed;
            late AgentColumns row;
            late int reviewerRuns;

            setUpAll(() async {
              await world.agents.sendToChat(
                coordinator.chatId,
                'Ask @reviewer for a second pass',
              );
              await until(() => world.typedInto(coordinator.id).isNotEmpty);
              typed = world.typedInto(coordinator.id);
              row = world.stateOf(reviewer.id!);
              reviewerRuns = world.runsOf(reviewer.id!).length;
            });

            test(
              'then the message goes into the coordinator, waiting for no one.',
              () {
                expect(typed, ['Ask @reviewer for a second pass']);
              },
            );

            test(
              'then the reviewer stays ended, nothing run for it again.',
              () {
                expect(
                  (row.endedAt != null, row.pausedAt, reviewerRuns),
                  (true, null, 1),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator, idle, and its member "reviewer" that ran session "s111-order" and exited, so it ended, hc keeping its finished terminal, whose removal hc answers only once let,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;
        late AgentView member;
        late Completer<void> removing;
        late Completer<void> let;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          reviewer = await idleMember(
            world,
            coordinator,
            'reviewer',
            's111-order',
          );
          member = world.agentOf(reviewer.id!)!;
          await exited(world, member);
          (removing, let) = holdAnswers(
            world,
            'terminal.rm',
            terminal: member.id,
          );
        });

        group(
          'when you send "First: ask @reviewer" to the coordinator, and "Second: follow up" after it while hc removes the reviewer\'s finished terminal,',
          () {
            late List<String> typed;
            late List<String> logged;

            setUpAll(() async {
              final first = world.agents.sendToChat(
                coordinator.chatId,
                'First: ask @reviewer',
              );
              await removing.future.timeout(hangAfter);
              final second = world.agents.sendToChat(
                coordinator.chatId,
                'Second: follow up',
              );
              // The server holds "Second" behind "First" for the reviewer.
              await until(
                () => world.agents
                    .heldOf(coordinator.chatId)
                    .any((item) => item.text == 'Second: follow up'),
              );
              let.complete();
              await (first, second).wait.timeout(hangAfter);
              await world.readyResumed(member);
              await until(() => world.typedInto(coordinator.id).length == 2);
              typed = world.typedInto(coordinator.id);
              logged = List.of(world.logLines);
            });

            test(
              'then the coordinator is typed both, in the order you sent them.',
              () {
                expect(typed, ['First: ask @reviewer', 'Second: follow up']);
              },
            );

            test(
              'then the server logs no removal of the reviewer\'s finished terminal that failed.',
              () {
                expect(
                  logged.where((line) => line.contains('could not remove')),
                  isEmpty,
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude that ran session "s111-rm-order" and exited, so it ended, hc keeping its finished terminal, whose removal hc answers only once let,',
      () {
        late PauseWorld world;
        late AgentView old;
        late Completer<void> removing;
        late Completer<void> let;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(world, session: 's111-rm-order', state: 'idle');
          await exited(world, old);
          (removing, let) = holdAnswers(
            world,
            'terminal.rm',
            terminal: old.id,
          );
        });

        group(
          'when you send it "First", and "Second" after it while hc removes its finished terminal,',
          () {
            late List<String> typed;
            late List<String> logged;

            setUpAll(() async {
              final first = world.agents.sendToChat(old.chatId, 'First');
              await removing.future.timeout(hangAfter);
              final second = world.agents.sendToChat(old.chatId, 'Second');
              // "Second" waits on the same removal: hc is asked it again.
              await until(
                () =>
                    world
                        .callsTo(old.id)
                        .where((method) => method == 'terminal.rm')
                        .length ==
                    2,
              );
              let.complete();
              await (first, second).wait.timeout(hangAfter);
              final resumed = await world.readyResumed(old);
              await until(() => world.typedInto(resumed.id).length == 2);
              typed = world.typedInto(resumed.id);
              logged = List.of(world.logLines);
            });

            test(
              'then its resumed agent is typed both, in the order you sent them.',
              () {
                expect(typed, ['First', 'Second']);
              },
            );

            test(
              'then the server logs no removal of its finished terminal that failed.',
              () {
                expect(
                  logged.where((line) => line.contains('could not remove')),
                  isEmpty,
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Claude that ran session "s111-kept" and was stopped, so it ended, whose run hc answers only once let,',
      () {
        late PauseWorld world;
        late AgentView old;
        late Completer<void> running;
        late Completer<void> let;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(world, session: 's111-kept', state: 'idle');
          await stopped(world, old);
          (running, let) = holdAnswers(world, 'terminal.run');
        });

        group('when you send it "Go on", and its resume asks hc to run it,', () {
          late Chat stored;

          setUpAll(() async {
            await world.agents.sendToChat(old.chatId, 'Go on');
            await running.future.timeout(hangAfter);
            stored = (await Chat.db.findById(builder.build(), old.chatId))!;
            let.complete();
          });

          test(
            'then its row on disk reads paused on s111-kept, ended no more, as a restart would resume it.',
            () {
              expect(
                (
                  stored.agentState.pausedAt != null,
                  stored.agentState.endedAt,
                  stored.sessionId,
                ),
                (true, null, 's111-kept'),
              );
            },
          );
        });
      },
    );

    group(
      'Given Claude that ran session "s111-gone-twice" and was stopped, so it ended, its transcript\'s file gone since,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(
            world,
            session: 's111-gone-twice',
            state: 'idle',
          );
          final path = transcriptOf(world, old);
          await stopped(world, old);
          await File(path).delete();
        });

        test(
          'when you send it "First" and "Second" at once, '
          'then both are refused: it has no session to resume.',
          () async {
            final failures = await Future.wait([
              failureOf(() => world.agents.sendToChat(old.chatId, 'First')),
              failureOf(() => world.agents.sendToChat(old.chatId, 'Second')),
            ]);

            final refused = agentError(
              AgentErrorKind.stopped,
              'chat ${old.chatId} has no session to resume: Start fresh '
              'starts a new one',
            );
            expect(failures, [refused, refused]);
          },
        );
      },
    );

    group(
      'Given Claude that ran session "s111-archived" and was stopped, so it ended, and archived since,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(world, session: 's111-archived', state: 'idle');
          await stopped(world, old);
          await world.pauses.archive(old.chatId);
        });

        test(
          'when you send it "Go on", '
          'then it is refused as before: it has no agent running.',
          () async {
            final failure = await failureOf(
              () => world.agents.sendToChat(old.chatId, 'Go on'),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.stopped,
                'chat ${old.chatId} has no agent running',
              ),
            );
          },
        );
      },
    );

    group(
      'Given Claude that ran session "s111-agent" and was stopped, so it ended, and another agent, live,',
      () {
        late PauseWorld world;
        late AgentView old;
        late AgentView other;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(world, session: 's111-agent', state: 'idle');
          await stopped(world, old);
          other = await world.launch();
        });

        test(
          'when the other agent sends it "Go on", '
          'then it is refused as before: it has no agent running.',
          () async {
            final failure = await failureOf(
              () => world.agents.sendToChat(
                old.chatId,
                'Go on',
                caller: other.id,
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.stopped,
                'chat ${old.chatId} has no agent running',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
