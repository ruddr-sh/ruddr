import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import 'chat_fill_test.dart' show callLine, tallWindow, tenCallsThread;
import 'live_line_test.dart' show clickLiveLine, inRun;
import 'opens_from_memory_test.dart' show openFromRow, startOnSearch;
import 'thread_view_test.dart'
    show bash, bubbleRect, inThread, jumpToEnd, messages, shownOf;

// A compaction is a step of its run (A797; chat.md, *A compaction is a step of
// its run*): the owner, 30 December 2026, on the dashed line it was between two
// folded runs: "It feels like noise right now".

/// What the line of a compaction as the window filled at 14:13 says, from 567k
/// to 117k.
const _filled = '14:13 · Compacted as the window filled · 567k → 117k';

/// What the line of one after 50 minutes idle at 14:13 says, from 212k to 31k.
const _idle = '14:13 · Compacted after 50 min idle · 212k → 31k';

/// Which of [lines] a run in the open chat shows, from the top down.
List<String> standing(WidgetTester tester, List<String> lines) {
  final shown = [
    for (final line in lines)
      for (final element in inRun(line).evaluate())
        (
          line,
          tester.getTopLeft(find.byElementPredicate((e) => e == element)).dy,
        ),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (line, _) in shown) line];
}

/// Clicks the line that says [line] and waits for its run to come to rest.
Future<void> clickLine(WidgetTester tester, String line) async {
  await tester.tap(inRun(line));
  await tester.pump();
  await settle(tester);
}

void main() {
  group(
    'Given Search at rest after a run of four calls, compacted as the window filled between the second and the third,',
    () {
      const lines = [
        'cmdr agent ls',
        'cmdr agent start prototyper',
        _filled,
        'cmdr agent send prototyper',
        'cmdr agent status prototyper',
      ];
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              bash('ls', 'cmdr agent ls'),
              bash('start', 'cmdr agent start prototyper'),
              Compaction(
                id: 'compact',
                at: DateTime(2026, 11, 6, 14, 13),
                cause: CompactionCause.fullWindow,
                before: 567000,
                after: 117000,
              ),
              bash('send', 'cmdr agent send prototyper'),
              bash('status', 'cmdr agent status prototyper'),
            ],
          },
        );
      });

      testWidgets('when the chat opens, '
          'then its last call alone stands for all of it (A797).', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, ChatState.search.id);

        expect(standing(tester, lines), ['cmdr agent status prototyper']);
      });

      testWidgets(
        'when its line is clicked, '
        'then the compaction stands among its last four steps, at its time (A797).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.search.id);

          await clickLine(tester, 'cmdr agent status prototyper');

          expect(standing(tester, lines), [
            'cmdr agent start prototyper',
            _filled,
            'cmdr agent send prototyper',
            'cmdr agent status prototyper',
          ]);
        },
      );

      testWidgets('when its line is clicked, '
          'then the compaction leads with its icon (A797).', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        await clickLine(tester, 'cmdr agent status prototyper');

        expect(
          find.descendant(
            of: find.ancestor(
              of: inRun(_filled),
              matching: find.byType(InfoLineRow),
            ),
            matching: findGlyph(Glyphs.compact),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when its line is clicked and the rest shown, '
          'then its five steps stand in turn (A797).', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await clickLine(tester, 'cmdr agent status prototyper');

        await tester.tap(findTip('Show the rest'));
        await tester.pump();
        await settle(tester);

        expect(standing(tester, lines), lines);
      });
    },
  );

  testWidgets(
    'Given Search at rest after a run of six calls, compacted as the window filled after the second and after the fourth, '
    'when its line is clicked, '
    'then four of its eight steps show, and ⋯ counts the other four (A797).',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              bash('1', 'make 1'),
              bash('2', 'make 2'),
              Compaction(
                id: 'compact',
                at: DateTime(2026, 11, 6, 14, 12),
                cause: CompactionCause.fullWindow,
              ),
              bash('3', 'make 3'),
              bash('4', 'make 4'),
              Compaction(
                id: 'again',
                at: DateTime(2026, 11, 6, 14, 13),
                cause: CompactionCause.fullWindow,
              ),
              bash('5', 'make 5'),
              bash('6', 'make 6'),
            ],
          },
        ),
      );
      await showChat(tester, ChatState.search.id);

      await clickLine(tester, 'make 6');

      expect(
        standing(tester, [
          for (var n = 1; n <= 6; n++) 'make $n',
          '14:12 · Compacted as the window filled',
          '14:13 · Compacted as the window filled',
          '4 more',
        ]),
        [
          '4 more',
          'make 4',
          '14:13 · Compacted as the window filled',
          'make 5',
          'make 6',
        ],
      );
    },
  );

  group(
    'Given Search at rest after a run of two calls, compacted after them once it was idle for 50 minutes,',
    () {
      const lines = ['cmdr agent ls', 'cmdr agent status prototyper', _idle];
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              bash('ls', 'cmdr agent ls'),
              bash('status', 'cmdr agent status prototyper'),
              Compaction(
                id: 'compact',
                at: DateTime(2026, 11, 6, 14, 13),
                cause: CompactionCause.idle,
                before: 212000,
                after: 31000,
              ),
            ],
          },
        );
      });

      testWidgets(
        'when the chat opens, '
        'then the run rests on its last call, never on the compaction (A797).',
        (tester) async {
          await pumpApp(tester, backend: backend);

          await showChat(tester, ChatState.search.id);

          expect(standing(tester, lines), ['cmdr agent status prototyper']);
        },
      );

      testWidgets(
        'when its line is clicked, '
        'then the compaction starts opening under that call, and shows whole within the limit (A797).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.search.id);

          await tester.tap(inRun('cmdr agent status prototyper'));
          await tester.pump();
          await tester.pump(midMotion);
          final opening = shownOf(tester, _idle);
          final moved = midMotion + await settle(tester);
          final whole = shownOf(tester, _idle);

          expect(opening, inExclusiveRange(0, whole));
          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(standing(tester, lines), lines);
        },
      );

      testWidgets('when its line is clicked, and the compaction then, '
          'then the run rests on its last call again (A797).', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await clickLine(tester, 'cmdr agent status prototyper');

        await clickLine(tester, _idle);

        expect(standing(tester, lines), ['cmdr agent status prototyper']);
      });
    },
  );

  group(
    'Given Search at rest, compacted after its reply once it was idle for 50 minutes,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              ...messages(1),
              AgentMessage(
                id: 'reply',
                at: DateTime(2026, 11, 6, 13, 20),
                text: 'Two layouts are ready.',
              ),
              Compaction(
                id: 'compact',
                at: DateTime(2026, 11, 6, 14, 13),
                cause: CompactionCause.idle,
                before: 212000,
                after: 31000,
              ),
            ],
          },
        );
      });

      testWidgets(
        'when the chat opens, '
        'then its line stands under the reply, its icon at its start (A797).',
        (tester) async {
          await pumpApp(tester, backend: backend);

          await showChat(tester, ChatState.search.id);

          final icon = tester.getRect(
            find.descendant(
              of: find.byType(InfoRun),
              matching: findGlyph(Glyphs.compact),
            ),
          );
          final reply = tester.getRect(inThread('Two layouts are ready.'));
          expect(icon.top, greaterThan(reply.bottom));
          expect(
            icon.left,
            moreOrLessEquals(tester.getRect(find.byType(InfoRun)).left),
          );
        },
      );

      testWidgets(
        "when a member's mail comes and the agent looks into it, "
        'then the mail and the call join the compaction in one run, resting on the call (A797).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.search.id);

          backend.write(ChatState.search.id, [
            FromAgent(
              id: 'mail',
              at: DateTime(2026, 11, 6, 14, 20),
              text: 'approved: A24 at 2ab2ed0300c8',
              terminal: 't5',
            ),
            bash('ls', 'cmdr agent ls'),
          ]);
          await deliver(tester);
          await settle(tester);

          expect(find.byType(InfoRun), findsOneWidget);
          expect(standing(tester, [_idle, 'From t5', 'cmdr agent ls']), [
            'cmdr agent ls',
          ]);
        },
      );

      testWidgets(
        "when a member's mail comes, "
        "then the compaction's line starts folding away, and is gone within the limit (A797).",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.search.id);
          final whole = shownOf(tester, _idle);

          backend.write(ChatState.search.id, [
            FromAgent(
              id: 'mail',
              at: DateTime(2026, 11, 6, 14, 20),
              text: 'approved: A24 at 2ab2ed0300c8',
              terminal: 't5',
            ),
          ]);
          await deliver(tester);
          await tester.pump(midMotion);
          final folding = shownOf(tester, _idle);
          final moved = midMotion + await settle(tester);

          expect(folding, inExclusiveRange(0, whole));
          expect(moved, lessThanOrEqualTo(motionLimit));
          expect(inThread(_idle), findsNothing);
        },
      );

      testWidgets('when midnight passes, '
          'then its line says it compacted yesterday (A797).', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        final today = inRun(_idle).evaluate().length;

        await tester.pump(const Duration(hours: 9, minutes: 30));

        expect(today, 1);
        expect(
          inRun('Yesterday · Compacted after 50 min idle · 212k → 31k'),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    'Given Search at rest, compacted twice after its reply with nothing between, '
    'when the chat opens, '
    'then the two rest as one run, on the later (A797).',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              ...messages(1),
              Compaction(
                id: 'compact',
                at: DateTime(2026, 11, 6, 13, 40),
                cause: CompactionCause.you,
              ),
              Compaction(
                id: 'again',
                at: DateTime(2026, 11, 6, 14, 13),
                cause: CompactionCause.you,
              ),
            ],
          },
        ),
      );

      await showChat(tester, ChatState.search.id);

      expect(
        standing(tester, [
          '13:40 · Compacted by you',
          '14:13 · Compacted by you',
        ]),
        ['14:13 · Compacted by you'],
      );
    },
  );

  group(
    'Given Search with 40 messages and a run of five calls after them, open,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              ...messages(40),
              for (var n = 1; n <= 5; n++) bash('$n', 'make $n'),
            ],
          },
        );
      });

      /// Opens the chat and its run, at the thread's foot.
      Future<void> openAtTheFoot(WidgetTester tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await clickLine(tester, 'make 5');
      }

      /// Opens the chat and its run, then scrolls up until the run is below the
      /// view, near enough to stand as it was opened.
      Future<void> readFurtherUp(WidgetTester tester) async {
        await openAtTheFoot(tester);
        await tester.drag(find.byType(ThreadView), const Offset(0, 200));
        await settle(tester);
      }

      /// Compacts its agent as the window filled at 14:13, from 567k to 117k.
      Future<void> compact(WidgetTester tester) async {
        backend.write(ChatState.search.id, [
          Compaction(
            id: 'compact',
            at: DateTime(2026, 11, 6, 14, 13),
            cause: CompactionCause.fullWindow,
            before: 567000,
            after: 117000,
          ),
        ]);
        await deliver(tester);
        await settle(tester);
      }

      testWidgets("when it compacts as you read the run at the thread's foot, "
          'then the run is open still, the compaction its last step (A797).', (
        tester,
      ) async {
        await openAtTheFoot(tester);

        await compact(tester);

        expect(
          standing(tester, [
            for (var n = 1; n <= 5; n++) 'make $n',
            _filled,
            '1 more',
            '2 more',
          ]),
          ['2 more', 'make 3', 'make 4', 'make 5', _filled],
        );
      });

      testWidgets(
        "when it compacts as you read the run at the thread's foot, "
        'then what stands over the run, and its last step, keep their places (A797).',
        (tester) async {
          await openAtTheFoot(tester);
          final over = bubbleRect(tester, 'Message 40');
          final foot = tester.getRect(inRun('make 5')).bottom;

          await compact(tester);

          expect(bubbleRect(tester, 'Message 40'), over);
          expect(tester.getRect(inRun(_filled)).bottom, moreOrLessEquals(foot));
        },
      );

      testWidgets('when you read further up and it compacts, '
          'then what you read stays where it is (A797).', (tester) async {
        await readFurtherUp(tester);
        final before = bubbleRect(tester, 'Message 35');

        await compact(tester);

        expect(bubbleRect(tester, 'Message 35'), before);
      });

      testWidgets(
        'when you read further up, it compacts and you come back to the end, '
        'then the run is open still, the compaction its last step (A797).',
        (tester) async {
          await readFurtherUp(tester);
          await compact(tester);

          jumpToEnd(tester);
          await tester.pump();
          await settle(tester);

          expect(
            standing(tester, [for (var n = 1; n <= 5; n++) 'make $n', _filled]),
            ['make 3', 'make 4', 'make 5', _filled],
          );
        },
      );
    },
  );

  group(
    'Given Design pages at work, its run of two calls folded into the line of what its agent does now,',
    () {
      const lines = ['cmdr agent ls', 'cmdr agent send prototyper', _filled];
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 10),
                text: 'Draw the Projects view.',
              ),
              bash('ls', 'cmdr agent ls'),
              bash('send', 'cmdr agent send prototyper'),
            ],
          },
        );
      });

      /// Compacts its agent as the window filled at 14:13, from 567k to 117k.
      Future<void> compact(WidgetTester tester) async {
        backend.write(ChatState.designPages.id, [
          Compaction(
            id: 'compact',
            at: DateTime(2026, 11, 6, 14, 13),
            cause: CompactionCause.fullWindow,
            before: 567000,
            after: 117000,
          ),
        ]);
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();
      }

      testWidgets('when it compacts as the window fills, '
          'then nothing comes to show over that line (A797).', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        await compact(tester);

        expect(standing(tester, lines), isEmpty);
      });

      testWidgets(
        'when it compacts as the window fills, and that line is clicked, '
        'then the compaction stands after the two calls (A797).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await compact(tester);

          await clickLiveLine(tester);

          expect(standing(tester, lines), lines);
        },
      );
    },
  );

  group(
    'Given the coordinator whose fill holds its run of ten calls, compacted as the window filled after the sixth, the first two a rest,',
    () {
      late FilledChats backend;

      setUp(() {
        final [go, ...calls, done, _, _] = tenCallsThread();
        // A compaction bounds a run's places (S238), so those after it are
        // another run's.
        final after = [
          for (var n = 7; n <= 10; n++)
            ToolCall(
              id: 'call-$n',
              at: calls[n - 1].at,
              runId: 'call-7',
              runAt: n - 7,
              name: 'Bash',
              summary: 'Check part $n.',
            ),
        ];
        final compaction = Compaction(
          id: 'compact',
          at: calls[5].at.add(const Duration(seconds: 30)),
          cause: CompactionCause.fullWindow,
        );
        backend =
            FilledChats(
                chats: [ChatState.search, quietCoordinator],
                threads: {
                  quietCoordinator.id: [
                    go,
                    ...calls.take(6),
                    compaction,
                    ...after,
                    done,
                  ],
                },
                turnSize: 1,
                pageSize: 40,
              )
              ..fills[quietCoordinator.id] = ThreadPage(
                items: [
                  go,
                  RunRest(
                    id: 'rest:call-1',
                    at: calls.first.at,
                    count: 2,
                    firstId: 'call-1',
                    runId: 'call-1',
                    runAt: 0,
                    wholeAt: '3',
                    lead: const PageLead(yours: true, turnEnded: false),
                  ),
                  ...calls.getRange(2, 6),
                  compaction,
                  ...after,
                ],
                lead: const PageLead(yours: true, turnEnded: true),
              );
      });

      testWidgets(
        'when its run is opened, '
        'then its last four calls show, and ⋯ counts the other six and the compaction (A797).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);

          await tester.tap(callLine(10));
          await settle(tester);

          expect(
            [
              for (var n = 1; n <= 10; n++) callLine(n).evaluate().length,
              find.text('7 more').evaluate().length,
            ],
            [0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1],
          );
        },
      );

      testWidgets(
        'when its run is opened and the rest shown, '
        'then the compaction stands between the sixth call and the seventh, each call once (A797).',
        (tester) async {
          setWindowSize(tester, tallWindow);
          await startOnSearch(tester, backend);
          await openFromRow(tester, quietCoordinator.id);
          await tester.tap(callLine(10));
          await settle(tester);

          await tester.tap(find.text('7 more'));
          await settle(tester);

          final compacted = tester.getRect(
            find.descendant(
              of: find.byType(InfoRun),
              matching: findGlyph(Glyphs.compact),
            ),
          );
          expect([
            for (var n = 1; n <= 10; n++) callLine(n).evaluate().length,
          ], List.filled(10, 1));
          expect(
            [
              for (var n = 1; n <= 10; n++)
                tester.getRect(callLine(n)).center.dy < compacted.center.dy,
            ],
            [for (var n = 1; n <= 10; n++) n <= 6],
          );
        },
      );
    },
  );

  testWidgets(
    'Given Search at rest after a run of 1,000 calls, compacted as the window filled after every hundredth, '
    'when the chat opens, '
    'then one line is built of it (A797).',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              for (var n = 1; n <= 1000; n++) ...[
                bash('$n', 'make $n'),
                if (n % 100 == 0)
                  Compaction(
                    id: 'compact-$n',
                    at: DateTime(2026, 11, 6, 14, 13),
                    cause: CompactionCause.fullWindow,
                  ),
              ],
            ],
          },
          pageSize: 1010,
        ),
      );

      await showChat(tester, ChatState.search.id);

      expect(find.byType(InfoLine, skipOffstage: false), findsOneWidget);
    },
  );
}
