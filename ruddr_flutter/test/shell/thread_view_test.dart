import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/thread_pages.dart';

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// Where the message that holds [text] is drawn: your bubble, or the
/// agent's words on the page.
Rect bubbleRect(WidgetTester tester, String text) =>
    tester.getRect(messageOf(text));

/// How tall the piece of the thread nearest [text] shows as it opens or
/// folds: a line in its run, or else the bubble or run it is in.
double shownOf(WidgetTester tester, String text) => tester
    .getSize(
      find
          .ancestor(of: inThread(text), matching: find.byType(SizeTransition))
          .first,
    )
    .height;

/// Checks that the last bubble sits at the foot with a small inset.
void expectAtThreadEnd(WidgetTester tester, String text) {
  final thread = tester.getRect(find.byType(ThreadView));
  final bubble = bubbleRect(tester, text);
  expect(bubble.bottom, lessThan(thread.bottom));
  expect(thread.bottom - bubble.bottom, lessThan(bubble.height));
}

/// Whether a fold or arrival in the thread is still in progress.
bool threadMoves(WidgetTester tester) => tester
    .widgetList<SizeTransition>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(SizeTransition),
      ),
    )
    .any((transition) => transition.sizeFactor.status.isAnimating);

/// Takes the thread straight back to its end, as a scrollbar's drag does.
void jumpToEnd(WidgetTester tester) {
  final position = tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        ),
      )
      .position;
  position.jumpTo(position.minScrollExtent);
}

/// Opens [chat] and waits for its thread to come in and the chat to fade in.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// [count] of your messages, `Message 1` the oldest, a minute apart.
List<ThreadItem> messages(int count) => [
  for (var n = 1; n <= count; n++)
    YourMessage(
      id: 'm$n',
      at: DateTime(2026, 11, 6, 12).add(Duration(minutes: n)),
      text: 'Message $n',
    ),
];

/// A call the agent made with Bash, at 14:12.
ToolCall bash(String id, String command) => ToolCall(
  id: id,
  at: DateTime(2026, 11, 6, 14, 12),
  name: 'Bash',
  summary: command,
);

/// A backend whose pages wait for the test to let them through, as a slow
/// server's do.
class SlowPages extends FakeBackend {
  SlowPages({super.chats, super.threads, super.pageSize});

  final _waiting = <Completer<void>>[];

  /// How many pages were asked for.
  var asked = 0;

  /// Whether pages go through as soon as they are asked for.
  var flowing = true;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    asked++;
    final page = await super.page(chat, before: before);
    if (!flowing) {
      final gate = Completer<void>();
      _waiting.add(gate);
      await gate.future;
    }
    return page;
  }

  /// Lets every page held so far through.
  void letThrough() {
    for (final gate in _waiting) {
      gate.complete();
    }
    _waiting.clear();
  }
}

void main() {
  testWidgets('Given an unfilled thread followed by an overlapping page, '
      'when that page adds no new ids but has another cursor, '
      'then the earlier history is still loaded.', (tester) async {
    final chat = ChatState.search;
    final latest = YourMessage(
      id: 'latest',
      at: DateTime(2026, 11, 6),
      text: 'Latest',
    );
    final earlier = YourMessage(
      id: 'earlier',
      at: DateTime(2026, 11, 5),
      text: 'Earlier',
    );
    final backend = CursorPages(
      chats: [chat],
      pages: {
        null: ThreadPage(items: [latest], before: 'overlap'),
        'overlap': ThreadPage(items: [latest], before: 'last'),
        'last': ThreadPage(items: [earlier]),
      },
    );
    await pumpApp(tester, backend: backend);

    await showChat(tester, chat.id);
    await tester.pumpAndSettle();

    expect(inThread('Earlier'), findsOneWidget);
  });

  testWidgets('Given an unfilled thread followed by an empty page, '
      'when that page has another cursor, '
      'then the earlier history is still loaded.', (tester) async {
    final chat = ChatState.search;
    final latest = YourMessage(
      id: 'latest',
      at: DateTime(2026, 11, 6),
      text: 'Latest',
    );
    final earlier = YourMessage(
      id: 'earlier',
      at: DateTime(2026, 11, 5),
      text: 'Earlier',
    );
    final backend = CursorPages(
      chats: [chat],
      pages: {
        null: ThreadPage(items: [latest], before: 'empty'),
        'empty': const ThreadPage(items: [], before: 'last'),
        'last': ThreadPage(items: [earlier]),
      },
    );
    await pumpApp(tester, backend: backend);

    await showChat(tester, chat.id);
    await tester.pumpAndSettle();

    expect(inThread('Earlier'), findsOneWidget);
  });

  testWidgets('Given a live run of five calls, '
      'when its ⋯ is tapped, '
      'then all five lines show.', (tester) async {
    setReducedMotion(tester);
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          for (var i = 1; i <= 5; i++) bash('call-$i', 'call $i'),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    await tester.tap(find.byTooltip('Show the rest'));
    await tester.pump();

    for (var i = 1; i <= 5; i++) {
      expect(inThread('call $i'), findsOneWidget);
    }
    expect(find.byTooltip('Show the rest'), findsNothing);
  });

  group('Given a live run of five calls opened from its ⋯,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            for (var i = 1; i <= 5; i++) bash('call-$i', 'call $i'),
          ],
        },
      );
    });

    Future<void> openFromItsRest(WidgetTester tester) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await tester.tap(find.byTooltip('Show the rest'));
      await tester.pump();
    }

    testWidgets('when a call arrives, '
        'then all six lines show.', (tester) async {
      await openFromItsRest(tester);

      backend.write(ChatState.designPages.id, [bash('call-6', 'call 6')]);
      await deliver(tester);
      await settle(tester);

      for (var i = 1; i <= 6; i++) {
        expect(inThread('call $i'), findsOneWidget);
      }
    });

    testWidgets('when the agent stops working, '
        'then all five lines still show.', (tester) async {
      await openFromItsRest(tester);

      backend.chats = ChatState.atRest;
      await deliver(tester);
      await settle(tester);

      for (var i = 1; i <= 5; i++) {
        expect(inThread('call $i'), findsOneWidget);
      }
    });

    testWidgets('when one of its lines is tapped, '
        'then it passes its last four lines again.', (tester) async {
      await openFromItsRest(tester);

      await tester.tap(inThread('call 3'));
      await tester.pump();
      await settle(tester);

      expect(inThread('call 1'), findsNothing);
      for (var i = 2; i <= 5; i++) {
        expect(inThread('call $i'), findsOneWidget);
      }
    });
  });

  testWidgets('Given an agent at work whose run of five calls has its '
      'thinking among them, '
      'when the chat opens, '
      'then ⋯ counts the one call it stands for.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          bash('call-1', 'call 1'),
          bash('call-2', 'call 2'),
          Thinking(id: 'think', at: DateTime(2026, 11, 6, 14, 12)),
          bash('call-3', 'call 3'),
          bash('call-4', 'call 4'),
          bash('call-5', 'call 5'),
        ],
      },
    );
    await pumpApp(tester, backend: backend);

    await showChat(tester, ChatState.designPages.id);

    expect(inThread('1 more'), findsOneWidget);
  });

  testWidgets('Given a live run ending on thinking with words, '
      'when that passing line is tapped, '
      'then its words stay folded.', (tester) async {
    setReducedMotion(tester);
    final chat = ChatState.designPages;
    final backend = FakeBackend(
      chats: [chat],
      threads: {
        chat.id: [
          bash('call', 'call'),
          Thinking(
            id: 'thought',
            at: DateTime(2026, 11, 6),
            text: 'First line.\nSecond line.',
          ),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, chat.id);

    await tester.tap(inThread('Thinking'));
    await tester.pump();

    expect(inThread('First line.\nSecond line.'), findsNothing);
  });

  testWidgets('Given an open run at an older-page boundary, '
      'when older calls extend that run, '
      'then its visible lines stay open and keep their positions.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final chat = ChatState.search;
    final backend = HeldThreadPages(
      chats: [chat],
      newest: ThreadPage(
        items: [for (var i = 4; i <= 8; i++) bash('call-$i', 'call $i')],
        before: 'older',
      ),
      older: ThreadPage(
        items: [for (var i = 1; i <= 3; i++) bash('call-$i', 'call $i')],
      ),
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, chat.id);
    await tester.tap(inThread('call 8'));
    await tester.pump();
    final before = tester.getRect(inThread('call 6'));

    backend.releaseOlder.complete();
    await deliver(tester);

    expect(inThread('call 6'), findsOneWidget);
    expect(tester.getRect(inThread('call 6')), before);
  });

  testWidgets('Given a live run from a previously opened resting run, '
      'when the agent stops, '
      'then it folds into its last line.', (tester) async {
    setReducedMotion(tester);
    final idle = ChatState.search;
    final backend = FakeBackend(
      chats: [idle],
      threads: {
        idle.id: [for (var i = 1; i <= 4; i++) bash('call-$i', 'call $i')],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, idle.id);
    await tester.tap(inThread('call 4'));
    await tester.pump();
    backend.chats = [idle.copyWith(state: AgentState.working, running: true)];
    await deliver(tester);

    backend.chats = [idle];
    await deliver(tester);

    expect(inThread('call 1'), findsNothing);
    expect(inThread('call 4'), findsOneWidget);
  });

  testWidgets('Given an agent bubble straddling an older-page boundary, '
      'when the earlier block loads, '
      'then the block being read stays in the same place.', (tester) async {
    setReducedMotion(tester);
    final chat = ChatState.search;
    final at = DateTime(2026, 11, 6, 14, 29);
    final backend = HeldThreadPages(
      chats: [chat],
      newest: ThreadPage(
        items: [
          AgentMessage(
            id: 'later',
            messageId: 'reply',
            at: at,
            text: 'Last paragraph.',
          ),
        ],
        before: 'older',
      ),
      older: ThreadPage(
        items: [
          AgentMessage(
            id: 'earlier',
            messageId: 'reply',
            at: at,
            text: 'First paragraph.',
          ),
        ],
      ),
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, chat.id);
    final before = tester.getRect(inThread('Last paragraph.'));

    backend.releaseOlder.complete();
    await deliver(tester);

    expect(tester.getRect(inThread('Last paragraph.')), before);
  });

  testWidgets('Given an agent bubble straddling an older-page boundary, '
      'when the earlier block loads, '
      'then it shows at once instead of opening in.', (tester) async {
    final chat = ChatState.search;
    final at = DateTime(2026, 11, 6, 14, 29);
    final backend = HeldThreadPages(
      chats: [chat],
      newest: ThreadPage(
        items: [
          AgentMessage(
            id: 'later',
            messageId: 'reply',
            at: at,
            text: 'Last paragraph.',
          ),
        ],
        before: 'older',
      ),
      older: ThreadPage(
        items: [
          AgentMessage(
            id: 'earlier',
            messageId: 'reply',
            at: at,
            text: 'First paragraph.',
          ),
        ],
      ),
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, chat.id);

    backend.releaseOlder.complete();
    await deliver(tester);

    expect(inThread('First paragraph.'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('Given Search\'s thread at the drawing\'s size,', () {
    testWidgets('when the chat opens, '
        'then your message\'s bubble ends at the column\'s right edge.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await showChat(tester, ChatState.search.id);

      final column = tester.getRect(find.byType(BubbleView).first);
      final bubble = bubbleRect(
        tester,
        'Next: the empty state for Search. This is how it looks today.',
      );
      expect(bubble.right, column.right);
    });

    testWidgets('when the chat opens, '
        'then the agent\'s reply starts at the column\'s left edge.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await showChat(tester, ChatState.search.id);

      final column = tester.getRect(find.byType(BubbleView).first);
      final bubble = bubbleRect(tester, ChatState.searchReply);
      expect(bubble.left, column.left);
    });

    testWidgets('when the chat opens, '
        'then the agent\'s reply takes the column\'s whole width.', (
      tester,
    ) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await showChat(tester, ChatState.search.id);

      final column = tester.getRect(find.byType(BubbleView).first);
      final reply = bubbleRect(tester, ChatState.searchReply);
      expect((reply.left, reply.right), (column.left, column.right));
    });

    testWidgets('when the chat opens, '
        'then its column and Send start on whole pixels.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await showChat(tester, ChatState.search.id);

      final edges = [
        tester.getRect(find.byType(BubbleView).first).left,
        tester.getRect(find.byType(SendButton)).left,
      ];
      expect(edges, [for (final edge in edges) edge.roundToDouble()]);
    });
  });

  // One of the two widths leaves the chat an odd number of pixels wider than
  // its column, which halving puts on half a pixel.
  group('Given Search\'s thread a pixel wider than the drawing\'s size,', () {
    testWidgets('when the chat opens, '
        'then its column and Send start on whole pixels.', (tester) async {
      setWindowSize(
        tester,
        Size(desktopDrawing.width + 1, desktopDrawing.height),
      );
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await showChat(tester, ChatState.search.id);

      final edges = [
        tester.getRect(find.byType(BubbleView).first).left,
        tester.getRect(find.byType(SendButton)).left,
      ];
      expect(edges, [for (final edge in edges) edge.roundToDouble()]);
    });
  });

  testWidgets('Given Search\'s thread, '
      'when the chat opens, '
      'then the time the agent\'s reply came stands over its bubble.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );

    await showChat(tester, ChatState.search.id);

    final label = tester.getRect(inThread('14:29'));
    final bubble = bubbleRect(tester, ChatState.searchReply);
    expect(label.bottom, lessThanOrEqualTo(bubble.top));
    expect(label.left, greaterThan(bubble.left));
  });

  testWidgets('Given Search\'s thread, '
      'when the chat opens, '
      'then the time your message went stands over its bubble.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );

    await showChat(tester, ChatState.search.id);

    final label = tester.getRect(inThread('14:10'));
    final bubble = bubbleRect(
      tester,
      'Next: the empty state for Search. This is how it looks today.',
    );
    expect(label.bottom, lessThanOrEqualTo(bubble.top));
    expect(label.right, lessThan(bubble.right));
  });

  testWidgets('Given the agent\'s reply written in two blocks, '
      'when the chat opens, '
      'then both blocks show in one bubble.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            AgentMessage(
              id: 'one',
              at: DateTime(2026, 11, 6, 14, 29),
              messageId: 'reply',
              text: 'Two layouts are ready.',
            ),
            AgentMessage(
              id: 'two',
              at: DateTime(2026, 11, 6, 14, 29),
              messageId: 'reply',
              text: 'Your call.',
            ),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    expect(
      bubbleRect(tester, 'Your call.'),
      bubbleRect(tester, 'Two layouts are ready.'),
    );
  });

  group('Given Search\'s thread open,', () {
    testWidgets('when another block of the agent\'s reply arrives, '
        'then its bubble starts growing to hold it.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final before = bubbleRect(tester, ChatState.searchReply);

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 30),
          messageId: 'search-reply',
          text: 'Both are in the page.',
        ),
      ]);
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final during = bubbleRect(tester, ChatState.searchReply);
      await settle(tester);
      final after = bubbleRect(tester, ChatState.searchReply);

      expect(moving, isTrue);
      expect(during.height, inExclusiveRange(before.height, after.height));
    });

    testWidgets('when another block of the agent\'s reply arrives, '
        'then within the limit its bubble holds both blocks.', (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 30),
          messageId: 'search-reply',
          text: 'Both are in the page.',
        ),
      ]);
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        bubbleRect(tester, 'Both are in the page.'),
        bubbleRect(tester, ChatState.searchReply),
      );
    });

    testWidgets('when your message arrives, '
        'then it starts opening in at the end as the thread glides up.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final replyBefore = bubbleRect(tester, ChatState.searchReply);

      backend.write(ChatState.search.id, [
        YourMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B it is.',
        ),
      ]);
      await deliver(tester);
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final shown = shownOf(tester, 'B it is.');
      final replyDuring = bubbleRect(tester, ChatState.searchReply);
      await settle(tester);
      final full = shownOf(tester, 'B it is.');
      final replyAfter = bubbleRect(tester, ChatState.searchReply);

      expect(moving, isTrue);
      expect(shown, inExclusiveRange(0, full));
      expect(
        replyDuring.top,
        inExclusiveRange(replyAfter.top, replyBefore.top),
      );
    });

    testWidgets('when your message arrives, '
        'then within the limit it ends the thread under the agent\'s reply.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      backend.write(ChatState.search.id, [
        YourMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B it is.',
        ),
      ]);
      await deliver(tester);
      final moved = await settle(tester);

      final thread = tester.getRect(find.byType(ThreadView));
      final yours = bubbleRect(tester, 'B it is.');
      // Its piece, its time over its bubble, a gap under the reply as
      // wide as the room under it.
      final piece = tester.getRect(
        find.ancestor(
          of: inThread('B it is.'),
          matching: find.byType(BubbleView),
        ),
      );
      expect(moved, lessThanOrEqualTo(motionLimit));
      expectAtThreadEnd(tester, 'B it is.');
      expect(
        piece.top,
        bubbleRect(tester, ChatState.searchReply).bottom +
            (thread.bottom - yours.bottom),
      );
    });
  });

  group('Given a run of five calls the agent finished,', () {
    testWidgets('when the chat opens, '
        'then the run rests on its last line.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await showChat(tester, ChatState.search.id);

      expect(inThread('cmdr agent send reviewer'), findsOneWidget);
      expect(inThread('cmdr agent ls'), findsNothing);
      expect(inThread('cmdr agent start reviewer'), findsNothing);
    });

    testWidgets('when the chat opens, '
        'then the run\'s line shows it opens.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      await showChat(tester, ChatState.search.id);

      expect(findGlyph(Glyphs.chevronRight), findsOneWidget);
    });
  });

  group('Given a resting run of five calls,', () {
    testWidgets('when its line is tapped, '
        'then the line before it starts opening above it.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await showChat(tester, ChatState.search.id);

      await tester.tap(inThread('cmdr agent send reviewer'));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final shown = shownOf(tester, 'cmdr agent start reviewer');
      await settle(tester);
      final full = shownOf(tester, 'cmdr agent start reviewer');

      expect(moving, isTrue);
      expect(shown, inExclusiveRange(0, full));
    });

    testWidgets('when its line is tapped, '
        'then within the limit it shows its last four lines and ⋯ for the '
        'rest.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await showChat(tester, ChatState.search.id);

      await tester.tap(inThread('cmdr agent send reviewer'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(inThread('cmdr agent ls'), findsNothing);
      for (final command in [
        'cmdr agent start prototyper --worktree search-empty-state',
        'cmdr agent send prototyper',
        'cmdr agent start reviewer',
        'cmdr agent send reviewer',
      ]) {
        expect(inThread(command), findsOneWidget);
      }
      expect(find.byTooltip('Show the rest'), findsOneWidget);
    });

    testWidgets('when its line is tapped, '
        'then ⋯ stands above the four lines.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await showChat(tester, ChatState.search.id);

      await tester.tap(inThread('cmdr agent send reviewer'));
      await tester.pump();
      await settle(tester);

      expect(
        tester.getRect(find.byTooltip('Show the rest')).bottom,
        lessThan(
          tester
              .getRect(
                inThread(
                  'cmdr agent start prototyper --worktree search-empty-state',
                ),
              )
              .top,
        ),
      );
    });
  });

  group('Given an open run of five calls,', () {
    testWidgets('when ⋯ is tapped, '
        'then all five lines show.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await tester.tap(inThread('cmdr agent send reviewer'));
      await tester.pump();
      await settle(tester);

      await tester.tap(find.byTooltip('Show the rest'));
      await tester.pump();
      await settle(tester);

      expect(inThread('cmdr agent ls'), findsOneWidget);
      expect(find.byTooltip('Show the rest'), findsNothing);
    });

    testWidgets('when one of its lines is tapped, '
        'then the lines before the last start folding away.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await tester.tap(inThread('cmdr agent send reviewer'));
      await tester.pump();
      await settle(tester);
      final full = shownOf(tester, 'cmdr agent start reviewer');

      await tester.tap(inThread('cmdr agent send prototyper'));
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);
      final shown = shownOf(tester, 'cmdr agent start reviewer');

      expect(moving, isTrue);
      expect(shown, inExclusiveRange(0, full));
    });

    testWidgets('when one of its lines is tapped, '
        'then within the limit it rests on its last line again.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await tester.tap(inThread('cmdr agent send reviewer'));
      await tester.pump();
      await settle(tester);

      await tester.tap(inThread('cmdr agent send prototyper'));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(inThread('cmdr agent send prototyper'), findsNothing);
      expect(inThread('cmdr agent send reviewer'), findsOneWidget);
      expect(findGlyph(Glyphs.chevronRight), findsOneWidget);
    });
  });

  group('Given an agent at work whose run of four calls ends the thread,', () {
    testWidgets('when the chat opens, '
        'then the run shows its four lines.', (tester) async {
      final designThread = <ThreadItem>[
        YourMessage(
          id: 'ask',
          at: DateTime(2026, 11, 6, 14, 10),
          text: 'Draw the Projects view.',
        ),
        bash('ls', 'cmdr agent ls'),
        bash('start', 'cmdr agent start prototyper'),
        bash('send', 'cmdr agent send prototyper'),
        bash('status', 'cmdr agent status prototyper'),
      ];

      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.designPages.id: designThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      for (final command in [
        'cmdr agent ls',
        'cmdr agent start prototyper',
        'cmdr agent send prototyper',
        'cmdr agent status prototyper',
      ]) {
        expect(inThread(command), findsOneWidget);
      }
    });

    testWidgets('when a call arrives, '
        'then its line starts opening in at the run\'s end.', (tester) async {
      final designThread = <ThreadItem>[
        YourMessage(
          id: 'ask',
          at: DateTime(2026, 11, 6, 14, 10),
          text: 'Draw the Projects view.',
        ),
        bash('ls', 'cmdr agent ls'),
        bash('start', 'cmdr agent start prototyper'),
        bash('send', 'cmdr agent send prototyper'),
        bash('status', 'cmdr agent status prototyper'),
      ];

      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.designPages.id: designThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        bash('capture', 'cmdr agent capture prototyper'),
      ]);
      await deliver(tester);
      final moving = threadMoves(tester);
      await tester.pump(midMotion);
      final shown = shownOf(tester, 'cmdr agent capture prototyper');
      await tester.pump(motionLimit);
      final full = shownOf(tester, 'cmdr agent capture prototyper');

      expect(moving, isTrue);
      expect(threadMoves(tester), isFalse);
      expect(shown, inExclusiveRange(0, full));
      expect(
        tester.getRect(inThread('cmdr agent capture prototyper')).top,
        greaterThan(
          tester.getRect(inThread('cmdr agent status prototyper')).top,
        ),
      );
    });

    testWidgets('when a call arrives, '
        'then within the limit the oldest of the four has gone into ⋯.', (
      tester,
    ) async {
      final designThread = <ThreadItem>[
        YourMessage(
          id: 'ask',
          at: DateTime(2026, 11, 6, 14, 10),
          text: 'Draw the Projects view.',
        ),
        bash('ls', 'cmdr agent ls'),
        bash('start', 'cmdr agent start prototyper'),
        bash('send', 'cmdr agent send prototyper'),
        bash('status', 'cmdr agent status prototyper'),
      ];

      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.designPages.id: designThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        bash('capture', 'cmdr agent capture prototyper'),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(inThread('cmdr agent ls'), findsNothing);
      expect(find.byTooltip('Show the rest'), findsOneWidget);
    });

    testWidgets(
      'when the agent\'s reply arrives, '
      'then its lines start folding and the run rests on its last line within the limit.',
      (tester) async {
        final designThread = <ThreadItem>[
          YourMessage(
            id: 'ask',
            at: DateTime(2026, 11, 6, 14, 10),
            text: 'Draw the Projects view.',
          ),
          bash('ls', 'cmdr agent ls'),
          bash('start', 'cmdr agent start prototyper'),
          bash('send', 'cmdr agent send prototyper'),
          bash('status', 'cmdr agent status prototyper'),
        ];

        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.designPages.id: designThread},
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.write(ChatState.designPages.id, [
          AgentMessage(
            id: 'reply',
            at: DateTime(2026, 11, 6, 14, 20),
            messageId: 'reply',
            text: 'Drawing the Projects view.',
          ),
        ]);
        await deliver(tester);
        final folding = tester
            .widget<SizeTransition>(
              find
                  .ancestor(
                    of: inThread('cmdr agent ls'),
                    matching: find.byType(SizeTransition),
                  )
                  .first,
            )
            .sizeFactor
            .status;
        await tester.pump(motionLimit);
        await tester.pump();

        expect(folding, AnimationStatus.reverse);
        expect(threadMoves(tester), isFalse);
        expect(inThread('cmdr agent ls'), findsNothing);
        expect(inThread('cmdr agent status prototyper'), findsOneWidget);
        expect(findGlyph(Glyphs.chevronRight), findsOneWidget);
      },
    );

    testWidgets(
      'when the agent stops working, '
      'then its lines start folding and the run rests on its last line within the limit.',
      (tester) async {
        final designThread = <ThreadItem>[
          YourMessage(
            id: 'ask',
            at: DateTime(2026, 11, 6, 14, 10),
            text: 'Draw the Projects view.',
          ),
          bash('ls', 'cmdr agent ls'),
          bash('start', 'cmdr agent start prototyper'),
          bash('send', 'cmdr agent send prototyper'),
          bash('status', 'cmdr agent status prototyper'),
        ];

        final backend = FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.designPages.id: designThread},
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = ChatState.atRest;
        await deliver(tester);
        final folding = tester
            .widget<SizeTransition>(
              find
                  .ancestor(
                    of: inThread('cmdr agent ls'),
                    matching: find.byType(SizeTransition),
                  )
                  .first,
            )
            .sizeFactor
            .status;
        await settle(tester);

        expect(folding, AnimationStatus.reverse);
        expect(threadMoves(tester), isFalse);
        expect(inThread('cmdr agent ls'), findsNothing);
        expect(inThread('cmdr agent status prototyper'), findsOneWidget);
      },
    );
  });

  testWidgets(
    'Given an agent at work whose run ends the thread and a tap on a passing line, '
    'when the agent stops working, '
    'then the run rests on its last line all the same.',
    (tester) async {
      final designThread = <ThreadItem>[
        YourMessage(
          id: 'ask',
          at: DateTime(2026, 11, 6, 14, 10),
          text: 'Draw the Projects view.',
        ),
        bash('ls', 'cmdr agent ls'),
        bash('start', 'cmdr agent start prototyper'),
        bash('send', 'cmdr agent send prototyper'),
        bash('status', 'cmdr agent status prototyper'),
      ];

      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.designPages.id: designThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await tester.tap(inThread('cmdr agent send prototyper'));
      await tester.pump();

      backend.chats = ChatState.atRest;
      await deliver(tester);
      await settle(tester);

      expect(inThread('cmdr agent ls'), findsNothing);
      expect(inThread('cmdr agent status prototyper'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a run opened to all five lines before a later working turn ended, '
    'when it is opened, '
    'then it shows its last four lines and ⋯ for the rest.',
    (tester) async {
      final designThread = <ThreadItem>[
        YourMessage(
          id: 'ask',
          at: DateTime(2026, 11, 6, 14, 10),
          text: 'Draw the Projects view.',
        ),
        bash('ls', 'cmdr agent ls'),
        bash('start', 'cmdr agent start prototyper'),
        bash('send', 'cmdr agent send prototyper'),
        bash('status', 'cmdr agent status prototyper'),
      ];

      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.designPages.id: [
            ...designThread,
            bash('capture', 'cmdr agent capture prototyper'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await tester.tap(inThread('cmdr agent capture prototyper'));
      await tester.pump();
      await settle(tester);
      await tester.tap(find.byTooltip('Show the rest'));
      await tester.pump();
      await tester.pump(motionLimit);
      backend.chats = ChatState.chats;
      await deliver(tester);
      await tester.pump(motionLimit);
      backend.chats = ChatState.atRest;
      await deliver(tester);
      await settle(tester);

      await tester.tap(inThread('cmdr agent capture prototyper'));
      await tester.pump();
      await settle(tester);

      expect(inThread('cmdr agent ls'), findsNothing);
      expect(find.byTooltip('Show the rest'), findsOneWidget);
    },
  );

  testWidgets('Given an agent at work thinking with words, '
      'when the chat opens, '
      'then its line quotes the thinking\'s first line.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            Thinking(
              id: 'think',
              at: DateTime(2026, 11, 6, 14, 12),
              text: 'Two layouts, then.\nB reads better with one hand.',
            ),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.designPages.id);

    expect(inThread('Thinking'), findsOneWidget);
    expect(inThread('Two layouts, then.'), findsOneWidget);
  });

  group('Given an agent at work whose run, opened from its ⋯, ends on its '
      'thinking with words,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            for (var i = 1; i <= 4; i++) bash('call-$i', 'call $i'),
            Thinking(
              id: 'think',
              at: DateTime(2026, 11, 6, 14, 12),
              text: 'Two layouts, then.\nB reads better with one hand.',
            ),
          ],
        },
      );
    });

    // Its agent's face moves as it works, so the thread's folds tell when
    // it has settled.
    Future<void> openFromItsRest(WidgetTester tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await tester.tap(find.byTooltip('Show the rest'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
    }

    testWidgets('when the line is tapped, '
        'then the words start unfolding under it.', (tester) async {
      await openFromItsRest(tester);

      await tester.tap(inThread('Thinking'));
      await tester.pump();
      final moving = threadMoves(tester);

      expect(moving, isTrue);
    });

    testWidgets('when the line is tapped, '
        'then within the limit all its words show under it.', (tester) async {
      await openFromItsRest(tester);

      await tester.tap(inThread('Thinking'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final words = inThread(
        'Two layouts, then.\nB reads better with one hand.',
      );
      expect(threadMoves(tester), isFalse);
      expect(
        tester.getRect(words).top,
        greaterThan(tester.getRect(inThread('Thinking')).bottom),
      );
    });
  });

  testWidgets('Given an agent at work whose run, opened from its ⋯, ends on '
      'its thinking without words, '
      'when the line is tapped, '
      'then the run passes its last four lines again, with nothing to open.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            for (var i = 1; i <= 4; i++) bash('call-$i', 'call $i'),
            Thinking(id: 'think', at: DateTime(2026, 11, 6, 14, 12)),
          ],
        },
      ),
    );
    await showChat(tester, ChatState.designPages.id);
    await tester.tap(find.byTooltip('Show the rest'));
    await tester.pump();

    await tester.tap(inThread('Thinking'));
    await tester.pump();
    await settle(tester);

    expect(inThread('call 1'), findsNothing);
  });

  group('Given an agent at work thinking after a call,', () {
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
            Thinking(id: 'think', at: DateTime(2026, 11, 6, 14, 12)),
          ],
        },
      );
    });

    testWidgets('when its next call arrives, '
        'then the thinking line leaves the run.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        bash('start', 'cmdr agent start prototyper'),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(inThread('Thinking'), findsNothing);
      expect(inThread('cmdr agent ls'), findsOneWidget);
      expect(inThread('cmdr agent start prototyper'), findsOneWidget);
    });

    testWidgets('when you queue a message, '
        'then the thinking line still ends the run.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        YourMessage(
          id: 'later',
          at: DateTime(2026, 11, 6, 14, 13),
          text: 'And the empty state.',
          queued: true,
        ),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(inThread('Thinking'), findsOneWidget);
    });
  });

  testWidgets('Given an agent at work whose thread ends on its thinking, '
      'when its reply arrives, '
      'then the thinking line starts folding away.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          YourMessage(
            id: 'ask',
            at: DateTime(2026, 11, 6, 14, 10),
            text: 'Draw the Projects view.',
          ),
          Thinking(id: 'think', at: DateTime(2026, 11, 6, 14, 12)),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.write(ChatState.designPages.id, [
      AgentMessage(
        id: 'reply',
        at: DateTime(2026, 11, 6, 14, 20),
        messageId: 'reply',
        text: 'Drawing the Projects view.',
      ),
    ]);
    await deliver(tester);
    final folds = tester.widgetList<SizeTransition>(
      find.ancestor(
        of: inThread('Thinking'),
        matching: find.byType(SizeTransition),
      ),
    );

    expect(
      folds.map((fold) => fold.sizeFactor.status),
      contains(AnimationStatus.reverse),
    );
  });

  testWidgets('Given an agent at work whose thread ends on its thinking, '
      'when the agent stops working, '
      'then within the limit the thinking line has gone.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          YourMessage(
            id: 'ask',
            at: DateTime(2026, 11, 6, 14, 10),
            text: 'Draw the Projects view.',
          ),
          bash('ls', 'cmdr agent ls'),
          Thinking(id: 'think', at: DateTime(2026, 11, 6, 14, 12)),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.chats = ChatState.atRest;
    await deliver(tester);
    final moved = await settle(tester);

    expect(moved, lessThanOrEqualTo(motionLimit));
    expect(inThread('Thinking'), findsNothing);
    expect(inThread('cmdr agent ls'), findsOneWidget);
  });

  testWidgets('Given an agent at work whose long thread ends on its thinking, '
      'scrolled up from its end, '
      'when its next call arrives, '
      'then the thinking line still shows.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          ...messages(40),
          Thinking(id: 'think', at: DateTime(2026, 11, 6, 14, 12)),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);
    await tester.drag(find.byType(ThreadView), const Offset(0, 100));
    await settle(tester);

    backend.write(ChatState.designPages.id, [bash('ls', 'cmdr agent ls')]);
    await deliver(tester);
    await settle(tester);

    expect(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.text('Thinking', skipOffstage: false),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given a call, '
      'when the chat opens, '
      'then its line shows the tool and what it ran.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [bash('ls', 'cmdr agent ls')],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    final tool = tester.getRect(inThread('Bash'));
    final command = tester.getRect(inThread('cmdr agent ls'));
    expect(command.left, greaterThan(tool.right));
    expect(
      command.center.dy,
      moreOrLessEquals(tool.center.dy, epsilon: tool.height / 2),
    );
  });

  testWidgets('Given an artifact the agent published, '
      'when the chat opens, '
      'then its line shows its title.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            Artifact(
              id: 'page',
              at: DateTime(2026, 11, 6, 14, 20),
              title: 'Search: empty state',
            ),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    expect(inThread('Search: empty state'), findsOneWidget);
  });

  testWidgets('Given a notice from the agent\'s program, '
      'when the chat opens, '
      'then its line shows its words.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            Notice(
              id: 'notice',
              at: DateTime(2026, 11, 6, 14, 20),
              text: 'Interrupted by you',
            ),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    expect(inThread('Interrupted by you'), findsOneWidget);
  });

  testWidgets('Given a transcript line too large to read, '
      'when the chat opens, '
      'then its line says it is too large to show.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            TooLarge(id: 'large', at: DateTime(2026, 11, 6, 14, 20)),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    expect(inThread('Too large to show'), findsOneWidget);
  });

  testWidgets('Given a compaction you asked for between two messages, '
      'when the chat opens, '
      'then a marker between their bubbles says you compacted at 13:00.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            ...messages(1),
            Compaction(
              id: 'compact',
              at: DateTime(2026, 11, 6, 13),
              cause: CompactionCause.you,
            ),
            ...messages(2).skip(1),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    final line = tester.getRect(inThread('13:00 · Compacted by you'));
    expect(line.top, greaterThan(bubbleRect(tester, 'Message 1').bottom));
    expect(line.bottom, lessThan(bubbleRect(tester, 'Message 2').top));
  });

  testWidgets('Given a compaction at the full window, '
      'when the chat opens, '
      'then its marker says the window filled at 13:00.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            Compaction(
              id: 'compact',
              at: DateTime(2026, 11, 6, 13),
              cause: CompactionCause.fullWindow,
            ),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    expect(inThread('13:00 · Compacted as the window filled'), findsOneWidget);
  });

  testWidgets('Given calls, a compaction and more calls the agent finished, '
      'when the chat opens, '
      'then the compaction marker shows between the two resting runs.', (
    tester,
  ) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            bash('ls', 'cmdr agent ls'),
            bash('start', 'cmdr agent start prototyper'),
            Compaction(id: 'compact', at: DateTime(2026, 11, 6, 14, 13)),
            bash('send', 'cmdr agent send prototyper'),
            bash('status', 'cmdr agent status prototyper'),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.search.id);

    final line = tester.getRect(inThread('14:13 · Compacted'));
    expect(
      line.top,
      greaterThan(
        tester.getRect(inThread('cmdr agent start prototyper')).bottom,
      ),
    );
    expect(
      line.bottom,
      lessThan(tester.getRect(inThread('cmdr agent status prototyper')).top),
    );
  });

  group('Given a thread of 200 messages read 10 a page,', () {
    testWidgets('when the chat opens, '
        'then its newest message ends the thread.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: messages(200)},
          pageSize: 10,
        ),
      );

      await showChat(tester, ChatState.search.id);

      expectAtThreadEnd(tester, 'Message 200');
    });

    testWidgets('when the chat opens, '
        'then only the pages it needs are read.', (tester) async {
      final backend = SlowPages(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(200)},
        pageSize: 10,
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.search.id);

      expect(backend.asked, lessThan(20));
    });

    testWidgets('when you scroll up to its start, '
        'then its first message shows.', (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: messages(200)},
          pageSize: 10,
        ),
      );
      await showChat(tester, ChatState.search.id);

      await tester.dragUntilVisible(
        inThread('Message 1'),
        find.byType(ThreadView),
        const Offset(0, 400),
        maxIteration: 200,
      );

      expect(inThread('Message 1'), findsOneWidget);
    });
  });

  testWidgets('Given a long thread scrolled up near the oldest page read, '
      'when the page before it comes in, '
      'then what\'s in view stays where it is.', (tester) async {
    final backend = SlowPages(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: messages(200)},
      pageSize: 10,
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    backend.flowing = false;
    final asked = backend.asked;
    for (var attempt = 0; attempt < 20 && backend.asked == asked; attempt++) {
      await tester.drag(find.byType(ThreadView), const Offset(0, 200));
      await tester.pump();
    }
    await settle(tester);
    final view = tester.getRect(find.byType(ThreadView));
    final shown = [
      for (var n = 1; n <= 200; n++)
        if (inThread('Message $n').evaluate().isNotEmpty &&
            view.contains(bubbleRect(tester, 'Message $n').center))
          'Message $n',
    ];
    final before = [for (final text in shown) bubbleRect(tester, text).top];

    backend.letThrough();
    await tester.pump();
    await tester.pump();

    expect(backend.asked, greaterThan(asked));
    expect(shown, isNotEmpty);
    expect([for (final text in shown) bubbleRect(tester, text).top], before);
  });

  testWidgets('Given a long thread scrolled up from its end, '
      'when your message arrives, '
      'then what\'s in view stays where it is.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: messages(40)},
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await tester.drag(find.byType(ThreadView), const Offset(0, 1300));
    await settle(tester);
    final before = bubbleRect(tester, 'Message 20');

    backend.write(ChatState.search.id, [
      YourMessage(
        id: 'new',
        at: DateTime(2026, 11, 6, 14, 31),
        text: 'B it is.',
      ),
    ]);
    await deliver(tester);
    await settle(tester);

    expect(bubbleRect(tester, 'Message 20'), before);
  });

  group(
    'Given a long thread scrolled up from its end, your message waiting,',
    () {
      testWidgets('when you scroll back to the end, '
          'then the message starts opening in there.', (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: messages(40)},
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.drag(find.byType(ThreadView), const Offset(0, 900));
        await settle(tester);
        backend.write(ChatState.search.id, [
          YourMessage(
            id: 'new',
            at: DateTime(2026, 11, 6, 14, 31),
            text: 'B it is.',
          ),
        ]);
        await deliver(tester);
        await settle(tester);

        jumpToEnd(tester);
        await tester.pump();
        await tester.pump(midMotion);
        final shown = shownOf(tester, 'B it is.');
        await settle(tester);
        final full = shownOf(tester, 'B it is.');

        expect(shown, inExclusiveRange(0, full));
      });

      testWidgets('when you scroll back to the end, '
          'then within the limit the message ends the thread.', (tester) async {
        final backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: messages(40)},
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.drag(find.byType(ThreadView), const Offset(0, 900));
        await settle(tester);
        backend.write(ChatState.search.id, [
          YourMessage(
            id: 'new',
            at: DateTime(2026, 11, 6, 14, 31),
            text: 'B it is.',
          ),
        ]);
        await deliver(tester);
        await settle(tester);

        jumpToEnd(tester);
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expectAtThreadEnd(tester, 'B it is.');
      });
    },
  );

  testWidgets('Given the agent\'s reply that came at 14:29 today, '
      'when midnight passes, '
      'then its bubble says it came yesterday.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );
    await showChat(tester, ChatState.search.id);

    await tester.pump(const Duration(hours: 9, minutes: 30));

    expect(
      find.descendant(
        of: find.ancestor(
          of: inThread(ChatState.searchReply),
          matching: find.byType(BubbleView),
        ),
        matching: find.text('Yesterday'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given Search\'s Allow? asked at 14:20 today beside your message alone, '
    'when midnight passes, '
    'then its card says it came yesterday.',
    (tester) async {
      final asking = ChatState.search.copyWith(
        approvals: [
          Approval(
            id: 'tests',
            summary: 'flutter test',
            requestedAt: DateTime(2026, 11, 6, 14, 20),
            tool: 'Bash',
          ),
        ],
      );
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [asking],
          threads: {
            ChatState.search.id: [ChatState.searchThread.first],
          },
        ),
      );
      await showChat(tester, ChatState.search.id);
      final before = inThread('14:20 · in Needs you').evaluate().length;

      await tester.pump(const Duration(hours: 9, minutes: 30));

      expect(before, 1);
      expect(inThread('Yesterday · in Needs you'), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search\'s agent stopped on an error at 14:30 today beside your message alone, '
    'when midnight passes, '
    'then its card says it stopped yesterday.',
    (tester) async {
      final stopped = Chat(
        id: ChatState.search.id,
        name: ChatState.search.name,
        project: ChatState.search.project,
        folder: ChatState.search.folder,
        seed: ChatState.search.seed,
        latest: ChatState.search.latest,
        latestAt: ChatState.search.latestAt,
        agentId: 't9',
        state: AgentState.stopped,
        stop: AgentStop.error,
        word: 'error',
        since: DateTime(2026, 11, 6, 14, 30),
        attention: '⏺ API Error: 500 Internal server error',
      );
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [stopped],
          threads: {
            ChatState.search.id: [ChatState.searchThread.first],
          },
        ),
      );
      await showChat(tester, ChatState.search.id);
      final before = inThread('14:30 · in Needs you').evaluate().length;

      await tester.pump(const Duration(hours: 9, minutes: 30));

      expect(before, 1);
      expect(inThread('Yesterday · in Needs you'), findsOneWidget);
    },
  );

  group('Given reduced motion,', () {
    testWidgets('when your message arrives in an open chat, '
        'then one frame shows it in full and nothing moves.', (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      backend.write(ChatState.search.id, [
        YourMessage(
          id: 'search-8',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B it is.',
        ),
      ]);
      await deliver(tester);

      expect(tester.hasRunningAnimations, isFalse);
      expectAtThreadEnd(tester, 'B it is.');
    });

    testWidgets('when a resting run is tapped, '
        'then one frame opens it and nothing moves.', (tester) async {
      setReducedMotion(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      await showChat(tester, ChatState.search.id);

      await tester.tap(inThread('cmdr agent send reviewer'));
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(inThread('cmdr agent start reviewer'), findsOneWidget);
    });
  });

  testWidgets('Given an Allow? beside only your message before midnight, '
      'when the app wakes the next day, '
      'then the card dates the request yesterday.', (tester) async {
    var now = DateTime(2026, 11, 6, 23, 59, 50);
    final asking = ChatState.search.copyWith(
      approvals: [
        Approval(id: 'night', summary: 'Run the tests', requestedAt: now),
      ],
    );
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [asking],
        threads: {
          asking.id: [
            YourMessage(id: 'ask', at: now, text: 'Check the change.'),
          ],
        },
      ),
      clock: Clock(() => now),
    );
    await showChat(tester, asking.id);
    final before = inThread('23:59 · in Needs you').evaluate().length;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2026, 11, 7, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(before, 1);
    expect(inThread('Yesterday · in Needs you'), findsOneWidget);
  });
}
