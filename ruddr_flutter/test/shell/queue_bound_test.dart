import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'queue_test.dart' as queue;
import '../support/retry_fix.dart' as ended;

/// What you queued for Design pages' agent.
const words = 'And the same in dark theme.';

/// What you queued for Design pages' agent after [words].
const later = 'Then the phone width.';

/// Each piece of the open chat's thread drawn with [text], however little of
/// it shows: one opening in from nothing, or folded away and still there.
Finder drawnWith(String text) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.text(text, skipOffstage: false),
  skipOffstage: false,
);

/// Opens Design pages with your messages of [queued] waiting in its agent's
/// queue, the oldest first, and lets the agent take the first: the
/// transcript's dequeue, without the user line that draws the message
/// (SPEC §9.4).
Future<FakeBackend> openWithFirstTaken(
  WidgetTester tester, {
  required List<String> queued,
}) async {
  final backend = FakeBackend(
    chats: ChatState.chats,
    threads: {
      ChatState.designPages.id: [
        queue.asked('Draw the Projects view.'),
        for (final (n, text) in queued.indexed)
          queue.queued('live:q:${n + 1}', text),
      ],
    },
  );
  await pumpApp(tester, backend: backend);
  await queue.showChat(tester, ChatState.designPages.id);
  backend.write(ChatState.designPages.id, const [], gone: ['live:q:1']);
  await deliver(tester);
  return backend;
}

void main() {
  group('Given your message queued in Design pages, which the agent took,', () {
    testWidgets('when its message doesn\'t come for 2 s, '
        'then it starts folding away.', (tester) async {
      await openWithFirstTaken(tester, queued: [words]);
      final full = queue.shownOf(tester, words);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(midMotion);

      expect(queue.shownOf(tester, words), inExclusiveRange(0, full));
    });

    testWidgets(
      'when the agent makes a call a second later and its message doesn\'t come for 2 s, '
      'then it starts folding away.',
      (tester) async {
        final backend = await openWithFirstTaken(tester, queued: [words]);
        final full = queue.shownOf(tester, words);

        await tester.pump(const Duration(seconds: 1));
        backend.write(ChatState.designPages.id, [
          queue.bash('ls', 'ls design/shell'),
        ]);
        await deliver(tester);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        await tester.pump(midMotion);

        expect(queue.shownOf(tester, words), inExclusiveRange(0, full));
      },
    );

    testWidgets('when its message doesn\'t come for 2 s, '
        'then within motion.md\'s limit it is gone.', (tester) async {
      await openWithFirstTaken(tester, queued: [words]);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(drawnWith(words), findsNothing);
    });

    testWidgets('when its message comes just under 2 s later, '
        'then the message takes its place in full at once.', (tester) async {
      final backend = await openWithFirstTaken(tester, queued: [words]);

      await tester.pump(const Duration(milliseconds: 1999));
      backend.write(ChatState.designPages.id, [queue.taken('m:1', words)]);
      await deliver(tester);
      final drawn = drawnWith(words).evaluate().length;
      final first = queue.shownOf(tester, words);
      await tester.pump(motionLimit);
      final full = queue.shownOf(tester, words);

      expect(drawn, 1);
      expect(first, greaterThanOrEqualTo(full));
    });

    testWidgets('when its message doesn\'t come for 2 s and comes after, '
        'then the message opens in as a new one.', (tester) async {
      final backend = await openWithFirstTaken(tester, queued: [words]);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      backend.write(ChatState.designPages.id, [queue.taken('m:1', words)]);
      await deliver(tester);
      await tester.pump(midMotion);
      final shown = queue.shownOf(tester, words);
      await tester.pump(motionLimit);
      final full = queue.shownOf(tester, words);

      expect(shown, inExclusiveRange(0, full));
    });
  });

  testWidgets(
    'Given a dequeued message whose two-second wait has ended and whose bubble is folding, '
    'when its transcript line arrives before that fold settles, '
    'then the line opens as a new bubble and only that bubble remains.',
    (tester) async {
      final backend = await openWithFirstTaken(tester, queued: [words]);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));

      backend.write(ChatState.designPages.id, [queue.taken('m:1', words)]);
      await deliver(tester);
      await tester.pump(midMotion);
      final message = find.byWidgetPredicate(
        (widget) => widget is BubbleView && widget.bubble.id == 'm:1',
      );
      final fold = find
          .ancestor(of: message, matching: find.bySubtype<SizeTransition>())
          .first;
      final opening = tester.getSize(fold).height;
      await tester.pump(motionLimit);
      await tester.pump();
      final settled = tester.getSize(fold).height;

      expect(opening, inExclusiveRange(0, settled));
      expect(drawnWith(words), findsOneWidget);
      expect(find.textContaining('Queued'), findsNothing);
    },
  );

  testWidgets(
    'Given two messages queued in Design pages, the first of which the agent took, '
    'when its message doesn\'t come for 2 s, '
    'then it folds away above the other.',
    (tester) async {
      await openWithFirstTaken(tester, queued: [words, later]);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        queue.bubbleRect(tester, words).top,
        lessThan(queue.bubbleRect(tester, later).top),
      );
    },
  );

  testWidgets(
    'Given your message queued under forty others in Design pages, which the agent took as you read the first, '
    'when its message doesn\'t come for 2 s and you come back to the end, '
    'then within motion.md\'s limit it is gone.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            for (var n = 1; n <= 40; n++)
              YourMessage(
                id: 'm$n',
                at: DateTime(2026, 11, 6, 14, 10),
                text: 'Message $n',
              ),
            queue.queued('live:q:1', words),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(ThreadView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      backend.write(ChatState.designPages.id, const [], gone: ['live:q:1']);
      await deliver(tester);

      await tester.pump(const Duration(seconds: 2));
      ended.jumpToEnd(tester);
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(drawnWith(words), findsNothing);
    },
  );

  testWidgets(
    'Given reduced motion and your message queued in Design pages, which the agent took, '
    'when its message doesn\'t come for 2 s, '
    'then the next frame shows it no more.',
    (tester) async {
      setReducedMotion(tester);
      await openWithFirstTaken(tester, queued: [words]);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(drawnWith(words), findsNothing);
    },
  );
}
