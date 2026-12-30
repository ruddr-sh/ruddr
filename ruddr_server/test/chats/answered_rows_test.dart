import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';
import 'support/resume_world.dart' show claudeApiError;

/// A chat's row says when its agent last answered you (S82; the owner,
/// 2026-11-11: "an answer from a question of mine is [a dot]"): the end of
/// the latest turn a message of yours started, or took while it worked,
/// with the agent's words after it, or a note or an answer of yours began, ending
/// with words to you (S941), or the end of a job left in such a turn, read from
/// the transcript; another agent's mail's turn, another job's or another watch
/// line's never sets it, and a message still unanswered leaves it.
void main() {
  withServerpod('When a chat answered you', (sessionBuilder, _) {
    /// A chat of [kind] in [world] whose transcript, a scratch file of
    /// [lines], the rail follows, its row read up to the turn end at
    /// [readTo]; with none, the caller waits for what its row reads.
    /// Returns the agent and the transcript.
    Future<(AgentView, String)> chatIn(
      CompactionWorld world,
      List<String> lines, {
      required DateTime? readTo,
      AgentKind kind = AgentKind.claude,
    }) async {
      final agent = await world.launch(kind: kind);
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, path);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == readTo,
      );
      return (agent, path);
    }

    /// [lines] appended to [path], then [world]'s row of [chatId] once it
    /// tells the turn end at [end].
    Future<ChatListRow> rowAfter(
      CompactionWorld world,
      int chatId,
      String path,
      List<String> lines, {
      required DateTime end,
    }) async {
      await appendLines(path, lines);
      await rowRead(world.list, chatId, (row) => row.lastTurnEndedAt == end);
      return world.rowOf(chatId);
    }

    /// The lines of S294's probe (test/contract/kits/README.md), written
    /// up to [end], and those that carry no time.
    List<String> pastedWatchesThrough(DateTime end) => [
      for (final line in fixtureLines('claude/pasted_watches.jsonl'))
        if (!entryTime(jsonObject(line)?['timestamp']).isAfter(end)) line,
    ];

    group(
      'Given a live Claude chat whose only turn, ended at 09:00:06, was another agent\'s mail\'s, with its reply,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(world, [
            claudePrompt(
              'mail-1',
              '<hc from="t7 review">Tests pass on main.</hc>',
              DateTime.utc(2026, 11, 12, 9),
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

        test('when its row is read, then it has no answeredAt.', () {
          expect(world.rowOf(agent.chatId).answeredAt, isNull);
        });

        test(
          'when your message comes, the agent replies, and its turn ends at 10:00:06, '
          'then its row says it answered you at 10:00:06.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudePrompt(
                  'p1',
                  'Is the parser done?',
                  DateTime.utc(2026, 11, 12, 10),
                ),
                claudeReply(
                  'r2',
                  'Yes, merged.',
                  DateTime.utc(2026, 11, 12, 10, 0, 5),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 0, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 0, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );

        test(
          'when your message comes, you interrupt it before any reply, another agent\'s mail comes, the agent replies to it, and its turn ends at 10:05, '
          'then its row has no answeredAt.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudePrompt(
                  'p1',
                  'Explain the parser.',
                  DateTime.utc(2026, 11, 12, 10),
                ),
                claudeInterrupt('i1', DateTime.utc(2026, 11, 12, 10, 1)),
                claudePrompt(
                  'mail-2',
                  '<hc from="t7 review">The lexer tests passed.</hc>',
                  DateTime.utc(2026, 11, 12, 10, 4),
                ),
                claudeReply(
                  'r2',
                  'Thanks, reviewer.',
                  DateTime.utc(2026, 11, 12, 10, 4, 30),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 5)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 5),
            );

            expect(row.answeredAt, isNull);
          },
        );
      },
    );

    /// The lines of a Claude turn of yours that the agent answered, ended
    /// at [end]: your message six seconds before it, the reply one second
    /// before.
    List<String> claudeAnswered({required DateTime end}) => [
      claudePrompt(
        'p1',
        'Is the parser done?',
        end.subtract(const Duration(seconds: 6)),
      ),
      claudeReply(
        'r1',
        'Yes, merged.',
        end.subtract(const Duration(seconds: 1)),
        tokens: 40000,
      ),
      claudeTurnEnd('e1', end),
    ];

    group(
      'Given a live Claude chat that answered you in a turn ended at 10:00:06,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(
            world,
            claudeAnswered(end: DateTime.utc(2026, 11, 12, 10, 0, 6)),
            readTo: DateTime.utc(2026, 11, 12, 10, 0, 6),
          );
        });

        test(
          'when another agent\'s mail comes, the agent replies, and its turn ends at 10:10:06, '
          'then its row still says it answered you at 10:00:06.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudePrompt(
                  'mail-1',
                  '<hc from="t7 review">Tests pass on main.</hc>',
                  DateTime.utc(2026, 11, 12, 10, 10),
                ),
                claudeReply(
                  'r2',
                  'Good, merging.',
                  DateTime.utc(2026, 11, 12, 10, 10, 5),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 10, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );

        test(
          'when a job\'s notice comes, the agent replies, and its turn ends at 10:10:06, '
          'then its row still says it answered you at 10:00:06.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudeTaskNotice(
                  'job-1',
                  'Background command "Run the tests" completed (exit code 0)',
                  DateTime.utc(2026, 11, 12, 10, 10),
                ),
                claudeReply(
                  'r2',
                  'The tests pass.',
                  DateTime.utc(2026, 11, 12, 10, 10, 5),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 10, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );

        test(
          'when your message leaves the tests running, and the turn their end begins ends at 10:20:06 with "The tests pass.", '
          'then its row says it answered you at 10:20:06 (S941).',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudePrompt(
                  'p2',
                  'Run the tests.',
                  DateTime.utc(2026, 11, 12, 10, 10),
                ),
                claudeBackgroundCall(
                  'tests',
                  'dart test',
                  DateTime.utc(2026, 11, 12, 10, 10, 1),
                ),
                claudeTaskStarted(
                  'tests',
                  DateTime.utc(2026, 11, 12, 10, 10, 2),
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 10, 6)),
                claudeTaskNotice(
                  'tests',
                  'The tests completed',
                  DateTime.utc(2026, 11, 12, 10, 20),
                  call: 'toolu_tests',
                ),
                claudeReply(
                  'r3',
                  'The tests pass.',
                  DateTime.utc(2026, 11, 12, 10, 20, 5),
                  tokens: 41000,
                ),
                claudeTurnEnd('e3', DateTime.utc(2026, 11, 12, 10, 20, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 20, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 20, 6));
          },
        );

        test(
          'when the server types in a watch line of your answer, the agent replies, and its turn ends at 10:10:06, '
          'then its row says it answered you at 10:10:06 (S941).',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudePrompt(
                  'watch-1',
                  typedNote(['shell/p1 answer n2: A']),
                  DateTime.utc(2026, 11, 12, 10, 10),
                ),
                claudeReply(
                  'r2',
                  'Docked it is.',
                  DateTime.utc(2026, 11, 12, 10, 10, 5),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 10, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 10, 6));
          },
        );

        test(
          'when your message comes, and its turn ends at 10:10:06 with no words of the agent\'s, '
          'then its row still says it answered you at 10:00:06.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudePrompt(
                  'p2',
                  'And the lexer?',
                  DateTime.utc(2026, 11, 12, 10, 10),
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 10, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );

        test(
          'when your message comes, Claude\'s request fails as too large, saying "API Error: Request is too large", and its turn ends at 10:10:06, '
          'then its row still says it answered you at 10:00:06.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                claudePrompt(
                  'p2',
                  'And the lexer?',
                  DateTime.utc(2026, 11, 12, 10, 10),
                ),
                claudeApiError(
                  'r2',
                  'API Error: Request is too large',
                  DateTime.utc(2026, 11, 12, 10, 10, 5),
                  error: 'invalid_request',
                  apiError: 'prompt_too_long',
                ),
                claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 10, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );

        test(
          'when your message comes, and the agent replies in a turn not yet ended, '
          'then its row still says it answered you at 10:00:06.',
          () async {
            await appendLines(path, [
              claudePrompt(
                'p2',
                'And the lexer?',
                DateTime.utc(2026, 11, 12, 10, 10),
              ),
              claudeReply(
                'r2',
                'Looking at it now.',
                DateTime.utc(2026, 11, 12, 10, 10, 5),
                tokens: 41000,
              ),
            ]);
            await until(
              () =>
                  world.rowOf(agent.chatId).latestMessage ==
                  'Looking at it now.',
            );

            expect(
              world.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 11, 12, 10, 0, 6),
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat working on another agent\'s mail since 11:00, with no answer to you yet,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(world, [
            claudePrompt(
              'mail-1',
              '<hc from="t7 review">Review the lexer.</hc>',
              DateTime.utc(2026, 11, 12, 11),
            ),
            claudeReply(
              'r1',
              'Reviewing.',
              DateTime.utc(2026, 11, 12, 11, 0, 5),
              tokens: 40000,
            ),
          ], readTo: null);
          await until(
            () => world.rowOf(agent.chatId).latestMessage == 'Reviewing.',
          );
        });

        group(
          'when it takes your message mid-turn, replies, and its turn ends at 11:05,',
          () {
            late ChatListRow row;

            setUpAll(() async {
              row = await rowAfter(
                world,
                agent.chatId,
                path,
                [
                  claudeEnqueue(
                    'Check the parser too.',
                    DateTime.utc(2026, 11, 12, 11, 1),
                  ),
                  claudeRemove(
                    'Check the parser too.',
                    DateTime.utc(2026, 11, 12, 11, 2),
                  ),
                  claudeTakenMidTurn(
                    'mid-1',
                    'Check the parser too.',
                    DateTime.utc(2026, 11, 12, 11, 2),
                  ),
                  claudeReply(
                    'r2',
                    'The parser is fine too.',
                    DateTime.utc(2026, 11, 12, 11, 4),
                    tokens: 41000,
                  ),
                  claudeTurnEnd('e1', DateTime.utc(2026, 11, 12, 11, 5)),
                ],
                end: DateTime.utc(2026, 11, 12, 11, 5),
              );
            });

            test('then its row says it answered you at 11:05.', () {
              expect(row.answeredAt, DateTime.utc(2026, 11, 12, 11, 5));
            });
          },
        );
      },
    );

    group(
      'Given a live Codex chat whose only turn, ended at 09:00:06, was another agent\'s mail\'s, with its reply,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(
            world,
            [
              codexPrompt(
                'mail-1',
                '<hc from="t7 review">Tests pass on main.</hc>',
                DateTime.utc(2026, 11, 12, 9),
              ),
              codexReply(
                'r1',
                'Good, merging.',
                DateTime.utc(2026, 11, 12, 9, 0, 5),
              ),
              codexTurnEnd(DateTime.utc(2026, 11, 12, 9, 0, 6)),
            ],
            readTo: DateTime.utc(2026, 11, 12, 9, 0, 6),
            kind: AgentKind.codex,
          );
        });

        test(
          'when your message comes, Codex replies, and its turn ends at 10:00:06, '
          'then its row says it answered you at 10:00:06.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                codexPrompt(
                  'p1',
                  'Is the parser done?',
                  DateTime.utc(2026, 11, 12, 10),
                ),
                codexReply(
                  'r2',
                  'Yes, merged.',
                  DateTime.utc(2026, 11, 12, 10, 0, 5),
                ),
                codexTurnEnd(DateTime.utc(2026, 11, 12, 10, 0, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 0, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );
      },
    );

    group(
      'Given a live Codex chat that answered you in a turn ended at 10:00:06,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(
            world,
            [
              codexPrompt(
                'p1',
                'Is the parser done?',
                DateTime.utc(2026, 11, 12, 10),
              ),
              codexReply(
                'r1',
                'Yes, merged.',
                DateTime.utc(2026, 11, 12, 10, 0, 5),
              ),
              codexTurnEnd(DateTime.utc(2026, 11, 12, 10, 0, 6)),
            ],
            readTo: DateTime.utc(2026, 11, 12, 10, 0, 6),
            kind: AgentKind.codex,
          );
        });

        test(
          'when another agent\'s mail comes, Codex replies, and its turn ends at 10:10:06, '
          'then its row still says it answered you at 10:00:06.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              [
                codexPrompt(
                  'mail-1',
                  '<hc from="t7 review">Tests pass on main.</hc>',
                  DateTime.utc(2026, 11, 12, 10, 10),
                ),
                codexReply(
                  'r2',
                  'Good, merging.',
                  DateTime.utc(2026, 11, 12, 10, 10, 5),
                ),
                codexTurnEnd(DateTime.utc(2026, 11, 12, 10, 10, 6)),
              ],
              end: DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose turn is L233\'s probe\'s, its reply left out and its turn ended at 22:44:31,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            [
              for (final line in fixtureLines('claude/progress_notes.jsonl'))
                if (!line.contains('"stop_reason":"end_turn"')) line,
              claudeTurnEnd('end', DateTime.utc(2026, 11, 26, 22, 44, 31)),
            ],
            readTo: DateTime.utc(2026, 11, 26, 22, 44, 31),
          );
        });

        test(
          'when its row is read, '
          'then it has no answeredAt and its latest line is your prompt, never its progress note.',
          () {
            final row = world.rowOf(agent.chatId);

            expect(
              (row.answeredAt, row.latestMessage),
              (
                null,
                'First write one short sentence saying you will count the '
                    'lines of words.txt. Then run `wc -l words.txt` with your '
                    'Bash tool. Then reply with the count in one short sentence.',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose turn is L233\'s whole probe\'s, ended at 22:44:31,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            [
              ...fixtureLines('claude/progress_notes.jsonl'),
              claudeTurnEnd('end', DateTime.utc(2026, 11, 26, 22, 44, 31)),
            ],
            readTo: DateTime.utc(2026, 11, 26, 22, 44, 31),
          );
        });

        test(
          'when its row is read, '
          'then it answered you at 22:44:31 and its latest line is its reply.',
          () {
            final row = world.rowOf(agent.chatId);

            expect(
              (row.answeredAt, row.latestMessage),
              (
                DateTime.utc(2026, 11, 26, 22, 44, 31),
                'words.txt has 3 lines.',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose transcript is S294\'s probe\'s up to its reply to the server\'s watch of one line, which Claude kept as typed, ended at 21:39:41.368, after your message\'s turn ended at 21:39:35.782,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            pastedWatchesThrough(DateTime.utc(2026, 12, 1, 21, 39, 41, 368)),
            readTo: DateTime.utc(2026, 12, 1, 21, 39, 41, 368),
          );
        });

        test(
          'when its row is read, '
          'then it answered you at 21:39:35.782 alone: the watch\'s turn is Ruddr\'s, as before Claude marked pastes.',
          () {
            expect(
              world.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 12, 1, 21, 39, 35, 782),
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose transcript is S294\'s probe\'s up to its reply to the server\'s watch of two lines, which Claude marked as a paste, ended at 21:39:47.022, after your message\'s turn ended at 21:39:35.782,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            pastedWatchesThrough(DateTime.utc(2026, 12, 1, 21, 39, 47, 22)),
            readTo: DateTime.utc(2026, 12, 1, 21, 39, 47, 22),
          );
        });

        test(
          'when its row is read, '
          'then it answered you at 21:39:35.782 alone: the pasted watch\'s turn is Ruddr\'s.',
          () {
            expect(
              world.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 12, 1, 21, 39, 35, 782),
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose transcript is S294\'s probe\'s up to its reply to your words of five lines, which Claude marked as a paste, ended at 21:39:53.108,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            pastedWatchesThrough(DateTime.utc(2026, 12, 1, 21, 39, 53, 108)),
            readTo: DateTime.utc(2026, 12, 1, 21, 39, 53, 108),
          );
        });

        test(
          'when its row is read, '
          'then it answered you at 21:39:53.108: your pasted words started your turn.',
          () {
            expect(
              world.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 12, 1, 21, 39, 53, 108),
            );
          },
        );
      },
    );

    group(
      'Given a live Claude chat whose transcript is S294\'s whole probe\'s: your story\'s turn ended at 21:40:03.581, and the server\'s watch of two lines, queued as a paste while it wrote and taken at that end, had its reply in a turn ended at 21:40:04.609,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            fixtureLines('claude/pasted_watches.jsonl'),
            readTo: DateTime.utc(2026, 12, 1, 21, 40, 4, 609),
          );
        });

        test(
          'when its row is read, '
          'then it answered you at 21:40:03.581 alone: the queued watch\'s turn is Ruddr\'s.',
          () {
            expect(
              world.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 12, 1, 21, 40, 3, 581),
            );
          },
        );
      },
    );

    group(
      'Given a live Codex chat whose turn is L220\'s probe\'s, ended at 17:45:46.482 with its progress notes and its final answer left out,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            [
              for (final line in fixtureLines('codex/progress_notes.jsonl'))
                if (!line.contains('"phase":"final_answer"')) line,
            ],
            readTo: DateTime.utc(2026, 11, 25, 17, 45, 46, 482),
            kind: AgentKind.codex,
          );
        });

        test(
          'when its row is read, '
          'then it has no answeredAt and its latest line is your prompt.',
          () {
            final row = world.rowOf(agent.chatId);

            expect(
              (row.answeredAt, row.latestMessage),
              (
                null,
                'Before each step, write one short sentence saying what you '
                    'will do next. Step 1: call the probe server\'s echo tool with '
                    'the text hello. Step 2: create a file named notes.txt holding '
                    'the line one line, by applying a patch. Step 3: run ls. Then '
                    'reply with how many files the folder holds.',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a live Codex chat whose turn is L220\'s whole probe\'s, ended at 17:45:46.482,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            world,
            fixtureLines('codex/progress_notes.jsonl'),
            readTo: DateTime.utc(2026, 11, 25, 17, 45, 46, 482),
            kind: AgentKind.codex,
          );
        });

        test(
          'when its row is read, '
          'then it answered you at 17:45:46.482 and its latest line is its final answer.',
          () {
            final row = world.rowOf(agent.chatId);

            expect(
              (row.answeredAt, row.latestMessage),
              (
                DateTime.utc(2026, 11, 25, 17, 45, 46, 482),
                'The folder holds **1 file**.',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat that answered you at 10:00:06 and took another agent\'s mail after, in a turn ended at 10:10:06,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(before, [
            ...claudeAnswered(end: DateTime.utc(2026, 11, 12, 10, 0, 6)),
            claudePrompt(
              'mail-1',
              '<hc from="t7 review">Tests pass on main.</hc>',
              DateTime.utc(2026, 11, 12, 10, 10),
            ),
            claudeReply(
              'r2',
              'Good, merging.',
              DateTime.utc(2026, 11, 12, 10, 10, 5),
              tokens: 41000,
            ),
            claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 10, 6)),
          ], readTo: DateTime.utc(2026, 11, 12, 10, 10, 6));
          await before.close();
        });

        test(
          'when the server starts again, '
          'then its row says it answered you at 10:00:06.',
          () async {
            final after = await CompactionWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await rowRead(
              after.list,
              agent.chatId,
              (row) =>
                  row.lastTurnEndedAt == DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(
              after.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 11, 12, 10, 0, 6),
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat that answered you at 10:00:06 and took another agent\'s mail after, in a turn ended at 10:10:06,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(
            before,
            [
              codexPrompt(
                'p1',
                'Is the parser done?',
                DateTime.utc(2026, 11, 12, 10),
              ),
              codexReply(
                'r1',
                'Yes, merged.',
                DateTime.utc(2026, 11, 12, 10, 0, 5),
              ),
              codexTurnEnd(DateTime.utc(2026, 11, 12, 10, 0, 6)),
              codexPrompt(
                'mail-1',
                '<hc from="t7 review">Tests pass on main.</hc>',
                DateTime.utc(2026, 11, 12, 10, 10),
              ),
              codexReply(
                'r2',
                'Good, merging.',
                DateTime.utc(2026, 11, 12, 10, 10, 5),
              ),
              codexTurnEnd(DateTime.utc(2026, 11, 12, 10, 10, 6)),
            ],
            readTo: DateTime.utc(2026, 11, 12, 10, 10, 6),
            kind: AgentKind.codex,
          );
          await before.close();
        });

        test(
          'when the server starts again, '
          'then its row says it answered you at 10:00:06.',
          () async {
            final after = await CompactionWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await rowRead(
              after.list,
              agent.chatId,
              (row) =>
                  row.lastTurnEndedAt == DateTime.utc(2026, 11, 12, 10, 10, 6),
            );

            expect(
              after.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 11, 12, 10, 0, 6),
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose turn of yours from 12:00 holds over 4 MiB of work and the agent\'s reply, not yet ended, as the server starts again,',
      () {
        late CompactionWorld after;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          final before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(before, [
            claudePrompt(
              'p1',
              'Is the parser done?',
              DateTime.utc(2026, 11, 12, 12),
            ),
            for (var call = 0; call < 70; call++)
              ...claudeWork(
                'toolu_$call',
                DateTime.utc(2026, 11, 12, 12, 0, 1),
                size: 64 * 1024,
              ),
            claudeReply(
              'r1',
              'Yes, merging it now.',
              DateTime.utc(2026, 11, 12, 12, 0, 5),
              tokens: 40000,
            ),
          ], readTo: null);
          await until(
            () =>
                before.rowOf(agent.chatId).latestMessage ==
                'Yes, merging it now.',
          );
          await before.close();
          after = await CompactionWorld.start(
            sessionBuilder,
            core: before.core,
            terminals: before.terminals,
          );
          // Its row read, the turn's lines before the restart with it.
          await until(
            () =>
                after.list.rowOf(agent.chatId)?.latestMessage ==
                'Yes, merging it now.',
          );
        });

        group('when its turn ends at 12:01,', () {
          late ChatListRow row;

          setUpAll(() async {
            row = await rowAfter(
              after,
              agent.chatId,
              path,
              [claudeTurnEnd('e1', DateTime.utc(2026, 11, 12, 12, 1))],
              end: DateTime.utc(2026, 11, 12, 12, 1),
            );
          });

          test('then its row says it answered you at 12:01.', () {
            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 12, 1));
          });
        });
      },
    );

    group(
      'Given a Claude chat that answered you at 10:02, after over 4 MiB of work in that turn, as the server ran,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(before, [
            claudePrompt(
              'p1',
              'Explain the parser.',
              DateTime.utc(2026, 11, 12, 10),
            ),
            for (var call = 0; call < 70; call++)
              ...claudeWork(
                'toolu_$call',
                DateTime.utc(2026, 11, 12, 10, 0, 30),
                size: 64 * 1024,
              ),
            claudeReply(
              'r1',
              'The parser is recursive descent.',
              DateTime.utc(2026, 11, 12, 10, 1),
              tokens: 40000,
            ),
            claudeTurnEnd('e1', DateTime.utc(2026, 11, 12, 10, 2)),
          ], readTo: DateTime.utc(2026, 11, 12, 10, 2));
          await before.close();
        });

        test(
          'when the server starts again, '
          'then its row says it answered you at 10:02.',
          () async {
            final after = await CompactionWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await rowRead(
              after.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == DateTime.utc(2026, 11, 12, 10, 2),
            );

            expect(
              after.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 11, 12, 10, 2),
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat that answered you at 10:02, then worked over 4 MiB on another agent\'s mail in a turn ended at 10:30, as the server ran,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await chatIn(before, [
            ...claudeAnswered(end: DateTime.utc(2026, 11, 12, 10, 2)),
            claudePrompt(
              'mail-1',
              '<hc from="t7 review">Run the whole suite.</hc>',
              DateTime.utc(2026, 11, 12, 10, 3),
            ),
            for (var call = 0; call < 70; call++)
              ...claudeWork(
                'toolu_$call',
                DateTime.utc(2026, 11, 12, 10, 10),
                size: 64 * 1024,
              ),
            claudeReply(
              'r2',
              'The suite passes.',
              DateTime.utc(2026, 11, 12, 10, 29),
              tokens: 41000,
            ),
            claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 30)),
          ], readTo: DateTime.utc(2026, 11, 12, 10, 30));
          await before.close();
        });

        test(
          'when the server starts again, '
          'then its row says it answered you at 10:02.',
          () async {
            final after = await CompactionWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await rowRead(
              after.list,
              agent.chatId,
              (row) =>
                  row.lastTurnEndedAt == DateTime.utc(2026, 11, 12, 10, 30),
            );

            expect(
              after.rowOf(agent.chatId).answeredAt,
              DateTime.utc(2026, 11, 12, 10, 2),
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose server stopped after its only turn, another agent\'s mail\'s, ended at 09:00:06,',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(before, [
            claudePrompt(
              'mail-1',
              '<hc from="t7 review">Tests pass on main.</hc>',
              DateTime.utc(2026, 11, 12, 9),
            ),
            claudeReply(
              'r1',
              'Good, merging.',
              DateTime.utc(2026, 11, 12, 9, 0, 5),
              tokens: 40000,
            ),
            claudeTurnEnd('e1', DateTime.utc(2026, 11, 12, 9, 0, 6)),
          ], readTo: DateTime.utc(2026, 11, 12, 9, 0, 6));
          await before.close();
        });

        /// The server started again on [before]'s core, once its row read
        /// the turn end at [end].
        Future<ChatListRow> startedAgain({required DateTime end}) async {
          final after = await CompactionWorld.start(
            sessionBuilder,
            core: before.core,
            terminals: before.terminals,
          );
          await rowRead(
            after.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == end,
          );
          return after.rowOf(agent.chatId);
        }

        test(
          'when your message\'s turn, answered, ends at 10:00:06 while the server is down, and the server starts again, '
          'then its row says it answered you at 10:00:06.',
          () async {
            await appendLines(
              path,
              claudeAnswered(end: DateTime.utc(2026, 11, 12, 10, 0, 6)),
            );
            final row = await startedAgain(
              end: DateTime.utc(2026, 11, 12, 10, 0, 6),
            );

            expect(row.answeredAt, DateTime.utc(2026, 11, 12, 10, 0, 6));
          },
        );

        test(
          'when your message, your interrupt of it, another agent\'s mail and the reply to it, its turn ended at 10:05, come while the server is down, and the server starts again, '
          'then its row has no answeredAt.',
          () async {
            await appendLines(path, [
              claudePrompt(
                'p1',
                'Explain the parser.',
                DateTime.utc(2026, 11, 12, 10),
              ),
              claudeInterrupt('i1', DateTime.utc(2026, 11, 12, 10, 1)),
              claudePrompt(
                'mail-2',
                '<hc from="t7 review">The lexer tests passed.</hc>',
                DateTime.utc(2026, 11, 12, 10, 4),
              ),
              claudeReply(
                'r2',
                'Thanks, reviewer.',
                DateTime.utc(2026, 11, 12, 10, 4, 30),
                tokens: 41000,
              ),
              claudeTurnEnd('e2', DateTime.utc(2026, 11, 12, 10, 5)),
            ]);
            final row = await startedAgain(
              end: DateTime.utc(2026, 11, 12, 10, 5),
            );

            expect(row.answeredAt, isNull);
          },
        );
      },
    );

    /// Another agent's mail at 10:04 and Codex's reply to it, then, with
    /// [ended], its turn's end at 10:05.
    List<String> codexMailTurn({required bool ended}) => [
      codexPrompt(
        'mail-1',
        '<hc from="t7 review">The lexer tests passed.</hc>',
        DateTime.utc(2026, 11, 12, 10, 4),
      ),
      codexReply(
        'r1',
        'Thanks, reviewer.',
        DateTime.utc(2026, 11, 12, 10, 4, 30),
      ),
      if (ended) codexTurnEnd(DateTime.utc(2026, 11, 12, 10, 5)),
    ];

    group(
      'Given a live Codex chat whose transcript is the interrupted probe\'s: your message, interrupted before any reply,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(
            world,
            fixtureLines('codex/interrupted.jsonl'),
            readTo: null,
            kind: AgentKind.codex,
          );
          await until(
            () =>
                world.rowOf(agent.chatId).latestMessage ==
                'Explain the alphabet.',
          );
        });

        test(
          'when another agent\'s mail comes, Codex replies, and its turn ends at 10:05, '
          'then its row has no answeredAt.',
          () async {
            final row = await rowAfter(
              world,
              agent.chatId,
              path,
              codexMailTurn(ended: true),
              end: DateTime.utc(2026, 11, 12, 10, 5),
            );

            expect(row.answeredAt, isNull);
          },
        );
      },
    );

    group(
      'Given a Codex chat whose transcript is the interrupted probe\'s, its server stopped,',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(
            before,
            fixtureLines('codex/interrupted.jsonl'),
            readTo: null,
            kind: AgentKind.codex,
          );
          await until(
            () =>
                before.rowOf(agent.chatId).latestMessage ==
                'Explain the alphabet.',
          );
          await before.close();
        });

        test(
          'when another agent\'s mail, Codex\'s reply to it and its turn\'s end at 10:05 come while the server is down, and the server starts again, '
          'then its row has no answeredAt.',
          () async {
            await appendLines(path, codexMailTurn(ended: true));
            final after = await CompactionWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await rowRead(
              after.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == DateTime.utc(2026, 11, 12, 10, 5),
            );

            expect(after.rowOf(agent.chatId).answeredAt, isNull);
          },
        );
      },
    );

    group(
      'Given a Codex chat whose transcript is the interrupted probe\'s, then another agent\'s mail and Codex\'s reply to it, not yet ended, as the server starts again,',
      () {
        late CompactionWorld after;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          final before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await chatIn(
            before,
            [
              ...fixtureLines('codex/interrupted.jsonl'),
              ...codexMailTurn(ended: false),
            ],
            readTo: null,
            kind: AgentKind.codex,
          );
          await until(
            () =>
                before.rowOf(agent.chatId).latestMessage == 'Thanks, reviewer.',
          );
          await before.close();
          after = await CompactionWorld.start(
            sessionBuilder,
            core: before.core,
            terminals: before.terminals,
          );
          // Its row read, the turn's lines before the restart with it.
          await until(
            () =>
                after.list.rowOf(agent.chatId)?.latestMessage ==
                'Thanks, reviewer.',
          );
        });

        test(
          'when its turn ends at 10:05, '
          'then its row has no answeredAt.',
          () async {
            final row = await rowAfter(
              after,
              agent.chatId,
              path,
              [codexTurnEnd(DateTime.utc(2026, 11, 12, 10, 5))],
              end: DateTime.utc(2026, 11, 12, 10, 5),
            );

            expect(row.answeredAt, isNull);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
