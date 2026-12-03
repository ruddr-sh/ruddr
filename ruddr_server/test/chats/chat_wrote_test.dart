import 'dart:async';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeEnqueue, claudePrompt, claudeReply, claudeTurnEnd;

/// Each time chat [chatId]'s row on a rail of [list] says when you last
/// wrote in it, as that rail watches from now: the row's first, then each
/// change of it, null for never.
Future<List<DateTime?>> wroteSeenBy(ChatList list, int chatId) async {
  final ready = Completer<void>();
  final times = <DateTime?>[];
  final watching = list.watchList().listen((event) {
    for (final row in [...?event.rows, ?event.row]) {
      if (row.chatId != chatId) continue;
      if (!ready.isCompleted) {
        times.add(row.wroteAt);
        ready.complete();
      } else if (times.last != row.wroteAt) {
        times.add(row.wroteAt);
      }
    }
  });
  addTearDown(watching.cancel);
  await ready.future;
  return times;
}

/// A chat's row says when you last wrote in it (S292; shell.md, Focus
/// lists the chats you wrote in within the last three hours): your
/// message, typed, queued or held, as the server took it, or your first,
/// that started the chat. Its agent's answer and another agent's message
/// never set it, nor a chat made with no message of yours, or a member
/// whose task is its coordinator's mail. Kept across restarts.
void main() {
  withServerpod(
    'When you last wrote in a chat',
    (sessionBuilder, _) {
      /// Chat [chatId]'s row in [world] now.
      ChatListRow rowOf(ChatWorld world, int chatId) =>
          world.list.rowOf(chatId)!;

      group(
        'Given a live Claude chat made at 09:00 with no task, whose only turn, ended at 09:00:06, was another agent\'s mail\'s, with its reply,',
        () {
          var clock = DateTime.utc(2026, 12, 1, 9);
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            clock = DateTime.utc(2026, 12, 1, 9);
            world = await ChatWorld.start(sessionBuilder, now: () => clock);
            agent = await world.launch();
            path = '${(await scratchFolder()).path}/transcript.jsonl';
            await writeLines(path, [
              claudePrompt(
                'mail-1',
                '<hc from="t7 review">Tests pass on main.</hc>',
                DateTime.utc(2026, 12, 1, 9, 0, 1),
              ),
              claudeReply(
                'r1',
                'Good, merging.',
                DateTime.utc(2026, 12, 1, 9, 0, 5),
                tokens: 40000,
              ),
              claudeTurnEnd('e1', DateTime.utc(2026, 12, 1, 9, 0, 6)),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'session-${agent.chatId}',
              path: path,
            );
            await rowRead(
              world.list,
              agent.chatId,
              (row) =>
                  row.lastTurnEndedAt == DateTime.utc(2026, 12, 1, 9, 0, 6),
            );
          });

          test(
            'when its row is read, '
            'then it says you never wrote in it.',
            () {
              expect(rowOf(world, agent.chatId).wroteAt, isNull);
            },
          );

          test(
            'when you send "Is the parser done?" through the app at 09:05, '
            'then its row says you last wrote in it at 09:05.',
            () async {
              clock = DateTime.utc(2026, 12, 1, 9, 5);
              await world.agents.sendToChat(
                agent.chatId,
                'Is the parser done?',
              );

              expect(
                rowOf(world, agent.chatId).wroteAt,
                DateTime.utc(2026, 12, 1, 9, 5),
              );
            },
          );

          test(
            'when its agent works, you send "Run the parser tests." through the app at 09:05, which Claude queues, '
            'and hc answers the send at 09:05:05, '
            'then its row says you last wrote in it at 09:05.',
            () async {
              await world.report(agent.id, 'working');
              final typed = Completer<void>();
              final answer = Completer<void>();
              addTearDown(() {
                if (!answer.isCompleted) answer.complete();
              });
              world.terminals.answeringSend = (terminal, text) {
                if (text != 'Run the parser tests.') return null;
                typed.complete();
                return answer.future;
              };
              clock = DateTime.utc(2026, 12, 1, 9, 5);
              final sent = world.agents.sendToChat(
                agent.chatId,
                'Run the parser tests.',
              );
              await typed.future.timeout(hangAfter);
              await appendLines(path, [
                claudeEnqueue('Run the parser tests.', clock),
              ]);
              await until(
                () => world.transcripts.queuedOf(agent.chatId).isNotEmpty,
              );
              clock = DateTime.utc(2026, 12, 1, 9, 5, 5);
              answer.complete();
              await sent;

              expect(
                rowOf(world, agent.chatId).wroteAt,
                DateTime.utc(2026, 12, 1, 9, 5),
              );
            },
          );

          test(
            'when its agent works, you send "Run the parser tests." through the app at 09:05, and hc loses its answer with its connection after typing it, '
            'and the server connects again at 09:05:05, before Claude\'s queue shows it at 09:05:10, '
            'then its row says you never wrote in it until the queue shows it, then that you last wrote in it at 09:05.',
            () async {
              await world.report(agent.id, 'working');
              final answer = world.core.onCall;
              world.core.onCall = (method, params) {
                final result = answer(method, params);
                if (method != 'terminal.send' ||
                    params['text'] != 'Run the parser tests.') {
                  return result;
                }
                world.core.subscribers.single.drop();
                return FakeHcCore.noReply;
              };
              clock = DateTime.utc(2026, 12, 1, 9, 5);
              final failure = await failureOf(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Run the parser tests.',
                ),
              );
              clock = DateTime.utc(2026, 12, 1, 9, 5, 5);
              await until(
                () =>
                    world.core.connections >= 2 &&
                    world.agents.gateway.connected,
              );
              final beforeQueue = rowOf(world, agent.chatId).wroteAt;
              clock = DateTime.utc(2026, 12, 1, 9, 5, 10);
              await appendLines(path, [
                claudeEnqueue('Run the parser tests.', clock),
              ]);
              await until(() => rowOf(world, agent.chatId).wroteAt != null);

              expect(
                (
                  (failure as AgentException?)?.kind,
                  beforeQueue,
                  rowOf(world, agent.chatId).wroteAt,
                ),
                (
                  AgentErrorKind.unavailable,
                  null,
                  DateTime.utc(2026, 12, 1, 9, 5),
                ),
              );
            },
          );

          test(
            'when its agent is idle, you send "Run the parser tests." through the app at 09:05, and hc loses its answer with its connection before typing it, '
            'and the server connects again at 09:05:05, '
            'then the list\'s first read after it says you never wrote in it, and its news is still at 09:00.',
            () async {
              await world.report(agent.id, 'idle');
              final answer = world.core.onCall;
              world.core.onCall = (method, params) {
                if (method != 'terminal.send' ||
                    params['text'] != 'Run the parser tests.') {
                  return answer(method, params);
                }
                world.core.subscribers.single.drop();
                return FakeHcCore.noReply;
              };
              clock = DateTime.utc(2026, 12, 1, 9, 5);
              final failure = await failureOf(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Run the parser tests.',
                ),
              );
              clock = DateTime.utc(2026, 12, 1, 9, 5, 5);
              await until(
                () =>
                    world.core.connections >= 2 &&
                    world.agents.gateway.connected,
              );
              final row = (await world.list.watchList().first).rows!
                  .singleWhere((row) => row.chatId == agent.chatId);

              expect(
                ((failure as AgentException?)?.kind, row.wroteAt, row.newsAt),
                (
                  AgentErrorKind.unavailable,
                  null,
                  DateTime.utc(2026, 12, 1, 9),
                ),
              );
            },
          );

          test(
            'when its agent is blocked on a card, and hc refuses "Run the parser tests.", sent through the app at 09:05, '
            'then its row still says you never wrote in it.',
            () async {
              world.terminals.refuseSend = 'blocked';
              clock = DateTime.utc(2026, 12, 1, 9, 5);
              final failure = await failureOf(
                () => world.agents.sendToChat(
                  agent.chatId,
                  'Run the parser tests.',
                ),
              );

              expect(
                (
                  (failure as AgentException?)?.kind,
                  rowOf(world, agent.chatId).wroteAt,
                ),
                (AgentErrorKind.blocked, null),
              );
            },
          );

          test(
            'when you send "Is the parser done?" through the app at 09:05, '
            'and its agent answers "Not yet, the lexer first." at 09:06, its turn ending at 09:06:01, '
            'then its row still says you last wrote in it at 09:05.',
            () async {
              clock = DateTime.utc(2026, 12, 1, 9, 5);
              await world.agents.sendToChat(
                agent.chatId,
                'Is the parser done?',
              );
              clock = DateTime.utc(2026, 12, 1, 9, 6, 1);
              await appendLines(path, [
                claudePrompt(
                  'p1',
                  'Is the parser done?',
                  DateTime.utc(2026, 12, 1, 9, 5),
                ),
                claudeReply(
                  'r2',
                  'Not yet, the lexer first.',
                  DateTime.utc(2026, 12, 1, 9, 6),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 12, 1, 9, 6, 1)),
              ]);
              await until(
                () =>
                    rowOf(world, agent.chatId).answeredAt ==
                    DateTime.utc(2026, 12, 1, 9, 6, 1),
              );

              expect(
                rowOf(world, agent.chatId).wroteAt,
                DateTime.utc(2026, 12, 1, 9, 5),
              );
            },
          );

          test(
            'when another agent\'s message "Tests pass on main." comes through the server at 09:05, '
            'then its row still says you never wrote in it.',
            () async {
              final other = await world.launch();
              clock = DateTime.utc(2026, 12, 1, 9, 5);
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

              expect(rowOf(world, agent.chatId).wroteAt, isNull);
            },
          );
        },
      );

      group('Given a live Claude chat made at 09:00, its agent idle,', () {
        var clock = DateTime.utc(2026, 12, 1, 9);
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          clock = DateTime.utc(2026, 12, 1, 9);
          world = await ChatWorld.start(sessionBuilder, now: () => clock);
          agent = await world.launch();
          world.terminals.status(agent.id, 'idle');
          await until(
            () =>
                world.agents.agents[agent.id]?.status?.state == AgentState.idle,
          );
        });

        group(
          'when two rails watch it, it pauses at 09:05, and you send "Is the parser done?" through the app at 09:10, which waits for it, '
          'and it resumes at 09:20, your message typed in, and the server starts again,',
          () {
            late List<DateTime?> first;
            late List<DateTime?> second;
            late DateTime? restarted;

            setUp(() async {
              first = await wroteSeenBy(world.list, agent.chatId);
              second = await wroteSeenBy(world.list, agent.chatId);
              clock = DateTime.utc(2026, 12, 1, 9, 5);
              await world.pause(agent.chatId, session: 'paused-session');
              await until(() => rowOf(world, agent.chatId).pausedAt != null);
              clock = DateTime.utc(2026, 12, 1, 9, 10);
              await world.agents.sendToChat(
                agent.chatId,
                'Is the parser done?',
              );
              clock = DateTime.utc(2026, 12, 1, 9, 20);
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
              restarted = (await after.list.watchList().first).rows!
                  .singleWhere((row) => row.chatId == agent.chatId)
                  .wroteAt;
            });

            test(
              'then each rail said you never wrote in it, then that you last wrote in it at 09:10, and no later.',
              () {
                expect(
                  [first, second],
                  [
                    [null, DateTime.utc(2026, 12, 1, 9, 10)],
                    [null, DateTime.utc(2026, 12, 1, 9, 10)],
                  ],
                );
              },
            );

            test(
              'then the restarted server\'s first snapshot says you last wrote in it at 09:10.',
              () {
                expect(restarted, DateTime.utc(2026, 12, 1, 9, 10));
              },
            );
          },
        );
      });

      test(
        'Given a chat you start through the app at 09:00 with your first message "Map the parser." as its task, '
        'when its row is read, '
        'then it says you last wrote in it at 09:00.',
        () async {
          final world = await ChatWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 12, 1, 9),
          );
          final agent = await world.launch(task: 'Map the parser.');
          await until(() => world.list.rowOf(agent.chatId) != null);

          expect(
            rowOf(world, agent.chatId).wroteAt,
            DateTime.utc(2026, 12, 1, 9),
          );
        },
      );

      test(
        'Given a coordinator\'s chat made at 09:00, '
        'when it starts an implementer at 09:05 whose task is its mail "Fix the parser", '
        'then the implementer\'s row says you never wrote in it.',
        () async {
          var clock = DateTime.utc(2026, 12, 1, 9);
          final world = await ChatWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
            now: () => clock,
          );
          final coordinator = await coordinatorIn(world);
          clock = DateTime.utc(2026, 12, 1, 9, 5);
          final member = await startIn(
            world,
            coordinator,
            'implementer',
            task: 'Fix the parser',
          );

          await until(() => world.list.rowOf(member.chatId) != null);

          expect(rowOf(world, member.chatId).wroteAt, isNull);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
