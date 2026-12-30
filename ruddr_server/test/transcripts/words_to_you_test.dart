import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart'
    show FoldStep, ThreadFold;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_steps.dart'
    show
        antigravityGoesOn,
        antigravityResult,
        antigravityRuns,
        antigravityTaskTold;
import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCommandEnded,
        claudeCompaction,
        claudeEnqueue,
        claudeInterrupt,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd,
        codexNote,
        codexPrompt,
        codexReply;
import '../chats/support/relaunch_fixtures.dart' show antigravityStep;
import '../chats/support/resume_world.dart'
    show claudeApiError, codexFailedEnd, codexTurnEnd;
import '../grok/support/grok_lines.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/fixtures.dart';

/// The words that end a turn your own words began elsewhere, a note, an answer
/// or a question on the chat's state, are a message to you, and all else in that
/// turn is the agent's own work (S941; quiet.md, *Whose turn it is*): as the
/// chat's tail reads them as they're written, and as its pages read them back,
/// the same for every agent. So are those that end the turn begun by the end of a
/// job left running in such a turn, and none where the agent says `·` alone last.
void main() {
  /// [minute]:[second] past 10:00 on 29 December 2026.
  DateTime at(int minute, [int second = 0]) =>
      DateTime.utc(2026, 12, 29, 10, minute, second);

  const noteOnReview =
      'harbor-review page note n3 on lib/mooring.dart:12 at 74271bd · “Can this be fixed?”';

  /// The words of the agent's in [items], each and whether it's a message to you
  /// (mechanics only).
  List<(String, bool)> wordsIn(Iterable<ChatItem> items) => [
    for (final item in items)
      if (item.kind == ChatItemKind.assistantText)
        (item.text!, item.toYou ?? false),
  ];

  /// Claude's [reply] in a message its API stopped for a call: words on its way
  /// (mechanics only).
  String onItsWay(String reply) {
    final json = jsonDecode(reply) as Map<String, Object?>;
    (json['message']! as Map<String, Object?>)['stop_reason'] = 'tool_use';
    return jsonEncode(json);
  }

  /// A tail on a transcript of [adapter]'s that holds [held], at its end, and
  /// each item it told since as it told it last, by its id (mechanics only).
  Future<({ChatTail tail, String path, Map<String, ChatItem> told})> tailing(
    TranscriptAdapter adapter, {
    List<String> held = const [],
  }) async {
    final path = '${(await scratchFolder()).path}/words.jsonl';
    await writeLines(path, held);
    final tail = ChatTail(
      adapter: adapter,
      key: 'words',
      path: path,
      typedByRuddr: typedThroughHc,
    );
    final told = <String, ChatItem>{};
    final subscription = tail.events.listen((event) {
      if (event case TailItems(:final items)) {
        for (final item in items) {
          told[item.id] = item;
        }
      }
    });
    addTearDown(() async {
      await subscription.cancel();
      await tail.close();
    });
    await tail.ready;
    return (tail: tail, path: path, told: told);
  }

  /// The agent's words as a tail of [adapter]'s leaves them once [lines] are
  /// written (mechanics only).
  Future<List<(String, bool)>> live(
    TranscriptAdapter adapter,
    List<String> lines,
  ) async {
    final (:tail, :path, :told) = await tailing(adapter);
    await appendLines(path, lines);
    await tail.caughtUp();
    return wordsIn(told.values);
  }

  withServerpod(
    'Words to you',
    (sessionBuilder, _) {
      /// A chat of [agent]'s whose one transcript is [lines], its pages of
      /// [minItems] items at least, read back [maxScan] bytes at most, its map kept
      /// in the folder [maps] when given (mechanics only).
      Future<AgentMoves> chatOf(
        AgentKind agent,
        List<String> lines, {
        int minItems = 50,
        int maxScan = 8 * 1024 * 1024,
        String? maps,
      }) async {
        final moves = await AgentMoves.start(
          sessionBuilder,
          agent: agent,
          createdAt: DateTime.utc(2026, 12),
          maps: maps,
          pager: (adapter) => TranscriptPager(
            adapter: adapter,
            window: 512,
            minItems: minItems,
            maxScan: maxScan,
          ),
        );
        await moves.writes('s-1', lines);
        await moves.labels(agent, 's-1', source: 'startup', at: at(0));
        return moves;
      }

      /// The agent's words in the history of [moves]' chat, read back a page at
      /// a time to its start, by its map's pieces where [pieces] (mechanics
      /// only).
      Future<List<(String, bool)>> history(
        AgentMoves moves, {
        bool pieces = false,
      }) async {
        var page = await moves.service.page(moves.chat.id!);
        final items = [...page.items];
        while (page.before != null) {
          page = await moves.service.page(
            moves.chat.id!,
            before: page.before,
            pieces: pieces,
          );
          items.insertAll(0, page.items);
        }
        return wordsIn(items);
      }

      group(
        'Given Claude\'s turn a member\'s mail began, then one your note on a review began, with words on its way, a call, and "Two drafts still have the old wording." at its end,',
        () {
          final lines = [
            claudePrompt('m1', '<hc from="t12 builder">done: S1.</hc>', at(0)),
            claudeReply('r1', 'S1 lands.', at(0, 5), tokens: 3000),
            claudeTurnEnd('e1', at(0, 6)),
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            onItsWay(
              claudeReply('n1', 'I look at it.', at(1, 1), tokens: 3000),
            ),
            claudeCommandCall('c1', 'ruddr note reply', at(1, 2)),
            claudeCommandEnded('c1', 'harbor-review/n4', at(1, 3)),
            claudeReply(
              'r2',
              'Two drafts still have the old wording.',
              at(1, 4),
              tokens: 3000,
            ),
            claudeTurnEnd('e2', at(1, 5)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at the end of your note\'s turn alone are to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('S1 lands.', false),
                ('Two drafts still have the old wording.', true),
              ]);
            },
          );

          test(
            'when it\'s read back, '
            'then the words at the end of your note\'s turn alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines);

              expect(await history(moves), [
                ('S1 lands.', false),
                ('Two drafts still have the old wording.', true),
              ]);
            },
          );

          test(
            'when it\'s read back a few lines at a time, your note on another page than the words that end its turn, '
            'then those words alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines, minItems: 1);

              expect(await history(moves), [
                ('S1 lands.', false),
                ('Two drafts still have the old wording.', true),
              ]);
            },
          );

          test(
            'when it\'s read back by the pieces of its map, '
            'then the words at the end of your note\'s turn alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines, minItems: 1);
              await moves.service.map(moves.chat.id!);

              expect(await history(moves, pieces: true), [
                ('S1 lands.', false),
                ('Two drafts still have the old wording.', true),
              ]);
            },
          );
        },
      );

      group(
        'Given Codex\'s turn your answer on a decision began, with a note on its way and "Both are in; is Friday fine?" at its end, then one a unit\'s step began,',
        () {
          final lines = [
            codexPrompt(
              'w1',
              typedNote([
                'harbor/p1 answer n2: B · ruddr decision settle harbor/p1 B',
              ]),
              at(1),
            ),
            codexNote('n1', 'I put both in.', at(1, 1)),
            codexReply('r1', 'Both are in; is Friday fine?', at(1, 2)),
            codexTurnEnd(at(1, 3)),
            codexPrompt('w2', typedNote(['unit S1 passed']), at(2)),
            codexReply('r2', 'S1 lands.', at(2, 1)),
            codexTurnEnd(at(2, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at the end of your answer\'s turn alone are to you.',
            () async {
              expect(await live(const CodexAdapter(), lines), [
                ('Both are in; is Friday fine?', true),
                ('S1 lands.', false),
              ]);
            },
          );

          test(
            'when it\'s read back, '
            'then the words at the end of your answer\'s turn alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.codex, lines);

              expect(await history(moves), [
                ('Both are in; is Friday fine?', true),
                ('S1 lands.', false),
              ]);
            },
          );
        },
      );

      group(
        'Given Grok\'s turn your question on its state began, with "S24 waits on you." at its end, and one a member\'s mail began right after, the first one\'s end read late, once the second had its words,',
        () {
          final lines = [
            grokUser(
              's-1',
              1,
              typedNote(['S24 question q1 · “What does it wait on?”']),
              at(1),
            ),
            grokReply('s-1', 2, 'S24 waits on you.', at(1, 1)),
            grokUser('s-1', 3, '<hc from="t12 builder">done: S1.</hc>', at(2)),
            grokReply('s-1', 4, 'S1 lands.', at(2, 1)),
            jsonEncode({
              ...jsonDecode(grokTurn('s-1', 1, at(1, 2)))
                  as Map<String, Object?>,
              'before': 1,
            }),
            grokTurn('s-1', 2, at(2, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at the end of your question\'s turn alone are to you.',
            () async {
              expect(await live(const GrokAdapter(), lines), [
                ('S24 waits on you.', true),
                ('S1 lands.', false),
              ]);
            },
          );

          test(
            'when it\'s read back, '
            'then the words at the end of your question\'s turn alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.grok, lines);

              expect(await history(moves), [
                ('S24 waits on you.', true),
                ('S1 lands.', false),
              ]);
            },
          );
        },
      );

      group(
        'Given Antigravity\'s turn your note on a page began, with a command and "The chart is redrawn." at its end, then one a member\'s mail began,',
        () {
          final lines = [
            antigravityStep(
              0,
              'USER_INPUT',
              at(1),
              content: typedNote([
                'tides page note n1 on #chart in #d-week · “Too small.”',
              ]),
            ),
            antigravityRuns(1, 'dart run tool/chart.dart', at(1, 1)),
            antigravityResult(2, at(1, 2)),
            antigravityStep(
              3,
              'PLANNER_RESPONSE',
              at(1, 3),
              model: 'gemini-4-hydrogen-low',
              content: 'The chart is redrawn.',
            ),
            antigravityStep(
              4,
              'USER_INPUT',
              at(2),
              content: '<hc from="t12 builder">done: S1.</hc>',
            ),
            antigravityStep(
              5,
              'PLANNER_RESPONSE',
              at(2, 1),
              model: 'gemini-4-hydrogen-low',
              content: 'S1 lands.',
            ),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at the end of your note\'s turn alone are to you.',
            () async {
              expect(await live(const AntigravityAdapter(), lines), [
                ('The chart is redrawn.', true),
                ('S1 lands.', false),
              ]);
            },
          );

          test(
            'when it\'s read back, '
            'then the words at the end of your note\'s turn alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.antigravity, lines);

              expect(await history(moves), [
                ('The chart is redrawn.', true),
                ('S1 lands.', false),
              ]);
            },
          );
        },
      );

      group(
        'Given Claude\'s turn a watch began that holds your note beside a unit\'s step, with "S1 lands, and the note is in." at its end,',
        () {
          final lines = [
            claudePrompt(
              'w1',
              typedNote(['unit S1 passed', noteOnReview]),
              at(1),
            ),
            claudeReply(
              'r1',
              'S1 lands, and the note is in.',
              at(1, 1),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', at(1, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then those words are to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('S1 lands, and the note is in.', true),
              ]);
            },
          );

          test('when it\'s read back, '
              'then those words are to you.', () async {
            final moves = await chatOf(AgentKind.claude, lines);

            expect(await history(moves), [
              ('S1 lands, and the note is in.', true),
            ]);
          });
        },
      );

      group(
        'Given Claude\'s turn the focus of its own compaction began, which quotes "harbor-review page note n3 on the review", with "I go on with it." at its end,',
        () {
          final lines = [
            claudePrompt(
              'w1',
              typedNote([
                compactedFocus,
                'harbor-review page note n3 on the review waits.',
              ]),
              at(1),
            ),
            claudeReply('r1', 'I go on with it.', at(1, 1), tokens: 3000),
            claudeTurnEnd('e1', at(1, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then those words are the agent\'s own.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('I go on with it.', false),
              ]);
            },
          );

          test('when it\'s read back, '
              'then those words are the agent\'s own.', () async {
            final moves = await chatOf(AgentKind.claude, lines);

            expect(await history(moves), [('I go on with it.', false)]);
          });
        },
      );

      group(
        'Given Claude\'s turn a member\'s mail began, your note taken into it as it worked, with "Both are in." at its end,',
        () {
          final note = typedNote([noteOnReview]);
          final lines = [
            claudePrompt('m1', '<hc from="t12 builder">done: S1.</hc>', at(1)),
            claudeCommandCall('c1', 'git log -1', at(1, 1)),
            claudeEnqueue(note, at(1, 2)),
            claudeCommandEnded('c1', '74271bd', at(1, 3)),
            claudeRemove(note, at(1, 4)),
            claudeTakenMidTurn('w1', note, at(1, 4)),
            claudeReply('r1', 'Both are in.', at(1, 5), tokens: 3000),
            claudeTurnEnd('e1', at(1, 6)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then those words are to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('Both are in.', true),
              ]);
            },
          );

          test('when it\'s read back, '
              'then those words are to you.', () async {
            final moves = await chatOf(AgentKind.claude, lines);

            expect(await history(moves), [('Both are in.', true)]);
          });
        },
      );

      group(
        'Given Claude\'s turn your note began, with "The draft is in." in it, cut short by its usage limit at 10:02, and gone on with by Ruddr\'s resume at 12:00, with "The wording is fixed." at its end,',
        () {
          final lines = [
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeCommandCall('c1', 'git log -1', at(1, 1)),
            claudeCommandEnded('c1', '74271bd', at(1, 2)),
            claudeReply('r0', 'The draft is in.', at(1, 3), tokens: 3000),
            claudeApiError(
              'limit',
              "You've hit your limit · resets 12pm",
              at(2),
              error: 'rate_limit',
              apiError: 'usage_limit_reached',
              resetsAt: at(120),
            ),
            claudePrompt('u1', resumeNote, at(120)),
            claudeReply(
              'r1',
              'The wording is fixed.',
              at(120, 5),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', at(120, 6)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at its end alone are to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('The draft is in.', false),
                ("You've hit your limit · resets 12pm", false),
                ('The wording is fixed.', true),
              ]);
            },
          );

          test(
            'when it\'s read back, '
            'then the words at its end alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines);

              expect(await history(moves), [
                ('The draft is in.', false),
                ("You've hit your limit · resets 12pm", false),
                ('The wording is fixed.', true),
              ]);
            },
          );
        },
      );

      group(
        'Given Codex\'s turn your note began, with "The draft is in." in it, ended by its usage limit at 10:02, and gone on with by Ruddr\'s resume at 12:00, with "The wording is fixed." at its end,',
        () {
          final lines = [
            codexPrompt('w1', typedNote([noteOnReview]), at(1)),
            codexReply('r1', 'The draft is in.', at(1, 1)),
            codexFailedEnd(at(2), 'usage_limit_exceeded'),
            codexPrompt('u1', resumeNote, at(120)),
            codexReply('r2', 'The wording is fixed.', at(120, 5)),
            codexTurnEnd(at(120, 6)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at its end alone are to you.',
            () async {
              expect(await live(const CodexAdapter(), lines), [
                ('The draft is in.', false),
                ('The wording is fixed.', true),
              ]);
            },
          );

          test('when it\'s read back, '
              'then the words at its end alone are to you.', () async {
            final moves = await chatOf(AgentKind.codex, lines);

            expect(await history(moves), [
              ('The draft is in.', false),
              ('The wording is fixed.', true),
            ]);
          });
        },
      );

      group(
        'Given Claude\'s turn your note began, stopped at its call by your pause, then one a member\'s mail began, with "S1 lands." at its end,',
        () {
          final lines = [
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            onItsWay(
              claudeReply('n1', 'I look at it.', at(1, 1), tokens: 3000),
            ),
            claudeCommandCall('c1', 'git log -1', at(1, 2)),
            claudeInterrupt('i1', at(1, 3)),
            claudePrompt('m1', '<hc from="t12 builder">done: S1.</hc>', at(2)),
            claudeReply('r1', 'S1 lands.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e1', at(2, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then none of its words is to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('S1 lands.', false),
              ]);
            },
          );

          test('when it\'s read back, '
              'then none of its words is to you.', () async {
            final moves = await chatOf(AgentKind.claude, lines);

            expect(await history(moves), [('S1 lands.', false)]);
          });
        },
      );

      group(
        'Given Claude\'s turn your note began, with "Looks done." in it, which its goal\'s check sent on to one more call, and a lone `·` at its end,',
        () {
          final lines = [
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeReply('r1', 'Looks done.', at(1, 1), tokens: 3000),
            claudeCommandCall('c1', 'dart test', at(1, 2)),
            claudeCommandEnded('c1', 'All tests passed!', at(1, 3)),
            claudeReply('r2', '·', at(1, 4), tokens: 3000),
            claudeTurnEnd('e1', at(1, 5)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then none of its words is to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('Looks done.', false),
              ]);
            },
          );

          test('when it\'s read back, '
              'then none of its words is to you.', () async {
            final moves = await chatOf(AgentKind.claude, lines);

            expect(await history(moves), [('Looks done.', false)]);
          });
        },
      );

      group(
        'Given Claude\'s turn your note began, with "The answer is in its thread." in it and a lone `·` right after, no step between them,',
        () {
          final lines = [
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeReply(
              'r1',
              'The answer is in its thread.',
              at(1, 1),
              tokens: 3000,
            ),
            claudeReply('r2', '·', at(1, 2), tokens: 3000),
            claudeTurnEnd('e1', at(1, 3)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then none of its words is to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('The answer is in its thread.', false),
              ]);
            },
          );

          test('when it\'s read back, '
              'then none of its words is to you.', () async {
            final moves = await chatOf(AgentKind.claude, lines);

            expect(await history(moves), [
              ('The answer is in its thread.', false),
            ]);
          });
        },
      );

      group(
        'Given Codex\'s turn your note began, with "The answer is in its thread." in it and a lone `·` right after, no step between them,',
        () {
          final lines = [
            codexPrompt('w1', typedNote([noteOnReview]), at(1)),
            codexReply('r1', 'The answer is in its thread.', at(1, 1)),
            codexReply('r2', '·', at(1, 2)),
            codexTurnEnd(at(1, 3)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then none of its words is to you.',
            () async {
              expect(await live(const CodexAdapter(), lines), [
                ('The answer is in its thread.', false),
              ]);
            },
          );

          test('when it\'s read back, '
              'then none of its words is to you.', () async {
            final moves = await chatOf(AgentKind.codex, lines);

            expect(await history(moves), [
              ('The answer is in its thread.', false),
            ]);
          });
        },
      );

      group(
        'Given Grok\'s turn your note began, with "The answer is in its thread." in it and a lone `·` right after, no step between them,',
        () {
          final lines = [
            grokUser('s-1', 1, typedNote([noteOnReview]), at(1)),
            grokReply('s-1', 2, 'The answer is in its thread.', at(1, 1)),
            grokReply('s-1', 3, '·', at(1, 2)),
            grokTurn('s-1', 1, at(1, 3)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then none of its words is to you.',
            () async {
              expect(await live(const GrokAdapter(), lines), [
                ('The answer is in its thread.', false),
              ]);
            },
          );

          test('when it\'s read back, '
              'then none of its words is to you.', () async {
            final moves = await chatOf(AgentKind.grok, lines);

            expect(await history(moves), [
              ('The answer is in its thread.', false),
            ]);
          });
        },
      );

      group(
        'Given Claude\'s turn a member\'s mail began, then one your note began, which left the tests running and ended with "The tests run.", then one another member\'s mail began, which left the build running, then the tests\' end with "The tests pass.", and the build\'s with "The build is done.",',
        () {
          final lines = [
            claudePrompt('m0', '<hc from="t9 painter">done: A1.</hc>', at(0)),
            claudeReply('r0', 'A1 lands.', at(0, 5), tokens: 3000),
            claudeTurnEnd('e0', at(0, 6)),
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeBackgroundCall('tests', 'dart test', at(1, 1)),
            claudeTaskStarted('tests', at(1, 2)),
            claudeReply('r1', 'The tests run.', at(1, 3), tokens: 3000),
            claudeTurnEnd('e1', at(1, 4)),
            claudePrompt('m1', '<hc from="t12 builder">done: S1.</hc>', at(2)),
            claudeBackgroundCall('build', 'dart compile exe', at(2, 1)),
            claudeTaskStarted('build', at(2, 2)),
            claudeReply('r2', 'S1 lands.', at(2, 3), tokens: 3000),
            claudeTurnEnd('e2', at(2, 4)),
            claudeTaskNotice(
              'tests',
              'The tests completed',
              at(3),
              call: 'toolu_tests',
            ),
            claudeReply('r3', 'The tests pass.', at(3, 1), tokens: 3000),
            claudeTurnEnd('e3', at(3, 2)),
            claudeTaskNotice(
              'build',
              'The build completed',
              at(4),
              call: 'toolu_build',
            ),
            claudeReply('r4', 'The build is done.', at(4, 1), tokens: 3000),
            claudeTurnEnd('e4', at(4, 2)),
          ];
          const told = [
            ('A1 lands.', false),
            ('The tests run.', true),
            ('S1 lands.', false),
            ('The tests pass.', true),
            ('The build is done.', false),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words of your note\'s turn and of its tests\' end alone are to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), told);
            },
          );

          test(
            'when it\'s read back, '
            'then the words of your note\'s turn and of its tests\' end alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines);

              expect(await history(moves), told);
            },
          );

          test(
            'when it\'s read back a few lines at a time, the turn that left the tests running on another page than their end, '
            'then the words of your note\'s turn and of its tests\' end alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines, minItems: 1);

              expect(await history(moves), told);
            },
          );

          test(
            'when it\'s read back by the pieces of its map, '
            'then the words of your note\'s turn and of its tests\' end alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines, minItems: 1);
              await moves.service.map(moves.chat.id!);

              expect(await history(moves, pieces: true), told);
            },
          );
        },
      );

      test(
        'Given Claude\'s turn your note began, which left the tests running, then one your message began, with three calls, then the tests\' end with "The tests pass.", '
        'when it\'s read back, the newest page beginning in your message\'s turn, '
        'then the words at the tests\' end are to you.',
        () async {
          final moves = await chatOf(AgentKind.claude, [
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeBackgroundCall('tests', 'dart test', at(1, 1)),
            claudeTaskStarted('tests', at(1, 2)),
            claudeTurnEnd('e1', at(1, 3)),
            claudePrompt('p1', 'What changed?', at(2)),
            for (var n = 0; n < 3; n++) ...[
              claudeCommandCall('c$n', 'git show HEAD~$n', at(2, n)),
              claudeCommandEnded('c$n', '74271b$n', at(2, n)),
            ],
            claudeReply('r1', 'Two drafts.', at(2, 5), tokens: 3000),
            claudeTurnEnd('e2', at(2, 6)),
            claudeTaskNotice(
              'tests',
              'The tests completed',
              at(3),
              call: 'toolu_tests',
            ),
            claudeReply('r2', 'The tests pass.', at(3, 1), tokens: 3000),
            claudeTurnEnd('e3', at(3, 2)),
          ], minItems: 4);

          final newest = await moves.service.page(moves.chat.id!);

          expect(
            [newest.lead?.yours, wordsIn(newest.items)],
            [
              true,
              [('Two drafts.', false), ('The tests pass.', true)],
            ],
          );
        },
      );

      group(
        'Given Claude\'s turn your note began, which left the tests running, whose end began a turn that left the build running, a member\'s mail between each,',
        () {
          final lines = [
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeBackgroundCall('tests', 'dart test', at(1, 1)),
            claudeTaskStarted('tests', at(1, 2)),
            claudeTurnEnd('e1', at(1, 4)),
            claudePrompt('m1', '<hc from="t12 builder">done: S1.</hc>', at(2)),
            claudeTurnEnd('e2', at(2, 4)),
            claudeTaskNotice(
              'tests',
              'The tests completed',
              at(3),
              call: 'toolu_tests',
            ),
            claudeBackgroundCall('build', 'dart compile exe', at(3, 1)),
            claudeTaskStarted('build', at(3, 2)),
            claudeTurnEnd('e3', at(3, 3)),
            claudePrompt('m2', '<hc from="t12 builder">done: S2.</hc>', at(4)),
            claudeTurnEnd('e4', at(4, 1)),
            claudeTaskNotice(
              'build',
              'The build completed',
              at(5),
              call: 'toolu_build',
            ),
            claudeReply('r1', 'The build is done.', at(5, 1), tokens: 3000),
            claudeTurnEnd('e5', at(5, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at the build\'s end are to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), [
                ('The build is done.', true),
              ]);
            },
          );

          test('when it\'s read back, '
              'then the words at the build\'s end are to you.', () async {
            final moves = await chatOf(AgentKind.claude, lines);

            expect(await history(moves), [('The build is done.', true)]);
          });
        },
      );

      group(
        'Given Grok\'s turn your note began, which left the tests running, then one a member\'s mail began, then the tests\' end with "The tests pass.",',
        () {
          final lines = [
            grokUser('s-1', 1, typedNote([noteOnReview]), at(1)),
            grokCall('s-1', 2, 'shellToolCall', {
              'command': 'dart test',
            }, at(1, 1)),
            grokTurn('s-1', 1, at(1, 3)),
            grokUser('s-1', 3, '<hc from="t12 builder">done: S1.</hc>', at(2)),
            grokReply('s-1', 4, 'S1 lands.', at(2, 1)),
            grokTurn('s-1', 2, at(2, 2)),
            jsonEncode({
              ...jsonDecode(grokNotice('s-1', 5, 'dart test', at(3)))
                  as Map<String, Object?>,
              'call': 's-1:2',
            }),
            grokReply('s-1', 6, 'The tests pass.', at(3, 1)),
            grokTurn('s-1', 3, at(3, 2)),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words at the tests\' end alone are to you.',
            () async {
              expect(await live(const GrokAdapter(), lines), [
                ('S1 lands.', false),
                ('The tests pass.', true),
              ]);
            },
          );

          test('when it\'s read back, '
              'then the words at the tests\' end alone are to you.', () async {
            final moves = await chatOf(AgentKind.grok, lines);

            expect(await history(moves), [
              ('S1 lands.', false),
              ('The tests pass.', true),
            ]);
          });
        },
      );

      group(
        'Given Antigravity\'s turn your note began, which left the tests running as task c1/task-2, then one a member\'s mail began, then the task\'s end with "The tests pass.",',
        () {
          final lines = [
            antigravityStep(
              0,
              'USER_INPUT',
              at(1),
              content: typedNote([noteOnReview]),
            ),
            antigravityRuns(1, 'dart test', at(1, 1)),
            antigravityGoesOn(2, 'dart test', at(1, 2), task: 'c1/task-2'),
            antigravityStep(
              3,
              'PLANNER_RESPONSE',
              at(1, 3),
              model: 'gemini-4-hydrogen-low',
              content: 'The tests run.',
            ),
            antigravityStep(
              4,
              'USER_INPUT',
              at(2),
              content: '<hc from="t12 builder">done: S1.</hc>',
            ),
            antigravityStep(
              5,
              'PLANNER_RESPONSE',
              at(2, 1),
              model: 'gemini-4-hydrogen-low',
              content: 'S1 lands.',
            ),
            antigravityTaskTold(6, at(3), task: 'c1/task-2', ended: 'finished'),
            antigravityStep(
              7,
              'PLANNER_RESPONSE',
              at(3, 1),
              model: 'gemini-4-hydrogen-low',
              content: 'The tests pass.',
            ),
          ];
          const told = [
            ('The tests run.', true),
            ('S1 lands.', false),
            ('The tests pass.', true),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words of your note\'s turn and of its task\'s end alone are to you.',
            () async {
              expect(await live(const AntigravityAdapter(), lines), told);
            },
          );

          test(
            'when it\'s read back, '
            'then the words of your note\'s turn and of its task\'s end alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.antigravity, lines);

              expect(await history(moves), told);
            },
          );
        },
      );

      group(
        'Given Antigravity\'s turn your message began, which left the tests running as task c1/task-2, then one a member\'s mail began, which left the build running as task c1/task-6, then the tests\' end with "The tests pass.", and the build\'s with "The build is done.",',
        () {
          final lines = [
            antigravityStep(0, 'USER_INPUT', at(1), content: 'Run the tests.'),
            antigravityRuns(1, 'dart test', at(1, 1)),
            antigravityGoesOn(2, 'dart test', at(1, 2), task: 'c1/task-2'),
            antigravityStep(
              3,
              'PLANNER_RESPONSE',
              at(1, 3),
              model: 'gemini-4-hydrogen-low',
              content: 'The tests run.',
            ),
            antigravityStep(
              4,
              'USER_INPUT',
              at(2),
              content: '<hc from="t12 builder">done: S1.</hc>',
            ),
            antigravityRuns(5, 'dart compile exe', at(2, 1)),
            antigravityGoesOn(
              6,
              'dart compile exe',
              at(2, 2),
              task: 'c1/task-6',
            ),
            antigravityStep(
              7,
              'PLANNER_RESPONSE',
              at(2, 3),
              model: 'gemini-4-hydrogen-low',
              content: 'S1 lands.',
            ),
            antigravityTaskTold(8, at(3), task: 'c1/task-2', ended: 'finished'),
            antigravityStep(
              9,
              'PLANNER_RESPONSE',
              at(3, 1),
              model: 'gemini-4-hydrogen-low',
              content: 'The tests pass.',
            ),
            antigravityTaskTold(
              10,
              at(4),
              task: 'c1/task-6',
              ended: 'finished',
            ),
            antigravityStep(
              11,
              'PLANNER_RESPONSE',
              at(4, 1),
              model: 'gemini-4-hydrogen-low',
              content: 'The build is done.',
            ),
          ];

          /// What the thread draws of [items] of the agent's words, each with
          /// whether it's a bubble: in a turn of yours, or marked as to you
          /// (mechanics only).
          List<(String, bool)> bubblesIn(List<ChatItem> items) {
            final fold = ThreadFold(createdAt: DateTime.utc(2026, 12));
            return [
              for (final item in items)
                if ((item, fold.take(item)) case (
                  ChatItem(kind: ChatItemKind.assistantText, :final text?),
                  final step,
                ))
                  (text, step == FoldStep.bubble),
            ];
          }

          const bubbles = [
            ('The tests run.', true),
            ('S1 lands.', false),
            ('The tests pass.', true),
            ('The build is done.', false),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words of your message\'s turn and of its tests\' end alone are bubbles.',
            () async {
              final (:tail, :path, :told) = await tailing(
                const AntigravityAdapter(),
              );
              await appendLines(path, lines);
              await tail.caughtUp();

              expect(bubblesIn([...told.values]), bubbles);
            },
          );

          test(
            'when it\'s read back, '
            'then the words of your message\'s turn and of its tests\' end alone are bubbles.',
            () async {
              final moves = await chatOf(AgentKind.antigravity, lines);

              final page = await moves.service.page(moves.chat.id!);

              expect(bubblesIn(page.items), bubbles);
            },
          );

          test(
            'when it\'s read back a few lines at a time, your message on another page than its tests\' end, '
            'then the words of its tests\' end are to you.',
            () async {
              final moves = await chatOf(
                AgentKind.antigravity,
                lines,
                minItems: 1,
              );

              expect(
                await history(moves),
                contains(('The tests pass.', true)),
              );
            },
          );

          test(
            'when its map is read, '
            'then the map counts your message and those words as its three messages.',
            () async {
              final moves = await chatOf(
                AgentKind.antigravity,
                lines,
                minItems: 1,
              );

              expect(await _messagesOf(moves), 3);
            },
          );
        },
      );

      group(
        'Given Claude\'s turn your note began, which left the tests running and took a second note of yours after, then one a member\'s mail began, then the tests\' end with "The tests pass.",',
        () {
          final second = typedNote([
            'harbor-review page note n5 on the review · “And the title?”',
          ]);
          final lines = [
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeBackgroundCall('tests', 'dart test', at(1, 1)),
            claudeTaskStarted('tests', at(1, 2)),
            claudeEnqueue(second, at(1, 3)),
            claudeRemove(second, at(1, 4)),
            claudeTakenMidTurn('w2', second, at(1, 4)),
            claudeReply('r1', 'Both are in.', at(1, 5), tokens: 3000),
            claudeTurnEnd('e1', at(1, 6)),
            claudePrompt('m1', '<hc from="t12 builder">done: S1.</hc>', at(2)),
            claudeReply('r2', 'S1 lands.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e2', at(2, 2)),
            claudeTaskNotice(
              'tests',
              'The tests completed',
              at(3),
              call: 'toolu_tests',
            ),
            claudeReply('r3', 'The tests pass.', at(3, 1), tokens: 3000),
            claudeTurnEnd('e3', at(3, 2)),
          ];
          const told = [
            ('Both are in.', true),
            ('S1 lands.', false),
            ('The tests pass.', true),
          ];

          test(
            'when it\'s read as it\'s written, '
            'then the words of your notes\' turn and of its tests\' end alone are to you.',
            () async {
              expect(await live(const ClaudeAdapter(), lines), told);
            },
          );

          test(
            'when it\'s read back, '
            'then the words of your notes\' turn and of its tests\' end alone are to you.',
            () async {
              final moves = await chatOf(AgentKind.claude, lines);

              expect(await history(moves), told);
            },
          );
        },
      );

      group(
        'Given a chat of Claude\'s with a turn a member\'s mail began, then one your note began, which left the tests running, and one another member\'s mail began since,',
        () {
          final before = [
            claudePrompt('m0', '<hc from="t9 painter">done: A1.</hc>', at(0)),
            claudeReply('r0', 'A1 lands.', at(0, 5), tokens: 3000),
            claudeTurnEnd('e0', at(0, 6)),
            claudePrompt('w1', typedNote([noteOnReview]), at(1)),
            claudeBackgroundCall('tests', 'dart test', at(1, 1)),
            claudeTaskStarted('tests', at(1, 2)),
            claudeTurnEnd('e1', at(1, 4)),
            claudePrompt('m1', '<hc from="t12 builder">done: S1.</hc>', at(2)),
            claudeReply('r1', 'S1 lands.', at(2, 1), tokens: 3000),
            claudeTurnEnd('e2', at(2, 2)),
          ];
          final end = [
            claudeTaskNotice(
              'tests',
              'The tests completed',
              at(3),
              call: 'toolu_tests',
            ),
            claudeReply('r2', 'The tests pass.', at(3, 1), tokens: 3000),
            claudeTurnEnd('e3', at(3, 2)),
          ];

          test(
            'when the server starts again, and then the tests end with "The tests pass.", '
            'then the turn that ends with those words answers you.',
            () async {
              final moves = await chatOf(AgentKind.claude, before);
              final tail = (await moves.startedNow().follow(moves.chat.id!))!;
              addTearDown(tail.close);
              final ends = <bool>[];
              tail.events.listen((event) {
                if (event is TailTurnFinished) ends.add(event.answered);
              });
              await tail.ready;

              await moves.writes('s-1', end);
              await tail.caughtUp();

              expect(ends, [true]);
            },
          );

          test(
            'when the tests end, the server starts again as Claude works on it, and then Claude says "The tests pass.", '
            'then the turn that ends with those words answers you (S966).',
            () async {
              final moves = await chatOf(AgentKind.claude, [
                ...before,
                end.first,
              ]);
              final tail = (await moves.startedNow().follow(moves.chat.id!))!;
              addTearDown(tail.close);
              final ends = <bool>[];
              tail.events.listen((event) {
                if (event is TailTurnFinished) ends.add(event.answered);
              });
              await tail.ready;

              await moves.writes('s-1', end.skip(1).toList());
              await tail.caughtUp();

              expect(ends, [true]);
            },
          );

          test(
            'when its map is cut there, kept, and read by a server started once the tests ended with "The tests pass.", '
            'then the map counts those words as a message, its first.',
            () async {
              final moves = await chatOf(
                AgentKind.claude,
                before,
                minItems: 1,
                maps: (await scratchFolder()).path,
              );
              final counted = await _messagesOf(moves);
              await moves.writes('s-1', end);

              final started = await moves.mapStartedNow(onItsMaps: true);

              expect([counted, _countOf(started)], [0, 1]);
            },
          );
        },
      );

      group(
        'Given a chat read as Claude writes it, whose turn your note began and which said "Looks done." so far,',
        () {
          late ChatTail tail;
          late String path;
          late Map<String, ChatItem> told;

          setUp(() async {
            (:tail, :path, :told) = await tailing(const ClaudeAdapter());
            await appendLines(path, [
              claudePrompt('w1', typedNote([noteOnReview]), at(1)),
              claudeReply('r1', 'Looks done.', at(1, 1), tokens: 3000),
            ]);
            await tail.caughtUp();
          });

          test('when nothing more came yet, '
              'then those words are to you.', () {
            expect(wordsIn(told.values), [('Looks done.', true)]);
          });

          test(
            'when it runs a command after them, '
            'then they\'re told again, the agent\'s own.',
            () async {
              await appendLines(path, [
                claudeCommandCall('c1', 'dart test', at(1, 2)),
              ]);
              await tail.caughtUp();

              expect(wordsIn(told.values), [('Looks done.', false)]);
            },
          );
        },
      );

      test(
        'Given a server that starts again on Claude\'s turn your note began, "Looks done." said before it, '
        'when Claude runs a command after them, '
        'then they\'re told again, the agent\'s own.',
        () async {
          final (:tail, :path, :told) = await tailing(
            const ClaudeAdapter(),
            held: [
              claudePrompt('w1', typedNote([noteOnReview]), at(1)),
              claudeReply('r1', 'Looks done.', at(1, 1), tokens: 3000),
            ],
          );

          await appendLines(path, [
            claudeCommandCall('c1', 'dart test', at(1, 2)),
          ]);
          await tail.caughtUp();

          expect(wordsIn(told.values), [('Looks done.', false)]);
        },
      );

      group(
        'Given a chat of Claude\'s with a turn a member\'s mail began, then one your note began, which ran forty commands, more than a page reads back, its map cut there and kept,',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await chatOf(
              AgentKind.claude,
              [
                claudePrompt(
                  'm0',
                  '<hc from="t9 painter">done: A1.</hc>',
                  at(0),
                ),
                claudeReply('r0', 'A1 lands.', at(0, 5), tokens: 3000),
                claudeTurnEnd('e0', at(0, 6)),
                claudePrompt('w1', typedNote([noteOnReview]), at(1)),
                for (var n = 0; n < 40; n++) ...[
                  claudeCommandCall('c$n', 'git show HEAD~$n', at(2, n)),
                  claudeCommandEnded('c$n', '74271b$n', at(2, n)),
                ],
              ],
              minItems: 2,
              maxScan: 2048,
              maps: (await scratchFolder()).path,
            );
            await moves.service.map(moves.chat.id!);
          });

          test(
            'when it runs three more and ends that turn with "The wording is fixed.", and a server started again reads its newest page, '
            'then those words are to you, as the map tells whose the turn is (S840).',
            () async {
              await moves.writes('s-1', [
                for (var n = 40; n < 43; n++) ...[
                  claudeCommandCall('c$n', 'git show HEAD~$n', at(3, n)),
                  claudeCommandEnded('c$n', '74271b$n', at(3, n)),
                ],
                claudeReply('r1', 'The wording is fixed.', at(4), tokens: 3000),
                claudeTurnEnd('e1', at(4, 1)),
              ]);

              final page = await moves.startedNow().page(moves.chat.id!);

              expect(wordsIn(page.items), [('The wording is fixed.', true)]);
            },
          );

          test(
            'when it says "Half are fixed.", a member\'s mail comes into that turn, it\'s compacted, and it runs three more and ends it with "The wording is fixed.", and a server started again reads its newest page, '
            'then those words are to you, as the map tells whose the turn is (S840).',
            () async {
              await moves.writes('s-1', [
                claudeReply('h1', 'Half are fixed.', at(3), tokens: 3000),
                claudePrompt(
                  'm1',
                  '<hc from="t9 painter">done: A2.</hc>',
                  at(3, 1),
                ),
                claudeCompaction(
                  'k1',
                  at(3, 2),
                  trigger: 'auto',
                  before: 160000,
                  after: 20000,
                ),
                for (var n = 40; n < 43; n++) ...[
                  claudeCommandCall('c$n', 'git show HEAD~$n', at(3, n)),
                  claudeCommandEnded('c$n', '74271b$n', at(3, n)),
                ],
                claudeReply('r1', 'The wording is fixed.', at(4), tokens: 3000),
                claudeTurnEnd('e1', at(4, 1)),
              ]);

              final page = await moves.startedNow().page(moves.chat.id!);

              expect(wordsIn(page.items), [('The wording is fixed.', true)]);
            },
          );
        },
      );

      group(
        'Given a chat of Claude\'s with a turn a member\'s mail began, then one your note began, its map cut in the middle of it, its words yet to come,',
        () {
          late AgentMoves moves;
          late int before;

          setUp(() async {
            moves = await chatOf(AgentKind.claude, [
              claudePrompt(
                'm1',
                '<hc from="t12 builder">done: S1.</hc>',
                at(0),
              ),
              claudeReply('r0', 'S1 lands.', at(0, 5), tokens: 3000),
              claudeTurnEnd('e0', at(0, 6)),
              claudePrompt('w1', typedNote([noteOnReview]), at(1)),
              for (var n = 0; n < 8; n++) ...[
                claudeCommandCall('c$n', 'git show HEAD~$n', at(2, n)),
                claudeCommandEnded('c$n', '74271b$n', at(2, n)),
              ],
            ], minItems: 2);
            before = await _messagesOf(moves);
          });

          test(
            'when it ends that turn with "The wording is fixed.", and its map is read again, '
            'then the map counts those words as a message, its first.',
            () async {
              await moves.writes('s-1', [
                claudeReply(
                  'r1',
                  'The wording is fixed.',
                  at(3),
                  tokens: 3000,
                ),
                claudeTurnEnd('e1', at(3, 1)),
              ]);

              expect([before, await _messagesOf(moves)], [0, 1]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// How many messages the map of [moves]' chat counts, read now (mechanics only).
Future<int> _messagesOf(AgentMoves moves) async =>
    _countOf(await moves.service.map(moves.chat.id!));

/// How many messages [map] counts (mechanics only).
int _countOf(ChatMap map) =>
    map.stretches.fold<int>(0, (sum, each) => sum + each.messages);
