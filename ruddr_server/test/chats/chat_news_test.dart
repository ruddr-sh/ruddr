import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' show ForYouKind;
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../approvals/support/approval_world.dart'
    show claudeBashCall, claudeCallResult;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/state_world.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeCompaction,
        claudeDequeue,
        claudeEnqueue,
        claudePrompt,
        claudeReply,
        claudeTurnEnd;

/// Each time chat [chatId]'s row on a rail of [list] says it last had
/// something for you, as that rail watches from now: the row's first, then
/// each change of it.
Future<List<DateTime>> newsSeenBy(ChatList list, int chatId) async {
  final ready = Completer<void>();
  final times = <DateTime>[];
  final watching = list.watchList().listen((event) {
    for (final row in [...?event.rows, ?event.row]) {
      if (row.chatId != chatId) continue;
      if (times.isEmpty || times.last != row.newsAt) times.add(row.newsAt!);
      if (!ready.isCompleted) ready.complete();
    }
  });
  addTearDown(watching.cancel);
  await ready.future;
  return times;
}

/// A chat's row says when it last had something for you (S89; the owner,
/// 2026-11-12: "Chats should only reorder when they have an update for
/// me"): as it's made, then with each event for you (S211), or as you send
/// it a message through the app (L101), never going back. What calls you
/// writes its event, so your turn's end, an Allow? and a stop are the
/// calls' tests' (for_you_calls_test). A working agent's lines, its calls
/// and its statuses, a turn you didn't start, another agent's message, a
/// compaction, its headline and its state's blocks, a pause and a resume
/// leave it. Kept across restarts, with its event and whether it's at
/// work; a chat from before it reads when its agent last answered you,
/// else when it was made.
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
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.lastTurnEndedAt == readTo,
        );
        return (agent, path);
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
            'then its row still says it last had something for you at 09:00, with no event for you.',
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

              final row = rowOf(world, agent.chatId);
              expect(
                (row.newsAt, row.forYouAt),
                (DateTime.utc(2026, 11, 12, 9), null),
              );
            },
          );

          test(
            'when you send "Is the parser done?" through the app at 09:05, '
            'then its row says it last had something for you at 09:05.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await world.agents.sendToChat(
                agent.chatId,
                'Is the parser done?',
              );
              await until(
                () =>
                    rowOf(world, agent.chatId).newsAt !=
                    DateTime.utc(2026, 11, 12, 9),
              );

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );

          test(
            'when two rails watch it, its agent works, you send "Run the parser tests." through the app at 09:05, which Claude queues then, '
            'and Claude takes it at 09:10, its agent writing its words, '
            'then each rail says it last had something for you at 09:00, then at 09:05, and no later.',
            () async {
              final first = await newsSeenBy(world.list, agent.chatId);
              final second = await newsSeenBy(world.list, agent.chatId);
              world.terminals.status(agent.id, 'working');
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await world.agents.sendToChat(
                agent.chatId,
                'Run the parser tests.',
              );
              await appendLines(path, [
                claudeEnqueue('Run the parser tests.', clock),
              ]);
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await appendLines(path, [
                claudeDequeue(clock),
                claudePrompt('p2', 'Run the parser tests.', clock),
                claudeReply(
                  'r2',
                  'They pass; reading the lexer next.',
                  clock,
                  tokens: 41000,
                ),
              ]);
              await until(
                () =>
                    rowOf(world, agent.chatId).latestMessageAt ==
                    DateTime.utc(2026, 11, 12, 9, 10),
              );

              expect(
                [first, second],
                [
                  [
                    DateTime.utc(2026, 11, 12, 9),
                    DateTime.utc(2026, 11, 12, 9, 5),
                  ],
                  [
                    DateTime.utc(2026, 11, 12, 9),
                    DateTime.utc(2026, 11, 12, 9, 5),
                  ],
                ],
              );
            },
          );

          test(
            'when another agent\'s message "Tests pass on main." comes through the server at 09:05, '
            'then its row still says it last had something for you at 09:00.',
            () async {
              await world.report(agent.id, 'idle');
              final other = await world.launch();
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await world.agents.sendToChat(
                agent.chatId,
                'Tests pass on main.',
                caller: other.id,
              );
              await until(
                () => world.core.calls.any(
                  (call) =>
                      call.$1 == 'terminal.send' &&
                      call.$2['terminal'] == agent.id,
                ),
              );

              expect(
                rowOf(world, agent.chatId).newsAt,
                DateTime.utc(2026, 11, 12, 9),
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
        'Given a live Claude chat made at 09:00, to which you sent "Is the parser done?" through the app at 09:10,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await ChatWorld.start(sessionBuilder, now: () => clock);
            agent = await world.launch();
            clock = DateTime.utc(2026, 11, 12, 9, 10);
            await world.agents.sendToChat(agent.chatId, 'Is the parser done?');
            await until(
              () =>
                  rowOf(world, agent.chatId).newsAt ==
                  DateTime.utc(2026, 11, 12, 9, 10),
            );
          });

          test(
            'when an Allow?\'s event for you comes, dated 09:05, '
            'then its row still says it last had something for you at 09:10, its event for you at 09:05: news never goes back.',
            () async {
              await world.agents.forYou(
                agent.chatId,
                ForYouKind.allow,
                DateTime.utc(2026, 11, 12, 9, 5),
              );

              final row = rowOf(world, agent.chatId);
              expect(
                (row.newsAt, row.forYouAt),
                (
                  DateTime.utc(2026, 11, 12, 9, 10),
                  DateTime.utc(2026, 11, 12, 9, 5),
                ),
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
            'then its row still says it last had something for you at 09:00, with no event for you: its state is no news.',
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

              final row = rail.rowOf(chatId)!;
              expect(
                (row.newsAt, row.forYouAt),
                (DateTime.utc(2026, 11, 12, 9), null),
              );
            },
          );
        },
      );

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

        group(
          'when two rails watch it, it pauses at 09:05, you send "Is the parser done?" through the app at 09:10, which waits for it, '
          'it resumes at 09:20 and your message is typed in, and the server starts again,',
          () {
            late List<DateTime> first;
            late List<DateTime> second;
            late DateTime restarted;

            setUp(() async {
              first = await newsSeenBy(world.list, agent.chatId);
              second = await newsSeenBy(world.list, agent.chatId);
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await world.pause(agent.chatId, session: 'paused-session');
              await until(() => rowOf(world, agent.chatId).pausedAt != null);
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.agents.sendToChat(
                agent.chatId,
                'Is the parser done?',
              );
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await world.readyBack(agent.chatId);
              await untilHeld(sessionBuilder, agent.chatId, [
                ('Is the parser done?', HeldState.typed),
              ]);
              final terminals = world.terminals.records.values.toList();
              await world.close();
              final after = await ChatWorld.start(
                sessionBuilder,
                now: () => clock,
                hcTerminals: terminals,
              );
              addTearDown(after.close);
              restarted = (await untilDone(
                after.list.watchList().first,
                'the list after the restart',
              )).rows!.singleWhere((row) => row.chatId == agent.chatId).newsAt!;
            });

            test(
              'then each rail said it last had something for you at 09:00, then at 09:10, and no later.',
              () {
                expect(
                  [first, second],
                  [
                    [
                      DateTime.utc(2026, 11, 12, 9),
                      DateTime.utc(2026, 11, 12, 9, 10),
                    ],
                    [
                      DateTime.utc(2026, 11, 12, 9),
                      DateTime.utc(2026, 11, 12, 9, 10),
                    ],
                  ],
                );
              },
            );

            test(
              'then the restarted server says it last had something for you at 09:10.',
              () {
                expect(restarted, DateTime.utc(2026, 11, 12, 9, 10));
              },
            );
          },
        );
      });

      group(
        'Given a chat made at 09:00 whose Allow?\'s event for you came at 09:05, to which you sent "Is the parser done?" through the app at 09:10, as that event was kept, '
        'and the server stopped,',
        () {
          late int chatId;

          setUpAll(() async {
            var clock = DateTime.utc(2026, 11, 12, 9);
            final before = await ChatWorld.start(
              sessionBuilder,
              now: () => clock,
            );
            chatId = (await before.launch()).chatId;
            clock = DateTime.utc(2026, 11, 12, 9, 10);
            await Future.wait([
              before.agents.forYou(
                chatId,
                ForYouKind.allow,
                DateTime.utc(2026, 11, 12, 9, 5),
              ),
              before.agents.sendToChat(chatId, 'Is the parser done?'),
            ]);
            await before.close();
          });

          group('when the server starts again,', () {
            late ChatWorld world;
            late ChatListRow first;

            setUpAll(() async {
              world = await ChatWorld.start(sessionBuilder);
              first =
                  (await untilDone(
                    world.list.watchList().first,
                    'the list after the restart',
                  )).rows!.singleWhere(
                    (row) => row.chatId == chatId,
                  );
            });

            tearDownAll(() => world.close());

            test(
              'then its row says it last had something for you at 09:10, your message\'s, from the rail\'s first snapshot.',
              () {
                expect(first.newsAt, DateTime.utc(2026, 11, 12, 9, 10));
              },
            );

            test(
              'then its row\'s event for you is at 09:05, from the rail\'s first snapshot.',
              () {
                expect(first.forYouAt, DateTime.utc(2026, 11, 12, 9, 5));
              },
            );
          });
        },
      );

      group(
        'Given a chat made at 09:00 whose agent works, an Allow?\'s event for you come at 09:05, '
        'and the server stopped,',
        () {
          late int chatId;
          late List<Map<String, Object?>> terminals;

          setUpAll(() async {
            final before = await ChatWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 12, 9),
            );
            final agent = await before.launch();
            chatId = agent.chatId;
            before.terminals.status(agent.id, 'working');
            await until(
              () =>
                  before.agents.recordOf(chatId)?.liveTerminal?.status ==
                  AgentState.working,
            );
            await before.agents.forYou(
              chatId,
              ForYouKind.allow,
              DateTime.utc(2026, 11, 12, 9, 5),
            );
            terminals = before.terminals.records.values.toList();
            await before.close();
          });

          group('when the server starts again, hc saying its agent works,', () {
            late ChatWorld world;
            late ChatListRow first;

            setUpAll(() async {
              world = await ChatWorld.start(
                sessionBuilder,
                hcTerminals: terminals,
              );
              first =
                  (await untilDone(
                    world.list.watchList().first,
                    'the list after the restart',
                  )).rows!.singleWhere(
                    (row) => row.chatId == chatId,
                  );
              await until(
                () =>
                    world.agents.recordOf(chatId)?.liveTerminal?.status ==
                    AgentState.working,
              );
            });

            tearDownAll(() => world.close());

            test(
              'then its row says it last had something for you at 09:05, from the rail\'s first snapshot.',
              () {
                expect(first.newsAt, DateTime.utc(2026, 11, 12, 9, 5));
              },
            );

            test(
              'then its row\'s event for you is at 09:05, from the rail\'s first snapshot.',
              () {
                expect(first.forYouAt, DateTime.utc(2026, 11, 12, 9, 5));
              },
            );
          });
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
