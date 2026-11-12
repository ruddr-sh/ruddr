import 'dart:convert';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart'
    show claudeBashCall, claudeCallResult;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/state_world.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeCompaction, claudePrompt, claudeReply, claudeTurnEnd;

/// A chat's row says when it last had something for you (S89; the owner,
/// 2026-11-12: "Chats should only reorder when they have an update for
/// me"): as it's made, then as its agent answers you, an Allow? or a stop
/// of its agent comes, never going back. A working agent's lines, its
/// calls and its statuses, a turn you didn't start, your own message, a
/// compaction, its headline and its state's blocks, a pause and a resume
/// leave it. Kept across restarts; a chat from before it reads when its
/// agent last answered you, else when it was made.
void main() {
  withServerpod(
    'When a chat last had something for you',
    (sessionBuilder, _) {
      /// A live Claude chat in [world], whose transcript, a scratch file of
      /// [lines], the rail follows, its row read up to the turn end at
      /// [readTo]. Returns the agent and the transcript.
      Future<(AgentView, String)> chatIn(
        ChatWorld world,
        List<String> lines, {
        required DateTime readTo,
      }) async {
        final agent = await world.launch();
        final path = '${(await scratchFolder()).path}/transcript.jsonl';
        await writeLines(path, lines);
        await world.labelSession(
          agent.id,
          sessionId: 'session-${agent.chatId}',
          path: path,
        );
        await until(
          () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == readTo,
        );
        return (agent, path);
      }

      /// Puts an Allow? for Bash's [what] on [agent], asked at [at], as its
      /// PermissionRequest hook does, its agent blocked on it, and waits for
      /// its row to show it.
      Future<void> askAllow(
        ChatWorld world,
        AgentView agent,
        String what, {
        required DateTime at,
      }) async {
        final id = 'a${at.microsecondsSinceEpoch * 1000}';
        world.terminals.status(agent.id, 'blocked', kind: 'permission');
        world.terminals.label(agent.id, {
          'ruddr.ask.$id': jsonEncode({'tool': 'Bash', 'what': what}),
        });
        await until(
          () =>
              world.list
                  .rowOf(agent.chatId)
                  ?.pendingApprovals
                  .any((approval) => approval.id == id) ??
              false,
        );
      }

      /// Chat [chatId]'s row in [world] now.
      ChatListRow rowOf(ChatWorld world, int chatId) =>
          world.list.rowOf(chatId)!;

      group(
        'Given a live Claude chat made at 09:00, '
        'whose only turn, ended at 09:00:06, was another agent\'s mail\'s, with its reply,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await ChatWorld.start(sessionBuilder, now: () => clock);
            (agent, path) = await chatIn(world, [
              claudePrompt(
                'mail-1',
                '<hc from="t7 review">Tests pass on main.</hc>',
                DateTime.utc(2026, 11, 12, 9, 0, 1),
              ),
              claudeReply(
                'r1',
                'Good, merging.',
                DateTime.utc(2026, 11, 12, 9, 0, 5),
                tokens: 40000,
              ),
              claudeTurnEnd('e1', DateTime.utc(2026, 11, 12, 9, 0, 6)),
            ], readTo: DateTime.utc(2026, 11, 12, 9, 0, 6));
          });

          test(
            'when its row is read, '
            'then it last had something for you at 09:00.',
            () {
              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9),
              );
            },
          );

          test(
            'when your message comes at 09:05, the agent replies, and its turn ends at 09:05:06, '
            'then its row says it last had something for you at 09:05:06.',
            () async {
              await appendLines(path, [
                claudePrompt(
                  'p1',
                  'Is the parser done?',
                  DateTime.utc(2026, 11, 12, 9, 5),
                ),
                claudeReply(
                  'r2',
                  'Yes, merged.',
                  DateTime.utc(2026, 11, 12, 9, 5, 5),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 9, 5, 6)),
              ]);
              await until(
                () =>
                    rowOf(world, agent.chatId).lastTurnEndedAt ==
                    DateTime.utc(2026, 11, 12, 9, 5, 6),
              );

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5, 6),
              );
            },
          );

          test(
            'when your message comes at 09:05, and its agent works on it until 09:05:30, '
            'its status working, calling Bash, reading its result and writing its words, '
            'then its row still says it last had something for you at 09:00.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5, 30);
              world.terminals.status(agent.id, 'working');
              await appendLines(path, [
                claudePrompt(
                  'p1',
                  'Run the parser tests.',
                  DateTime.utc(2026, 11, 12, 9, 5),
                ),
                claudeBashCall(
                  'c1',
                  'toolu_1',
                  'dart test',
                  DateTime.utc(2026, 11, 12, 9, 5, 10),
                ),
                claudeCallResult(
                  'c2',
                  'toolu_1',
                  DateTime.utc(2026, 11, 12, 9, 5, 20),
                ),
                claudeReply(
                  'r2',
                  'They pass; reading the lexer next.',
                  DateTime.utc(2026, 11, 12, 9, 5, 30),
                  tokens: 41000,
                ),
              ]);
              await until(
                () =>
                    rowOf(world, agent.chatId).latestMessageAt ==
                    DateTime.utc(2026, 11, 12, 9, 5, 30),
              );

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9),
              );
            },
          );

          test(
            'when its transcript records a compaction at 09:05, '
            'then its row still says it last had something for you at 09:00.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await appendLines(path, [
                claudeCompaction(
                  'k1',
                  DateTime.utc(2026, 11, 12, 9, 5),
                  trigger: 'manual',
                  before: 40000,
                  after: 12000,
                ),
              ]);
              await until(
                () => rowOf(world, agent.chatId).contextTokens == 12000,
              );

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9),
              );
            },
          );

          test(
            'when an Allow? for Bash "git push" is asked at 09:05, '
            'then its row says it last had something for you at 09:05.',
            () async {
              await askAllow(
                world,
                agent,
                'git push',
                at: DateTime.utc(2026, 11, 12, 9, 5),
              );

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );

          test(
            'when its program exits on its own with code 1 at 09:05, '
            'then its row says it last had something for you at 09:05.',
            () async {
              final finished = DateTime.utc(
                2026,
                11,
                12,
                9,
                5,
              ).millisecondsSinceEpoch;
              world.terminals.records[agent.id]!
                ..['state'] = 'finished'
                ..['reason'] = 'exited'
                ..['exit_code'] = 1
                ..['finished_ms'] = finished;
              world.terminals.push(agent.id, 'finished', {
                'exit_code': 1,
                'finished_ms': finished,
                'reason': 'exited',
                'signal': null,
              });
              await until(() => rowOf(world, agent.chatId).stopped != null);

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );

          test(
            'when hc kills its program at 09:05, '
            'then its row still says it last had something for you at 09:00.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await world.agents.gateway.kill(agent.id);
              await until(() => rowOf(world, agent.chatId).stopped != null);

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9),
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat made at 09:00, whose agent answered you at 09:10,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ChatWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 12, 9),
            );
            (agent, _) = await chatIn(world, [
              claudePrompt(
                'p1',
                'Is the parser done?',
                DateTime.utc(2026, 11, 12, 9, 9),
              ),
              claudeReply(
                'r1',
                'Yes, merged.',
                DateTime.utc(2026, 11, 12, 9, 9, 30),
                tokens: 40000,
              ),
              claudeTurnEnd('e1', DateTime.utc(2026, 11, 12, 9, 10)),
            ], readTo: DateTime.utc(2026, 11, 12, 9, 10));
          });

          test(
            'when an Allow? for Bash "git push" asked at 09:05 comes, '
            'then its row still says it last had something for you at 09:10.',
            () async {
              await askAllow(
                world,
                agent,
                'git push',
                at: DateTime.utc(2026, 11, 12, 9, 5),
              );

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9, 10),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s chat made at 09:00, its row on the rail,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late StateWorld world;
          late int chatId;
          late String token;
          late ChatList rail;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await StateWorld.start(
              sessionBuilder,
              clock: clock,
              chatsNow: () => clock,
            );
            final coordinator = await world.coordinatorOf('app');
            (chatId, token) = (coordinator.chatId, coordinator.token);
            rail = world.rail();
            await until(() => rail.rowOf(chatId) != null);
          });

          test(
            'when its agent sets its headline "Landing round 2" and its block s24 "S24 · Pause one agent" at 09:05, '
            'then its row still says it last had something for you at 09:00.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              world.clock = clock;
              await world.state.set(token, 'now', markdown: 'Landing round 2');
              await world.state.set(
                token,
                's24',
                title: 'S24 · Pause one agent',
                markdown: 'Through the gate, in review',
              );
              await until(
                () => rail.rowOf(chatId)?.headline == 'Landing round 2',
              );

              expect(rail.rowOf(chatId)!.newsAt, DateTime.utc(2026, 11, 12, 9));
            },
          );
        },
      );

      group('Given a launch whose answer and terminal never come,', () {
        late ChatWorld world;

        setUp(() async {
          world = await ChatWorld.start(
            sessionBuilder,
            runTimeout: const Duration(milliseconds: 200),
            attentionAfter: const Duration(seconds: 1),
          );
          final answer = world.core.onCall;
          world.core.onCall = (method, params) => method == 'terminal.run'
              ? FakeHcCore.noReply
              : answer(method, params);
        });

        test(
          'when both waits run out, its chat ending with no status, '
          'then its row says it last had something for you as its chat ended.',
          () async {
            final known = world.agents.chats.keys.toSet();
            try {
              await world.launch();
            } on AgentException {
              // hc may run it still: its row stays.
            }
            final chatId = world.agents.chats.keys.firstWhere(
              (chatId) => !known.contains(chatId),
            );
            await until(() => rowOf(world, chatId).stopped != null);

            expect(
              rowOf(world, chatId).newsAt,
              world.agents.chat(chatId)!.endedAt!.toUtc(),
            );
          },
        );
      });

      group('Given a live Claude chat made at 09:00, its agent idle,', () {
        var clock = DateTime.utc(2026, 11, 12, 9);
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          clock = DateTime.utc(2026, 11, 12, 9);
          world = await ChatWorld.start(sessionBuilder, now: () => clock);
          agent = await world.launch();
          world.terminals.status(agent.id, 'idle');
          await until(
            () =>
                world.agents.agents[agent.id]?.status?.state == AgentState.idle,
          );
        });

        test(
          'when it pauses at 09:05, and you resume it at 09:10, '
          'then its row still says it last had something for you at 09:00.',
          () async {
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            await world.pause(agent.chatId, session: 'paused-session');
            await until(() => rowOf(world, agent.chatId).pausedAt != null);
            clock = DateTime.utc(2026, 11, 12, 9, 10);
            await world.agents.resume(agent.chatId);
            final back = await world.readyBack(agent.chatId);
            await until(() => rowOf(world, agent.chatId).agentId == back.id);

            expect(
              rowOf(world, agent.chatId).newsAt,
              DateTime.utc(2026, 11, 12, 9),
            );
          },
        );
      });

      group(
        'Given a chat made at 09:00 whose agent asked an Allow? at 09:05, '
        'and the server stopped,',
        () {
          late int chatId;

          setUpAll(() async {
            final before = await ChatWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 12, 9),
            );
            final agent = await before.launch();
            chatId = agent.chatId;
            await askAllow(
              before,
              agent,
              'git push',
              at: DateTime.utc(2026, 11, 12, 9, 5),
            );
            await before.close();
          });

          test(
            'when the server starts again, '
            'then its row says it last had something for you at 09:05.',
            () async {
              final world = await ChatWorld.start(sessionBuilder);
              await until(() => world.list.rowOf(chatId) != null);

              expect(
                rowOf(world, chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );
        },
      );

      group(
        'Given a chat made at 09:00 by a server that kept no news time, whose agent answered you at 10:00,',
        () {
          late int chatId;

          setUpAll(() async {
            final before = await ChatWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 12, 9),
            );
            chatId = (await before.launch()).chatId;
            await before.close();
            final chat = await Chat.db.findById(sessionBuilder.build(), chatId);
            await Chat.db.updateRow(
              sessionBuilder.build(),
              chat!.copyWith(
                newsAt: null,
                answeredAt: DateTime.utc(2026, 11, 12, 10),
              ),
              columns: (t) => [t.newsAt, t.answeredAt],
            );
          });

          test(
            'when the server starts, '
            'then its row says it last had something for you at 10:00.',
            () async {
              final world = await ChatWorld.start(sessionBuilder);
              await until(() => world.list.rowOf(chatId) != null);

              expect(
                rowOf(world, chatId).newsAt,
                DateTime.utc(2026, 11, 12, 10),
              );
            },
          );
        },
      );

      group(
        'Given a chat made at 09:00 by a server that kept no news time, whose agent never answered you,',
        () {
          late int chatId;

          setUpAll(() async {
            final before = await ChatWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 12, 9),
            );
            chatId = (await before.launch()).chatId;
            await before.close();
            final chat = await Chat.db.findById(sessionBuilder.build(), chatId);
            await Chat.db.updateRow(
              sessionBuilder.build(),
              chat!.copyWith(newsAt: null, answeredAt: null),
              columns: (t) => [t.newsAt, t.answeredAt],
            );
          });

          test(
            'when the server starts, '
            'then its row says it last had something for you at 09:00.',
            () async {
              final world = await ChatWorld.start(sessionBuilder);
              await until(() => world.list.rowOf(chatId) != null);

              expect(
                rowOf(world, chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
