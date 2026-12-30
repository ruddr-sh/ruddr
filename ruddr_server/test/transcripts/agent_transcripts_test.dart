import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/calls/your_turn.dart';
import 'package:ruddr_server/src/chats/history_expiry.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:ruddr_server/src/transcripts/thread_routing.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart'
    show TranscriptWriter;
import 'package:ruddr_server/src/transcripts/whole_at.dart';
import 'package:test/test.dart';

import '../calls/support/call_world.dart';
import '../chats/support/compaction_world.dart'
    show codexPrompt, codexReply, codexTurnEnd;
import '../grok/support/grok_lines.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/fixtures.dart';

/// A chat's transcripts, each read by the agent that wrote it (S648;
/// other-agents.md, *A chat moves to another agent*): its row names that
/// agent as it's made, its terminal's, and its pages, its map, its thread,
/// its links, its work, its requests, its goal, what it ran on and when
/// its history expires read each transcript as that agent's; a row from
/// before names none, and reads as its chat's. A session that went on
/// after another agent's shows in parts, each in its place by its time.
void main() {
  withServerpod(
    'A chat\'s transcripts, each read by its agent',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given a chat whose Claude terminal labelled its startup session, '
        'and Codex\'s terminal its own after it, its map read then, '
        'and Claude\'s terminal its session going on after that, from where it ended, at its time, '
        'and each agent\'s last reply holding a link,',
        () {
          late AgentMoves moves;
          late int wentOnFrom;

          setUpAll(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.claude,
              createdAt: DateTime.utc(2026, 11, 30, 15),
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, minItems: 4),
            );
            await moves.writes('s-1', [
              for (final line in fixtureLines('claude/first_turn.jsonl'))
                swapped(line, {
                  '"text":"0"': '"text":"See https://atlas.example/claude"',
                }),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 11, 30, 15, 8),
            );
            moves.movesTo(AgentKind.codex);
            await moves.writes('c-1', [
              for (final line in fixtureLines('codex/patches.jsonl'))
                swapped(line, {
                  'Created `/tmp/hc.PQIOIA/outside.txt` with the line `one`.':
                      'See https://atlas.example/codex',
                }),
            ]);
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 7, 22, 40),
            );
            // Cut as the chat stood then: its next read cuts on from there.
            await moves.service.map(moves.chat.id!);
            moves.movesTo(AgentKind.claude);
            wentOnFrom = await File(moves.pathOf('s-1')).length();
            await moves.service.goesOn(
              moves.chat.id!,
              's-1',
              from: wentOnFrom,
              at: DateTime.utc(2026, 12, 10, 18, 46),
            );
            await moves.writes('s-1', fixtureLines('claude/kinds.jsonl'));
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'resume',
              at: DateTime.utc(2026, 12, 10, 18, 46, 1),
            );
          });

          group('when its rows are read,', () {
            late List<ChatTranscript> rows;

            setUpAll(() async {
              rows = await moves.service.transcriptsOf(moves.chat.id!);
            });

            test('then Codex\'s row names Codex, and Claude\'s Claude.', () {
              expect(
                [for (final row in rows) (row.sessionId, row.agent)],
                [('c-1', AgentKind.codex), ('s-1', AgentKind.claude)],
              );
            });

            test(
              'then Claude\'s row holds two parts, one from its start, at the time its row stood at, '
              'and one from where it went on, at that time.',
              () {
                final claude = rows.singleWhere(
                  (row) => row.sessionId == 's-1',
                );

                expect(
                  [for (final part in claude.parts!) (part.from, part.at)],
                  [
                    (0, DateTime.utc(2026, 11, 30, 15, 8)),
                    (wentOnFrom, DateTime.utc(2026, 12, 10, 18, 46)),
                  ],
                );
              },
            );
          });

          group('when its pages are read back one by one from its newest,', () {
            final pages = <List<ChatItem>>[];

            setUpAll(() async {
              String? before;
              do {
                final page = await moves.service.page(
                  moves.chat.id!,
                  before: before,
                );
                pages.insert(0, page.items);
                before = page.before;
              } while (before != null);
            });

            test(
              'then its messages read in the order they were said, oldest first: Claude\'s first turn, Codex\'s three and Claude\'s going on.',
              () {
                expect(_messagesOf([for (final page in pages) ...page]), [
                  // Claude's first turn.
                  (ChatItemKind.userText, '2026-11-30T15:08:16.171Z'),
                  (ChatItemKind.assistantText, '2026-11-30T15:08:19.546Z'),
                  // Codex's three.
                  (ChatItemKind.userText, '2026-12-07T22:40:06.754Z'),
                  (ChatItemKind.assistantText, '2026-12-07T22:40:17.363Z'),
                  (ChatItemKind.userText, '2026-12-07T22:40:17.784Z'),
                  (ChatItemKind.assistantText, '2026-12-07T22:40:22.127Z'),
                  (ChatItemKind.userText, '2026-12-07T22:40:22.562Z'),
                  (ChatItemKind.assistantText, '2026-12-07T22:40:26.685Z'),
                  // Claude's going on.
                  (ChatItemKind.userText, '2026-12-10T18:47:02.291Z'),
                  (ChatItemKind.assistantText, '2026-12-10T18:47:09.216Z'),
                ]);
              },
            );

            test('then no item comes on two pages.', () {
              final ids = [
                for (final page in pages)
                  for (final item in page) item.id,
              ];

              expect(ids.toSet(), hasLength(ids.length));
            });
          });

          group(
            'when its pages are read back by its map\'s pieces, one by one from its newest,',
            () {
              final pages = <List<ChatItem>>[];

              setUpAll(() async {
                await moves.service.map(moves.chat.id!);
                final newest = await moves.service.page(moves.chat.id!);
                pages.add(newest.items);
                String? before = newest.before;
                while (before != null) {
                  final page = await moves.service.page(
                    moves.chat.id!,
                    before: before,
                    pieces: true,
                  );
                  pages.insert(0, page.items);
                  before = page.before;
                }
              });

              test(
                'then its messages read in the order they were said, oldest first: Claude\'s first turn, Codex\'s three and Claude\'s going on.',
                () {
                  expect(_messagesOf([for (final page in pages) ...page]), [
                    // Claude's first turn.
                    (ChatItemKind.userText, '2026-11-30T15:08:16.171Z'),
                    (ChatItemKind.assistantText, '2026-11-30T15:08:19.546Z'),
                    // Codex's three.
                    (ChatItemKind.userText, '2026-12-07T22:40:06.754Z'),
                    (ChatItemKind.assistantText, '2026-12-07T22:40:17.363Z'),
                    (ChatItemKind.userText, '2026-12-07T22:40:17.784Z'),
                    (ChatItemKind.assistantText, '2026-12-07T22:40:22.127Z'),
                    (ChatItemKind.userText, '2026-12-07T22:40:22.562Z'),
                    (ChatItemKind.assistantText, '2026-12-07T22:40:26.685Z'),
                    // Claude's going on.
                    (ChatItemKind.userText, '2026-12-10T18:47:02.291Z'),
                    (ChatItemKind.assistantText, '2026-12-10T18:47:09.216Z'),
                  ]);
                },
              );

              test('then no item comes on two pages.', () {
                final ids = [
                  for (final page in pages)
                    for (final item in page) item.id,
                ];

                expect(ids.toSet(), hasLength(ids.length));
              });
            },
          );

          group('when its map is read again,', () {
            late ChatMap map;

            setUpAll(() async {
              map = await moves.service.map(moves.chat.id!);
            });

            test(
              'then its stretches go in the order they were said, each counting its messages, 2 of Claude\'s first turn, 6 of Codex\'s and 2 of Claude\'s going on.',
              () {
                expect(
                  [
                    for (final stretch in map.stretches)
                      (stretch.from.toIso8601String(), stretch.messages),
                  ],
                  [
                    ('2026-11-30T15:08:16.171Z', 2),
                    ('2026-12-07T22:40:06.754Z', 6),
                    ('2026-12-10T18:47:02.291Z', 2),
                  ],
                );
              },
            );

            test(
              'then its days start in order, on 30 November, 7 December and 10 December, each in its stretch.',
              () {
                expect(
                  [for (final day in map.days) (day.day, day.stretch)],
                  [('2026-11-30', 0), ('2026-12-07', 1), ('2026-12-10', 2)],
                );
              },
            );
          });

          group(
            'when its map\'s stretches are read forward, each by its cursor,',
            () {
              final read = <ChatPage>[];

              setUpAll(() async {
                final map = await moves.service.map(moves.chat.id!);
                for (final stretch in map.stretches) {
                  read.add(
                    await moves.service.page(
                      moves.chat.id!,
                      before: stretch.cursor,
                    ),
                  );
                }
              });

              test(
                'then each reads its own messages, Claude\'s first turn\'s, Codex\'s and Claude\'s going on\'s.',
                () {
                  expect(
                    [
                      for (final page in read)
                        [
                          for (final (_, at) in _messagesOf(page.items)) at,
                        ],
                    ],
                    [
                      ['2026-11-30T15:08:16.171Z', '2026-11-30T15:08:19.546Z'],
                      [
                        '2026-12-07T22:40:06.754Z',
                        '2026-12-07T22:40:17.363Z',
                        '2026-12-07T22:40:17.784Z',
                        '2026-12-07T22:40:22.127Z',
                        '2026-12-07T22:40:22.562Z',
                        '2026-12-07T22:40:26.685Z',
                      ],
                      ['2026-12-10T18:47:02.291Z', '2026-12-10T18:47:09.216Z'],
                    ],
                  );
                },
              );

              test(
                'then Codex\'s begins in the run Claude\'s first turn left, its call and its output.',
                () {
                  expect(
                    (read[1].lead?.runId, read[1].lead?.runAt),
                    (
                      // Claude's Bash call.
                      '1f7c1e33-51f5-4767-a6c1-3f58e4912234',
                      2,
                    ),
                  );
                },
              );
            },
          );

          test(
            'when its links are read, '
            'then they hold Codex\'s link and Claude\'s, the newest first.',
            () async {
              final links = await moves.service.links(moves.chat.id!);

              expect(
                [for (final link in links.links) link.url],
                [
                  'https://atlas.example/codex',
                  'https://atlas.example/claude',
                ],
              );
            },
          );

          test(
            'when its work is read, '
            'then it holds the files Codex\'s patches wrote.',
            () async {
              final work = await moves.service.work(moves.chat.id!);

              expect(work.wrote.keys, {
                '/tmp/hc.PQIOIA/work/a.txt',
                '/tmp/hc.PQIOIA/work/b.txt',
                '/tmp/hc.PQIOIA/outside.txt',
              });
            },
          );

          test(
            'when its requests\' tokens are read, '
            'then they hold each agent\'s by its own rule, 2 on 30 November, 9 on 7 December and 3 on 10 December.',
            () async {
              final requests = await moves.service.tokens(moves.chat.id!);

              final days = <String, int>{};
              for (final request in requests) {
                final day = request.at.toIso8601String().substring(0, 10);
                days[day] = (days[day] ?? 0) + 1;
              }
              expect(days, {'2026-11-30': 2, '2026-12-07': 9, '2026-12-10': 3});
            },
          );

          group('when Codex\'s first message is sought, '
              'and read whole at its place,', () {
            late ({String path, int start, int end})? line;
            late ChatItem? whole;

            setUpAll(() async {
              const id = '01a252aa-105e-7b51-a964-25d76268c905';
              line = (await moves.service.messageAt(moves.chat.id!, id))?.line;
              whole = await moves.service.item(
                moves.chat.id!,
                wholeAtOf('c-1', line!.start, id),
              );
            });

            test('then it lies in Codex\'s transcript.', () {
              expect(line?.path, moves.pathOf('c-1'));
            });

            test('then it reads whole as your message to Codex.', () {
              expect(
                (whole?.kind, whole?.at.toIso8601String()),
                (
                  ChatItemKind.userText,
                  '2026-12-07T22:40:06.754Z',
                ),
              );
            });
          });
        },
      );

      group(
        'Given a chat whose Claude terminal labelled its startup session, '
        'and Codex\'s terminal its own after it, '
        'and whose thread holds Claude\'s turn and Codex\'s first,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.claude,
              createdAt: DateTime.utc(2026, 11, 30, 15),
            );
            await moves.writes('s-1', fixtureLines('claude/first_turn.jsonl'));
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 11, 30, 15, 8),
            );
            moves.movesTo(AgentKind.codex);
            final codex = fixtureLines('codex/patches.jsonl');
            await moves.writes('c-1', codex);
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 7, 22, 40),
            );
            // Codex's first turn: its lines through its first end.
            final firstTurn = linesOf(codex, '"type":"task_complete"');
            moves.service.threads = _Spans([
              ThreadSpan(
                threadId: 1,
                chatId: moves.chat.id!,
                path: moves.pathOf('s-1'),
                start: 0,
                end: await File(moves.pathOf('s-1')).length(),
                at: DateTime.utc(2026, 11, 30, 15, 8, 16),
                kind: ThreadSpanKind.message,
              ),
              ThreadSpan(
                threadId: 1,
                chatId: moves.chat.id!,
                path: moves.pathOf('c-1'),
                start: 0,
                end: firstTurn.fold<int>(
                  0,
                  (end, line) => end + utf8.encode(line).length + 1,
                ),
                at: DateTime.utc(2026, 12, 7, 22, 40, 6),
                kind: ThreadSpanKind.message,
              ),
            ]);
          });

          test(
            'when its thread\'s page is read, '
            'then it holds Claude\'s turn and Codex\'s first after it.',
            () async {
              final page = await moves.service.threadPage(moves.chat.id!, 1);

              expect(_messagesOf(page.items), [
                (ChatItemKind.userText, '2026-11-30T15:08:16.171Z'),
                (ChatItemKind.assistantText, '2026-11-30T15:08:19.546Z'),
                (ChatItemKind.userText, '2026-12-07T22:40:06.754Z'),
                (ChatItemKind.assistantText, '2026-12-07T22:40:17.363Z'),
              ]);
            },
          );
        },
      );

      group(
        'Given a chat whose Claude terminal labelled its startup session, '
        'and which moved to Codex while Claude still runs,',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.claude,
              createdAt: DateTime.utc(2026, 11, 30, 15),
            );
            await moves.writes('s-1', fixtureLines('claude/first_turn.jsonl'));
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 11, 30, 15, 8),
            );
            moves.movesTo(AgentKind.codex);
          });

          test(
            'when Claude\'s terminal labels the session a /clear starts, '
            'then its row names Claude, its terminal\'s agent.',
            () async {
              await moves.writes('s-2', fixtureLines('claude/cleared.jsonl'));
              await moves.labels(
                AgentKind.claude,
                's-2',
                source: 'clear',
                at: DateTime.utc(2026, 11, 30, 15, 9),
              );

              final rows = await moves.service.transcriptsOf(moves.chat.id!);
              expect(
                [for (final row in rows) (row.sessionId, row.agent)],
                [('s-1', AgentKind.claude), ('s-2', AgentKind.claude)],
              );
            },
          );
        },
      );

      group(
        'Given a chat whose Codex terminal labelled its session, '
        'and whose first turn, your message on thread t1, left `sleep 15; echo probe-done` running, '
        'and which moved to Claude before Claude\'s terminal labelled one,',
        () {
          late AgentMoves moves;
          late List<String> codex;

          setUpAll(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.codex,
              createdAt: DateTime.utc(2026, 11, 10, 21),
            );
            codex = [
              for (final line in fixtureLines(
                'codex/background_commands.jsonl',
              ).take(28))
                swapped(line, {
                  '"text":"Start the shell command':
                      '"text":"[thread t1 · probe] Start the shell command',
                }),
            ];
            await moves.writes('c-1', codex);
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 11, 10, 21, 6),
            );
            moves.service.threads = _Spans(const [], tagged: {1: 1});
            moves.movesTo(AgentKind.claude);
          });

          test(
            'when what it left running is read for a terminal hc lists no more, '
            'then it is Codex\'s command, running since its call.',
            () async {
              final left = await moves.service.leftRunning(
                moves.chat.id!,
                'gone',
              );

              expect(left?.commands, [
                (
                  command: 'sleep 15; echo probe-done',
                  code: true,
                  since: DateTime.parse('2026-11-10T21:06:19.486Z'),
                ),
              ]);
            },
          );

          test(
            'when thread t1\'s run is read on from your message, '
            'then it ends where Codex\'s turn ended, Codex\'s words in it, read whole.',
            () async {
              // Where a line of Codex's starts: past those before it.
              int lineAt(int line) => codex
                  .take(line - 1)
                  .fold<int>(
                    0,
                    (end, each) => end + utf8.encode(each).length + 1,
                  );
              final run = await moves.service.runOf(
                moves.chat.id!,
                moves.pathOf('c-1'),
                // Your message's line.
                lineAt(13),
                threadId: 1,
              );

              expect(
                (run?.end, run?.words?.at, run?.whole),
                (
                  // Its task_complete's line.
                  lineAt(28),
                  DateTime.parse('2026-11-10T21:06:21.849Z'),
                  true,
                ),
              );
            },
          );
        },
      );

      group(
        'Given a chat of Grok\'s, your message on thread t1 answered at 12:00:02, that turn\'s end not read yet,',
        () {
          final at = DateTime.utc(2026, 12, 28, 12);
          DateTime second(int n) => at.add(Duration(seconds: n));
          final answered = [
            grokUser('g-1', 1, '[thread t1 · Parser] Does it hold?', second(1)),
            grokReply('g-1', 2, 'It holds.', second(2)),
          ];
          // That turn's end, read once one more message had come.
          final late = jsonEncode({
            ...jsonDecode(grokTurn('g-1', 1, second(2)))
                as Map<String, Object?>,
            'before': 1,
          });
          late AgentMoves moves;

          setUp(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.grok,
              createdAt: at,
            );
            moves.service.threads = _Spans(const [], tagged: {1: 1});
            await moves.writes('g-1', answered);
            await moves.labels(
              AgentKind.grok,
              'g-1',
              source: 'startup',
              at: at,
            );
          });

          test(
            'when Grok\'s next turn begins on its own background command\'s end, and answers before the end of the turn before comes, and the thread\'s run is read on from your message, '
            'then the run ends where that turn begins, its words those of 12:00:02 (S873).',
            () async {
              final notice = grokNotice('g-1', 3, 'Parser tests', second(3));
              await moves.writes('g-1', [
                notice,
                grokReply('g-1', 4, 'They pass.', second(4)),
                late,
              ]);

              final run = await moves.service.runOf(
                moves.chat.id!,
                moves.pathOf('g-1'),
                0,
                threadId: 1,
              );

              final above = answered.map((line) => '$line\n');
              expect(
                (run?.end, run?.words?.at),
                (utf8.encode(above.join()).length, second(2)),
              );
            },
          );

          test(
            'when your next message there begins Grok\'s next turn, the end of the turn before comes then, its answer at 12:00:04, and the thread\'s run is read on from your first, '
            'then the run goes on, that answer in it, as it does live (S873).',
            () async {
              await moves.writes('g-1', [
                grokUser(
                  'g-1',
                  3,
                  '[thread t1 · Parser] And its tests?',
                  second(3),
                ),
                late,
                grokReply('g-1', 4, 'They pass.', second(4)),
              ]);

              final run = await moves.service.runOf(
                moves.chat.id!,
                moves.pathOf('g-1'),
                0,
                threadId: 1,
              );

              expect((run?.end, run?.words?.at), (null, second(4)));
            },
          );
        },
      );

      test(
        'Given a chat whose Codex terminal left `sleep 15; echo probe-done` running, and which moved to Claude, whose terminal labelled a session since, '
        'when what Codex\'s terminal left running is read once hc lists it no more, its record naming Codex\'s transcript, '
        'then it is Codex\'s command (S707).',
        () async {
          final moves = await AgentMoves.start(
            sessionBuilder,
            agent: AgentKind.codex,
            createdAt: DateTime.utc(2026, 11, 10, 21),
          );
          await moves.writes(
            'c-1',
            fixtureLines('codex/background_commands.jsonl').take(28).toList(),
          );
          await moves.labels(
            AgentKind.codex,
            'c-1',
            source: 'startup',
            at: DateTime.utc(2026, 11, 10, 21, 6),
          );
          moves.movesTo(AgentKind.claude);
          await moves.writes('s-1', fixtureLines('claude/first_turn.jsonl'));
          await moves.labels(
            AgentKind.claude,
            's-1',
            source: 'startup',
            at: DateTime.utc(2026, 11, 10, 22),
          );

          final left = await moves.service.leftRunning(
            moves.chat.id!,
            'gone',
            on: moves.pathOf('c-1'),
          );

          expect(
            [for (final each in left!.commands) each.command],
            ['sleep 15; echo probe-done'],
          );
        },
      );

      group('Given a chat of Codex from before, whose row names no agent,', () {
        late AgentMoves moves;

        setUp(() async {
          moves = await AgentMoves.start(
            sessionBuilder,
            agent: AgentKind.codex,
            createdAt: DateTime.utc(2026, 12, 20, 12),
          );
          await moves.writes('c-1', fixtureLines('codex/turn.jsonl'));
          await ChatTranscript.db.insertRow(
            sessionBuilder.build(),
            ChatTranscript(
              chatId: moves.chat.id!,
              sessionId: 'c-1',
              path: moves.pathOf('c-1'),
              source: 'startup',
              at: DateTime.utc(2026, 12, 20, 12, 17),
            ),
          );
        });

        test(
          'when its newest page is read, '
          'then it holds Codex\'s turn as its chat\'s agent wrote it, your message and its reply.',
          () async {
            final page = await moves.service.page(moves.chat.id!);

            expect(_messagesOf(page.items), [
              (ChatItemKind.userText, '2026-12-20T12:17:37.105Z'),
              (ChatItemKind.assistantText, '2026-12-20T12:17:39.269Z'),
            ]);
          },
        );
      });

      group(
        'Given a chat whose Claude terminal labelled its session, which holds a goal, its lines naming Claude Code 2.1.346, '
        'and which moved to Codex before Codex\'s terminal labelled one,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.claude,
              createdAt: DateTime.utc(2026, 11, 20, 13),
            );
            await moves.writes('s-1', [
              for (final line in fixtureLines('claude/goal.jsonl'))
                swapped(line, {
                  '{"isSidechain":': '{"version":"2.1.346","isSidechain":',
                }),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 11, 20, 13, 48),
            );
            moves.movesTo(AgentKind.codex);
          });

          test(
            'when its goal is read, '
            'then it is Claude\'s, with what Claude\'s goal takes.',
            () async {
              final goal = (await moves.service.goals(moves.chat.id!)).goal;

              expect(
                [goal?.objective, goal?.actions],
                [
                  'you have run the Bash command `sleep 20` three separate '
                      'times, one call after another, then replied with the '
                      'word done',
                  [GoalAction.clear],
                ],
              );
            },
          );

          test(
            'when what its agent last ran with is read, '
            'then it names nothing, as Codex labelled no session yet, and Claude\'s model is Claude\'s alone.',
            () async {
              final launch = await moves.service.launchIn(moves.chat.id!);

              expect(
                [launch.model, launch.effort, launch.permissionMode],
                [null, null, null],
              );
            },
          );

          test(
            'when the version its agent last ran on is read, '
            'then it is none, as Codex labelled no session yet, and Claude Code\'s is Claude\'s alone.',
            () async {
              final version = await moves.service.versionIn(moves.chat.id!);

              expect(version, isNull);
            },
          );

          group('when when its history expires is read,', () {
            late DateTime? expires;
            late DateTime written;

            setUpAll(() async {
              final home = await Directory.systemTemp.createTemp('home.');
              addTearDown(() => home.delete(recursive: true));
              final history = HistoryExpiry(
                transcripts: moves.service,
                chatOf: (id) => id == moves.chat.id ? moves.chat : null,
                home: home.path,
              );
              addTearDown(history.close);
              await history.start();
              expires = await history.of(moves.chat.id!);
              written = (await File(
                moves.pathOf('s-1'),
              ).stat()).modified.toUtc();
            });

            test(
              'then it is when Claude deletes its transcript, its default 30 days after it was last written.',
              () {
                expect(
                  expires?.millisecondsSinceEpoch,
                  written.add(const Duration(days: 30)).millisecondsSinceEpoch,
                );
              },
            );
          });
        },
      );

      group(
        'Given a chat whose Codex terminal labelled its session, which names Codex 0.130.0 and gpt-6-luna, '
        'and Claude\'s terminal its own after it, '
        'and which moved back to Codex before Codex\'s terminal labelled again,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.codex,
              createdAt: DateTime.utc(2026, 12, 7, 22),
            );
            await moves.writes('c-1', [
              for (final line in fixtureLines('codex/patches.jsonl'))
                swapped(line, {
                  '"type":"session_meta"}':
                      '"type":"session_meta","payload":{"cli_version":"0.130.0"}}',
                }),
            ]);
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 7, 22, 40),
            );
            moves.movesTo(AgentKind.claude);
            await moves.writes('s-1', fixtureLines('claude/first_turn.jsonl'));
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 8, 9),
            );
            moves.movesTo(AgentKind.codex);
          });

          test(
            'when what its agent last ran with is read, '
            'then it is gpt-6-luna, as Codex\'s session names it.',
            () async {
              final launch = await moves.service.launchIn(moves.chat.id!);

              expect(launch.model, 'gpt-6-luna');
            },
          );

          test(
            'when the version its agent last ran on is read, '
            'then it is Codex 0.130.0, as Codex\'s session names it.',
            () async {
              final version = await moves.service.versionIn(moves.chat.id!);

              expect(version?.version, '0.130.0');
            },
          );
        },
      );

      group(
        'Given a chat whose Claude terminal labelled its session at 20:00, '
        'and Codex\'s terminal its own after it, whose call `sleep 10; echo waited` runs, '
        'and a launch at 21:10 that took the chat back to Claude\'s session from its end, which failed before Claude ran there,',
        () {
          late AgentMoves moves;
          late int end;

          setUpAll(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.claude,
              createdAt: DateTime.utc(2026, 11, 10, 19),
            );
            await moves.writes('s-1', fixtureLines('claude/first_turn.jsonl'));
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 11, 10, 20),
            );
            moves.movesTo(AgentKind.codex);
            await moves.writes(
              'c-1',
              fixtureLines('codex/background_commands.jsonl').take(40).toList(),
            );
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 11, 10, 21, 6),
            );
            end = await File(moves.pathOf('s-1')).length();
            await moves.service.goesOn(
              moves.chat.id!,
              's-1',
              from: end,
              at: DateTime.utc(2026, 11, 10, 21, 10),
            );
          });

          test(
            'when its newest page is read, '
            'then Codex\'s command still runs, Codex\'s turn the chat\'s newest.',
            () async {
              final page = await moves.service.page(moves.chat.id!);

              expect(
                [
                  for (final item in page.items)
                    if (item.toolSummary == 'sleep 10; echo waited')
                      item.running,
                ],
                [true],
              );
            },
          );

          group(
            'when the launch is tried again at 21:20, and Claude labels its session as it resumes it then,',
            () {
              late ChatTranscript claude;

              setUpAll(() async {
                await moves.service.goesOn(
                  moves.chat.id!,
                  's-1',
                  from: end,
                  at: DateTime.utc(2026, 11, 10, 21, 20),
                );
                moves.movesTo(AgentKind.claude);
                await moves.labels(
                  AgentKind.claude,
                  's-1',
                  source: 'resume',
                  at: DateTime.utc(2026, 11, 10, 21, 20, 1),
                );
                claude = (await moves.service.transcriptsOf(
                  moves.chat.id!,
                )).singleWhere((row) => row.sessionId == 's-1');
              });

              test(
                'then its session goes on from its end at 21:20, the try Claude ran in.',
                () {
                  expect(
                    [
                      for (final part in claude.shownParts)
                        (part.from, part.at),
                    ],
                    [
                      (0, DateTime.utc(2026, 11, 10, 20)),
                      (end, DateTime.utc(2026, 11, 10, 21, 20)),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group('Given a working chat of Claude\'s, and the calls down,', () {
        late CallWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          await world.stop();
        });

        group(
          'when a session Codex wrote, holding your prompt "Check the parser.", Codex\'s reply "The parser is fine." and its turn\'s end, is labelled on it as resumed, as a chat that moved from Codex holds it, '
          'and the calls start again,',
          () {
            late List<Call> made;

            setUpAll(() async {
              final at = DateTime.now().toUtc();
              final end = at.add(const Duration(seconds: 2));
              await world.transcriptOf(
                agent,
                writtenBy: AgentKind.codex,
                source: 'resume',
                holding: [
                  codexPrompt('owner-task', 'Check the parser.', at),
                  codexReply(
                    'owner-answer',
                    'The parser is fine.',
                    at.add(const Duration(seconds: 1)),
                  ),
                  codexTurnEnd(end),
                ],
              );
              await rowRead(
                world.chats.list,
                agent.chatId,
                (row) => row.lastTurnEndedAt == end,
              );
              await world.restart();
              made = await world.made();
            });

            test('then its row\'s latest message is Codex\'s reply.', () {
              expect(
                world.chats.list.rowOf(agent.chatId)?.latestMessage,
                'The parser is fine.',
              );
            });

            test(
              'then one finished call is made for its chat, as the turn was yours.',
              () {
                expect(
                  [for (final call in made) (call.type, call.chatId)],
                  [(CallType.finished, agent.chatId)],
                );
              },
            );
          },
        );
      });

      group(
        'Given a chat whose Antigravity terminal labelled its session, '
        'and Grok\'s terminal its own after it, each of a turn that wrote a file,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await AgentMoves.start(
              sessionBuilder,
              agent: AgentKind.antigravity,
              createdAt: DateTime.utc(2026, 12, 2, 21),
            );
            await moves.writes('a-1', fixtureLines('antigravity/files.jsonl'));
            await moves.labels(
              AgentKind.antigravity,
              'a-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 2, 21, 37),
            );
            moves.movesTo(AgentKind.grok);
            await moves.writes('g-1', fixtureLines('grok/files.jsonl'));
            await moves.labels(
              AgentKind.grok,
              'g-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 8, 8, 31),
            );
          });

          test(
            'when its newest page is read, '
            'then it holds Antigravity\'s turn and Grok\'s after it, each as its agent wrote it.',
            () async {
              final page = await moves.service.page(moves.chat.id!);

              expect(_messagesOf(page.items), [
                // Antigravity's.
                (ChatItemKind.userText, '2026-12-02T21:37:46.000Z'),
                (ChatItemKind.assistantText, '2026-12-02T21:37:54.000Z'),
                // Grok's.
                (ChatItemKind.userText, '2026-12-08T08:31:37.649Z'),
                (ChatItemKind.assistantText, '2026-12-08T08:31:48.158Z'),
              ]);
            },
          );

          test(
            'when its work is read, '
            'then it holds the file each agent\'s tools wrote.',
            () async {
              final work = await moves.service.work(moves.chat.id!);

              expect(work.wrote.keys, [
                // Antigravity's, by its write_file.
                endsWith('/files-agy/notes.txt'),
                // Grok's, by its editToolCall.
                endsWith('/s387probe/work/notes.txt'),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  group(
    'Given Claude\'s transcript, then Codex\'s, each naming its agent,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final folder = await scratchFolder();
        await writeLines(
          '${folder.path}/s-1.jsonl',
          fixtureLines('claude/first_turn.jsonl'),
        );
        await writeLines(
          '${folder.path}/c-1.jsonl',
          fixtureLines('codex/patches.jsonl'),
        );
        files = [
          TranscriptFile(
            key: 's-1',
            path: '${folder.path}/s-1.jsonl',
            agent: AgentKind.claude,
          ),
          TranscriptFile(
            key: 'c-1',
            path: '${folder.path}/c-1.jsonl',
            agent: AgentKind.codex,
          ),
        ];
      });

      group(
        'when they\'re summarized from their end, each by its agent\'s adapter,',
        () {
          late TranscriptSummary summary;

          setUpAll(() async {
            summary = await summarize(
              files,
              adapterFor(AgentKind.claude),
              adapterOf: eachOnce(adapterFor),
            );
          });

          test('then their latest message is Codex\'s last reply.', () {
            expect(
              summary.latestMessage?.text,
              'Created `/tmp/hc.PQIOIA/outside.txt` with the line `one`.',
            );
          });

          test('then their newest turn ended as Codex\'s last did.', () {
            expect(
              summary.lastTurnEndedAt?.toIso8601String(),
              '2026-12-07T22:40:26.737Z',
            );
          });
        },
      );

      test(
        'when whether Claude\'s turn was yours is read back, as for a chat now on Codex, each by its agent\'s adapter, '
        'then it was.',
        () async {
          final yours = await yourTurnEndingAt(
            files,
            adapterFor(AgentKind.codex),
            // Just after Claude's turn ended.
            DateTime.utc(2026, 11, 30, 15, 8, 20),
            adapterOf: eachOnce(adapterFor),
          );

          expect(yours, isTrue);
        },
      );
    },
  );
}

/// The messages among [items], yours and the agents' replies, each by its
/// kind and its time.
List<(ChatItemKind, String)> _messagesOf(List<ChatItem> items) => [
  for (final item in items)
    if (item.kind case ChatItemKind.userText || ChatItemKind.assistantText)
      (item.kind, item.at.toIso8601String()),
];

/// A chat's threads' spans, as the thread service keeps them (mechanics
/// only).
final class _Spans implements ThreadIndex {
  _Spans(this.spans, {this.tagged = const {}});

  final List<ThreadSpan> spans;

  /// Each thread's row, by the number a message of yours is tagged with.
  final Map<int, int> tagged;

  @override
  TaggedThread? taggedOf(int chatId, int number) => switch (tagged[number]) {
    final id? => (id: id, words: null),
    null => null,
  };

  @override
  List<ThreadSpan> spansOf(int chatId) => [
    for (final span in spans)
      if (span.chatId == chatId) span,
  ];

  @override
  Future<void> readOn(int chatId) async {}

  @override
  Future<void>? catchingUp(int chatId) => null;

  @override
  void transcriptMoved(
    int chatId, {
    required String from,
    required String to,
  }) {}
}
