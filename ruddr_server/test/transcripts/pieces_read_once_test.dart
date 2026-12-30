import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart' show placesOf;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/turn_fill.dart' show FillView;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd;
import '../chats/support/link_lines.dart' show claudeOutput, claudeToolUse;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart' show fixtureLines;

/// An older page of a chat, by its map's pieces (S598), comes in one read
/// of its transcripts (S727): its pieces are read newest first, each line
/// once, and draw what the transcripts read back whole draw of them.
void main() {
  withServerpod(
    'An older page of a chat in one read',
    (
      sessionBuilder,
      endpoints,
    ) {
      /// A chat of [agent]'s, made on 1 October, whose pages are read in
      /// windows of 4 KiB to [minItems] items, looking [lookAhead] bytes
      /// ahead for their calls' ends.
      Future<AgentMoves> chatOf(
        AgentKind agent, {
        required int minItems,
        required int lookAhead,
      }) => AgentMoves.start(
        sessionBuilder,
        agent: agent,
        createdAt: DateTime.utc(2026, 10),
        pager: (adapter) => TranscriptPager(
          adapter: adapter,
          window: 4096,
          minItems: minItems,
          lookAhead: lookAhead,
        ),
      );

      /// A chat of [agent]'s, as [chatOf]'s, whose reads back scan 8 KiB at
      /// most.
      Future<AgentMoves> shortReadChatOf(AgentKind agent) => AgentMoves.start(
        sessionBuilder,
        agent: agent,
        createdAt: DateTime.utc(2026, 10),
        pager: (adapter) => TranscriptPager(
          adapter: adapter,
          window: 4096,
          minItems: 4,
          lookAhead: 2048,
          maxScan: 8 * 1024,
        ),
      );

      /// The cursors of [moves]' chat's newest [pages], each page read back
      /// from the one below it.
      Future<List<String>> cursorsUp(
        AgentMoves moves, {
        required int pages,
      }) async {
        final cursors = <String>[];
        var page = await moves.service.page(moves.chat.id!);
        while (cursors.length < pages) {
          cursors.add(page.before!);
          page = await moves.service.page(moves.chat.id!, before: page.before);
        }
        return cursors;
      }

      /// A chat of [agent]'s, as [chatOf]'s, whose newest page reads its
      /// transcripts whole.
      Future<AgentMoves> wholeChatOf(AgentKind agent) =>
          chatOf(agent, minItems: 1 << 30, lookAhead: 0);

      /// What [moves]' chat's history holds above its newest page, read by
      /// pieces one page after the other to its start, oldest first.
      Future<List<ChatItem>> scrolledUp(AgentMoves moves) async {
        final items = <ChatItem>[];
        var before = (await moves.service.page(moves.chat.id!)).before;
        while (before != null) {
          final page = await moves.service.page(
            moves.chat.id!,
            before: before,
            pieces: true,
          );
          items.insertAll(0, page.items);
          before = page.before;
        }
        return items;
      }

      /// Each item of [moves]' chat's transcripts by its id, read back whole
      /// on one page.
      Future<Map<String, ChatItem>> readWhole(AgentMoves moves) async {
        final page = await moves.service.page(moves.chat.id!);
        if (page.before != null) throw StateError('more than one page');
        return {for (final item in page.items) item.id: item};
      }

      /// The items of [whole], [moves]' chat's transcripts read back whole,
      /// above its newest page.
      Future<List<ChatItem>> aboveNewest(
        AgentMoves moves,
        Map<String, ChatItem> whole,
      ) async {
        final newest = await moves.service.page(moves.chat.id!);
        final first = newest.items.first.id;
        return [...whole.values.takeWhile((item) => item.id != first)];
      }

      group(
        'Given a chat of Claude\'s whose session looped, then met a goal, then was compacted, its map read,',
        () {
          late AgentMoves moves;
          late Map<String, ChatItem> whole;

          setUpAll(() async {
            final lines = [
              ...fixtureLines('claude/loop.jsonl'),
              ...fixtureLines('claude/goal.jsonl'),
              ...fixtureLines('claude/compacted.jsonl'),
            ];
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              lookAhead: 16 * 1024,
            );
            await moves.writes('s-1', lines);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            await moves.service.map(moves.chat.id!);
            final alone = await wholeChatOf(AgentKind.claude);
            await alone.writes('s-1', lines);
            await alone.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            whole = await readWhole(alone);
          });

          group(
            'when you scroll up by pieces from its newest page to its start,',
            () {
              late List<ChatItem> shown;
              late List<ChatItem> above;

              setUpAll(() async {
                shown = await scrolledUp(moves);
                above = await aboveNewest(moves, whole);
              });

              test(
                'then each item reads as its transcript read back whole draws it.',
                () {
                  expect(_drawn(shown), _sameOf(whole, shown));
                },
              );

              test(
                'then each line above its newest page comes once, in its order, shown or in its run\'s rest.',
                () {
                  expect(_standing(shown), _standing(above));
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat of Codex\'s whose session met a goal, then wrote patches, then was compacted, its map read,',
        () {
          late AgentMoves moves;
          late Map<String, ChatItem> whole;

          setUpAll(() async {
            final lines = [
              ...fixtureLines('codex/goal.jsonl'),
              ...fixtureLines('codex/patches.jsonl'),
              ...fixtureLines('codex/compacted.jsonl'),
            ];
            moves = await chatOf(
              AgentKind.codex,
              minItems: 4,
              lookAhead: 16 * 1024,
            );
            await moves.writes('c-1', lines);
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            await moves.service.map(moves.chat.id!);
            final alone = await wholeChatOf(AgentKind.codex);
            await alone.writes('c-1', lines);
            await alone.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            whole = await readWhole(alone);
          });

          group(
            'when you scroll up by pieces from its newest page to its start,',
            () {
              late List<ChatItem> shown;
              late List<ChatItem> above;

              setUpAll(() async {
                shown = await scrolledUp(moves);
                above = await aboveNewest(moves, whole);
              });

              test(
                'then each item reads as its transcript read back whole draws it.',
                () {
                  expect(_drawn(shown), _sameOf(whole, shown));
                },
              );

              test(
                'then each line above its newest page comes once, in its order, shown or in its run\'s rest.',
                () {
                  expect(_standing(shown), _standing(above));
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat of Grok\'s whose session looped, then met a goal, its map read,',
        () {
          late AgentMoves moves;
          late Map<String, ChatItem> whole;

          setUpAll(() async {
            final lines = [
              ...fixtureLines('grok/loop.jsonl'),
              ...fixtureLines('grok/goal.jsonl'),
            ];
            moves = await chatOf(
              AgentKind.grok,
              minItems: 4,
              lookAhead: 16 * 1024,
            );
            await moves.writes('g-1', lines);
            await moves.labels(
              AgentKind.grok,
              'g-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            await moves.service.map(moves.chat.id!);
            final alone = await wholeChatOf(AgentKind.grok);
            await alone.writes('g-1', lines);
            await alone.labels(
              AgentKind.grok,
              'g-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            whole = await readWhole(alone);
          });

          group(
            'when you scroll up by pieces from its newest page to its start,',
            () {
              late List<ChatItem> shown;
              late List<ChatItem> above;

              setUpAll(() async {
                shown = await scrolledUp(moves);
                above = await aboveNewest(moves, whole);
              });

              test(
                'then each item reads as its transcript read back whole draws it.',
                () {
                  expect(_drawn(shown), _sameOf(whole, shown));
                },
              );

              test(
                'then each line above its newest page comes once, in its order, shown or in its run\'s rest.',
                () {
                  expect(_standing(shown), _standing(above));
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat of Antigravity\'s whose session wrote a file, then ran its tools, its map read,',
        () {
          late AgentMoves moves;
          late Map<String, ChatItem> whole;

          setUpAll(() async {
            final lines = [
              ...fixtureLines('antigravity/files.jsonl'),
              ...fixtureLines('antigravity/probe.jsonl'),
            ];
            moves = await chatOf(
              AgentKind.antigravity,
              minItems: 2,
              lookAhead: 16 * 1024,
            );
            await moves.writes('a-1', lines);
            await moves.labels(
              AgentKind.antigravity,
              'a-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            await moves.service.map(moves.chat.id!);
            final alone = await wholeChatOf(AgentKind.antigravity);
            await alone.writes('a-1', lines);
            await alone.labels(
              AgentKind.antigravity,
              'a-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            whole = await readWhole(alone);
          });

          group(
            'when you scroll up by pieces from its newest page to its start,',
            () {
              late List<ChatItem> shown;
              late List<ChatItem> above;

              setUpAll(() async {
                shown = await scrolledUp(moves);
                above = await aboveNewest(moves, whole);
              });

              test(
                'then each item reads as its transcript read back whole draws it.',
                () {
                  expect(_drawn(shown), _sameOf(whole, shown));
                },
              );

              test(
                'then each line above its newest page comes once, in its order, shown or in its run\'s rest.',
                () {
                  expect(_standing(shown), _standing(above));
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat whose first transcript is Claude\'s, of a goal it met, and whose second is Codex\'s, of its patches, its map read,',
        () {
          late AgentMoves moves;
          late Map<String, ChatItem> whole;

          /// Gives [moves]' chat both transcripts, Claude's, then Codex's.
          Future<void> both(AgentMoves moves) async {
            await moves.writes('s-1', fixtureLines('claude/goal.jsonl'));
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            moves.movesTo(AgentKind.codex);
            await moves.writes('c-1', fixtureLines('codex/patches.jsonl'));
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 7, 22, 40),
            );
          }

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              lookAhead: 16 * 1024,
            );
            await both(moves);
            await moves.service.map(moves.chat.id!);
            final alone = await wholeChatOf(AgentKind.claude);
            await both(alone);
            whole = await readWhole(alone);
          });

          group(
            'when you scroll up by pieces from its newest page to its start,',
            () {
              late List<ChatItem> shown;
              late List<ChatItem> above;

              setUpAll(() async {
                shown = await scrolledUp(moves);
                above = await aboveNewest(moves, whole);
              });

              test(
                'then each item reads as its transcripts read back whole draw it.',
                () {
                  expect(_drawn(shown), _sameOf(whole, shown));
                },
              );

              test(
                'then each line above its newest page comes once, in its order, shown or in its run\'s rest.',
                () {
                  expect(_standing(shown), _standing(above));
                },
              );

              test(
                'then Claude\'s messages come before Codex\'s, each once.',
                () {
                  final messages = [
                    for (final item in shown)
                      if (item.kind
                          case ChatItemKind.userText ||
                              ChatItemKind.assistantText)
                        item.id,
                  ];
                  expect(messages, [
                    for (final item in whole.values)
                      if (messages.contains(item.id)) item.id,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat whose turn began with "Run the checks.", the call toolu_far and the words "Meanwhile.", '
        'and went on with 60 calls, each with its output, far more than the 2 KiB a page looks ahead, '
        'and ended with toolu_far\'s output and the words "All passed.", '
        'then your messages "Step 1." to "Step 8.", each with its reply, its map read, and a device whose view takes all of it on one page,',
        () {
          late AgentMoves moves;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              lookAhead: 2048,
            );
            await moves.writes('s-1', [
              claudePrompt('p1', 'Run the checks.', _at(0)),
              claudeToolUse('toolu_far', 'Bash', {'command': 'make'}, _at(1)),
              claudeReply('r1', 'Meanwhile.', _at(2), tokens: 1000),
              ..._calls(1, 60, from: 3),
              claudeOutput('far-out', 'toolu_far', 'made', _at(123)),
              claudeReply('r2', 'All passed.', _at(124), tokens: 1000),
              claudeTurnEnd('e0', _at(125)),
              for (var n = 1; n <= 8; n++) ..._step(n, calls: 0),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            await moves.service.map(moves.chat.id!);
            moves.service.fillView = () => FillView.of(
              ChatView(
                form: 'desktop',
                height: 1000000,
                textWidth: 400,
                lineHeight: 10,
                glyphWidth: 10,
                bubbleExtra: 10,
                rowHeight: 10,
                cardHeight: 50,
              ),
            );
          });

          test(
            'when you scroll up by pieces from its newest page to its start, '
            'then toolu_far is drawn ended, as its output and its turn\'s end further down that page tell.',
            () async {
              final shown = await scrolledUp(moves);

              expect(
                shown
                    .singleWhere(
                      (item) =>
                          item.kind == ChatItemKind.toolCall &&
                          item.toolCallId == 'toolu_far',
                    )
                    .running,
                isFalse,
              );
            },
          );
        },
      );

      group(
        'Given a chat whose agent, in a turn a job\'s end began, left 40 commands running, then took each one\'s end up in a turn of two calls and its words, further from their calls than a page reads back, '
        'and the cursor of each page of that run as its newest pages were read, its agent gone on three calls since, and its map read,',
        () {
          late AgentMoves moves;
          late List<String> cursors;

          setUpAll(() async {
            moves = await shortReadChatOf(AgentKind.claude);
            await moves.writes('s-1', [
              claudePrompt('p1', 'Watch the builds.', _at(0)),
              claudeReply('r1', 'Watching.', _at(1), tokens: 1000),
              claudeTurnEnd('e1', _at(2)),
              claudeTaskNotice('watch', 'Watch fired', _at(3), call: 'toolu_x'),
              ..._leftRunning(40, from: 4),
              claudeReply('r2', 'All started.', _at(6), tokens: 1000),
              claudeTurnEnd('e2', _at(7)),
              for (var n = 0; n < 40; n++)
                ..._takenUp(n, calls: 2, from: 10 + 30 * n),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            cursors = await cursorsUp(moves, pages: 6);
            await moves.writes('s-1', _calls(1, 3, from: 2000, id: 'last'));
            await moves.service.map(moves.chat.id!);
          });

          group(
            'when the page above each of those cursors is read by pieces,',
            () {
              late List<ChatPage> pages;

              setUpAll(() async {
                pages = [
                  for (final before in cursors)
                    await moves.service.page(
                      moves.chat.id!,
                      before: before,
                      pieces: true,
                    ),
                ];
              });

              test(
                'then each comes by its pieces, the run\'s lines further up folded in its rest.',
                () {
                  expect(
                    [for (final page in pages) _restAbove(page) != null],
                    [true, true, true, true, true, true],
                  );
                },
              );

              test(
                'then each rest says the turn at its cursor isn\'t yours, as no job of yours began it.',
                () {
                  expect(
                    [for (final page in pages) _restAbove(page)?.lead?.yours],
                    [false, false, false, false, false, false],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat whose agent left 40 commands running in your turn, then took each one\'s end up in a turn of 12 calls and its words to you, further from their calls than a page reads back, '
        'and the cursor of each page as its newest pages were read, its agent gone on three calls since, and its map read,',
        () {
          late AgentMoves moves;
          late List<String> cursors;

          setUpAll(() async {
            moves = await shortReadChatOf(AgentKind.claude);
            await moves.writes('s-1', [
              claudePrompt('p1', 'Run the builds.', _at(0)),
              ..._leftRunning(40, from: 1),
              claudeReply('r1', 'All started.', _at(3), tokens: 1000),
              claudeTurnEnd('e1', _at(4)),
              for (var n = 0; n < 40; n++)
                ..._takenUp(n, calls: 12, from: 10 + 30 * n),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            cursors = await cursorsUp(moves, pages: 12);
            await moves.writes('s-1', _calls(1, 3, from: 2000, id: 'last'));
            await moves.service.map(moves.chat.id!);
          });

          test(
            'when the page above each of those cursors is read by pieces, '
            'then the nine that end in a run\'s rest say the turn there is yours, as its job was.',
            () async {
              final pages = [
                for (final before in cursors)
                  await moves.service.page(
                    moves.chat.id!,
                    before: before,
                    pieces: true,
                  ),
              ];

              expect(
                [
                  for (final page in pages) ?_restAbove(page)?.lead?.yours,
                ],
                [true, true, true, true, true, true, true, true, true],
              );
            },
          );
        },
      );

      group(
        'Given a chat whose record holds your messages "Step 1." to "Step 30.", each with four calls, their outputs and its reply, its map read, and the page above its newest as you scrolled up to it,',
        () {
          late AgentMoves moves;
          late String before;
          late ChatPage first;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              lookAhead: 2048,
            );
            await moves.writes('s-1', [
              for (var n = 1; n <= 30; n++) ..._step(n, calls: 4),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            await moves.service.map(moves.chat.id!);
            before = (await moves.service.page(moves.chat.id!)).before!;
            first = await moves.service.page(
              moves.chat.id!,
              before: before,
              pieces: true,
            );
          });

          test(
            'when its agent goes on with "Step 31." and its map is read, and that page is asked again, '
            'then it comes as it came.',
            () async {
              await moves.writes('s-1', _step(31, calls: 4));
              await moves.service.map(moves.chat.id!);

              final again = await moves.service.page(
                moves.chat.id!,
                before: before,
                pieces: true,
              );

              expect(again.toJson(), first.toJson());
            },
          );
        },
      );

      group(
        'Given a chat whose record holds your messages "Step 1." to "Step 30.", each with its reply and 40 calls, of which a page shows the last four, its map read, and the page above its newest by pieces,',
        () {
          late AgentMoves moves;
          late List<String> lines;
          late String before;

          setUpAll(() async {
            moves = await chatOf(
              AgentKind.claude,
              minItems: 4,
              lookAhead: 2048,
            );
            lines = [for (var n = 1; n <= 30; n++) ..._step(n, calls: 40)];
            await moves.writes('s-1', lines);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 10, 2),
            );
            await moves.service.map(moves.chat.id!);
            final newest = await moves.service.page(moves.chat.id!);
            before = (await moves.service.page(
              moves.chat.id!,
              before: newest.before,
              pieces: true,
            )).before!;
          });

          group('when you scroll up a page more,', () {
            late Map<int, int> readsOf;

            setUpAll(() async {
              final counted = CountedReads(
                only: (path) => path == moves.pathOf('s-1'),
              );
              await counted.run(
                () => moves.service.page(
                  moves.chat.id!,
                  before: before,
                  pieces: true,
                ),
              );
              readsOf = _linesRead(lines, counted);
            });

            test('then each line it reads is read once.', () {
              expect(readsOf.values.toSet(), {1});
            });

            test(
              'then it reads fewer than half the lines from its first to its last: the rest of each run\'s calls stay unread.',
              () {
                final spans = readsOf.keys.toList()..sort();

                expect(
                  readsOf.length,
                  lessThan((spans.last - spans.first + 1) / 2),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// 09:00 on 2 October, [seconds] seconds on.
DateTime _at(int seconds) => DateTime.utc(2026, 10, 2, 9, 0, seconds);

/// The calls `b[first]` to `b[last]` of Bash, each with its output, a
/// second apart from [from] on.
List<String> _calls(
  int first,
  int last, {
  required int from,
  String id = 'b',
}) => [
  for (var n = first; n <= last; n++) ...[
    claudeToolUse(
      '$id$n',
      'Bash',
      {'command': 'echo $n'},
      _at(from + 2 * (n - first)),
    ),
    claudeOutput('$id$n-out', '$id$n', '$n', _at(from + 1 + 2 * (n - first))),
  ],
];

/// The commands `w0` up to [count] of them, each left running, told a
/// second after its call, from [from] on.
List<String> _leftRunning(int count, {required int from}) => [
  for (var n = 0; n < count; n++) ...[
    claudeBackgroundCall('w$n', 'make $n', _at(from)),
    claudeTaskStarted('w$n', _at(from + 1)),
  ],
];

/// The end of the command `w[n]` told, and the turn that takes it up: its
/// [calls], then "Build [n] passed." and its end, from [from] on.
List<String> _takenUp(int n, {required int calls, required int from}) => [
  claudeTaskNotice(
    'end-$n',
    'Build $n completed',
    _at(from),
    call: 'toolu_w$n',
  ),
  ..._calls(1, calls, from: from + 1, id: 'w$n-b'),
  claudeReply('say-$n', 'Build $n passed.', _at(from + 26), tokens: 1000),
  claudeTurnEnd('said-$n', _at(from + 27)),
];

/// The rest [page] ends with, of the run its cursor falls in; null where it
/// ends with another item.
ChatItem? _restAbove(ChatPage page) => switch (page.items.lastOrNull) {
  final last? when last.kind == ChatItemKind.runRest => last,
  _ => null,
};

/// Your message "Step [n].", the agent's [calls] and its reply "Done [n].",
/// its turn's end after it.
List<String> _step(int n, {required int calls}) => [
  claudePrompt('p$n', 'Step $n.', _at(200 * n)),
  ..._calls(1, calls, from: 200 * n + 1, id: 's$n-b'),
  claudeReply('r$n', 'Done $n.', _at(200 * n + 190), tokens: 1000),
  claudeTurnEnd('e$n', _at(200 * n + 191)),
];

/// Each of [items] as it's drawn, but a run's rest, which stands for places
/// the transcripts hold.
List<Object?> _drawn(List<ChatItem> items) => [
  for (final item in items)
    if (item.kind != ChatItemKind.runRest) item.toJson(),
];

/// What [whole] holds for each of [items], in their order, but a run's
/// rest.
List<Object?> _sameOf(Map<String, ChatItem> whole, List<ChatItem> items) => [
  for (final item in items)
    if (item.kind != ChatItemKind.runRest) whole[item.id]?.toJson(),
];

/// What stands among [items], in their order: each place of a run, those a
/// rest stands for among them, by its run and its place in it, and each of
/// your messages and compactions, by its id.
List<String> _standing(List<ChatItem> items) => [
  for (final item in items)
    if ((item.runId, item.runAt) case (final run?, final at?))
      for (var place = 0; place < placesOf(item); place++) '$run ${at + place}'
    else if (item.kind case ChatItemKind.userText || ChatItemKind.compaction)
      item.id,
];

/// How many reads of [counted] hold each of [lines] whole, by its place
/// among them, those no read holds left out.
Map<int, int> _linesRead(List<String> lines, CountedReads counted) {
  final read = <int, int>{};
  var start = 0;
  for (final (index, line) in lines.indexed) {
    final end = start + line.length + 1;
    final times = counted.ranges
        .where((range) => range.start <= start && range.end >= end)
        .length;
    if (times > 0) read[index] = times;
    start = end;
  }
  return read;
}
