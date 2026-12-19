import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/widgets/jump_button.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'to_the_latest_test.dart' show scrollUp, scrolledUp, toTheLatest;

/// The button back to your previous message, by its double chevron.
final backToYours = findGlyph(Glyphs.chevronsUp);

/// How opaque the button back to your previous message is drawn.
double backShown(WidgetTester tester) => opacityOf(tester, backToYours);

/// How far below the top of the open chat's thread the message that holds
/// [text] starts, its time over your bubble or the agent's words: above the
/// top, out of the view, as a negative.
double belowTheTop(WidgetTester tester, String text) =>
    tester
        .getRect(
          find
              .ancestor(
                of: find.descendant(
                  of: find.byType(ThreadView),
                  matching: find.text(text, skipOffstage: false),
                  skipOffstage: false,
                ),
                matching: find.byType(BubbleView, skipOffstage: false),
              )
              .first,
        )
        .top -
    tester.getRect(find.byType(ThreadView)).top;

/// Presses the button back to your previous message, and lets the thread
/// rest where it lands.
Future<void> pressBack(WidgetTester tester) async {
  await tester.tap(backToYours);
  await settle(tester);
}

/// The agent's answer about [about], in [count] paragraphs.
String answer(String about, int count) => [
  for (var n = 1; n <= count; n++) '$about, part $n of the answer.',
].join('\n\n');

/// Search's thread: three questions of yours, each answered in more lines
/// than the view holds.
final answeredAtLength = <ThreadItem>[
  YourMessage(
    id: 'q1',
    at: DateTime(2026, 11, 6, 9),
    text: 'Where does Search stand?',
  ),
  AgentMessage(
    id: 'a1',
    at: DateTime(2026, 11, 6, 9, 4),
    text: answer('The results list', 60),
  ),
  YourMessage(
    id: 'q2',
    at: DateTime(2026, 11, 6, 9, 10),
    text: 'Filters first.',
  ),
  AgentMessage(
    id: 'a2',
    at: DateTime(2026, 11, 6, 9, 14),
    text: answer('The filters', 60),
  ),
  YourMessage(
    id: 'q3',
    at: DateTime(2026, 11, 6, 9, 20),
    text: 'Keep the last search when I come back.',
  ),
  AgentMessage(
    id: 'a3',
    at: DateTime(2026, 11, 6, 9, 24),
    text: answer('The last search', 60),
  ),
];

void main() {
  readsSemantics();

  group('Given Search open at the end of three questions of yours, '
      'each answered at more length than the view holds,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: answeredAtLength},
      ),
    );

    testWidgets('when it opens, '
        'then the button back to your previous message stays hidden.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.search.id);
      await settle(tester);

      expect(backShown(tester), 0);
    });

    testWidgets('when you scroll up, '
        'then the button back to your previous message shows.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await scrollUp(tester, 100);

      expect(backShown(tester), 1);
    });

    testWidgets('when you scroll up and back down to its end, '
        'then the button back to your previous message fades away.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await scrollUp(tester, 100);
      await scrollUp(tester, -400);

      expect(backShown(tester), 0);
    });
  });

  group('Given Search open on three questions of yours, '
      'each answered at more length than the view holds, '
      'scrolled up a little from its end,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: answeredAtLength},
      ),
    );

    testWidgets('when you press the button back, '
        'then your last question lands just under the thread\'s fade.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      await pressBack(tester);

      expect(
        belowTheTop(tester, 'Keep the last search when I come back.'),
        moreOrLessEquals(threadFade),
      );
    });

    testWidgets('when you press the button back twice, '
        'then your second question lands just under the thread\'s fade.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      await pressBack(tester);
      await pressBack(tester);

      expect(
        belowTheTop(tester, 'Filters first.'),
        moreOrLessEquals(threadFade),
      );
    });

    testWidgets('when you press the button back twice before it lands, '
        'then your second question lands just under the thread\'s fade.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      await tester.tap(backToYours);
      await tester.pump();
      await tester.pump(midMotion);
      await pressBack(tester);

      expect(
        belowTheTop(tester, 'Filters first.'),
        moreOrLessEquals(threadFade),
      );
    });

    testWidgets(
      'when you press the button back until your first question lands, '
      'then the button back fades away.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        await scrollUp(tester, 100);

        await pressBack(tester);
        await pressBack(tester);
        await pressBack(tester);

        expect(backShown(tester), 0);
      },
    );

    testWidgets(
      'when you press the button back, '
      'then at the next frame your last question is within a view of where it lands.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        await scrollUp(tester, 100);
        final view = tester.getSize(find.byType(ThreadView)).height;

        await tester.tap(backToYours);
        await tester.pump();

        expect(
          threadFade -
              belowTheTop(tester, 'Keep the last search when I come back.'),
          inExclusiveRange(0, view),
        );
      },
    );

    testWidgets('when you press the button back, '
        'then the thread starts gliding down to your last question.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      // The jump lands at the next frame, and the glide sets off at the one
      // after it.
      await tester.tap(backToYours);
      await tester.pump();
      await tester.pump();
      final jumped = belowTheTop(
        tester,
        'Keep the last search when I come back.',
      );
      await tester.pump(midMotion);

      expect(
        belowTheTop(tester, 'Keep the last search when I come back.'),
        inExclusiveRange(jumped, threadFade),
      );
    });

    testWidgets('when you press the button back, '
        'then within the limit the thread rests on your last question.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      // The jump lands at the next frame, and the glide sets off at the one
      // after it.
      await tester.tap(backToYours);
      await tester.pump();
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        belowTheTop(tester, 'Keep the last search when I come back.'),
        moreOrLessEquals(threadFade),
      );
    });

    testWidgets(
      'when you press the button back, '
      'then the button back stands above the button to the latest at its right edge.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        await scrollUp(tester, 100);

        await pressBack(tester);

        final back = tester.getRect(
          find.ancestor(of: backToYours, matching: find.byType(JumpButton)),
        );
        final latest = tester.getRect(
          find.ancestor(of: toTheLatest, matching: find.byType(JumpButton)),
        );
        expect(back.right, latest.right);
        expect(back.bottom, lessThan(latest.top));
      },
    );

    testWidgets('when you press the button back, '
        'and the button to the latest before it lands, '
        'then the thread rests at its end.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      await tester.tap(backToYours);
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      await tester.tap(toTheLatest);
      await settle(tester);

      expect(scrolledUp(tester), 0);
    });

    testWidgets('when you scroll further up, '
        'then the button back stays where it was.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);
      final before = tester.getRect(backToYours);

      await scrollUp(tester, 300);

      expect(tester.getRect(backToYours), before);
    });

    testWidgets('when you tap the button to the latest, '
        'then within the limit the button back fades away.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      await tester.tap(toTheLatest);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(backShown(tester), 0);
    });
  });

  group('Given Search open on your first question, '
      'which the button back brought under the thread\'s fade,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: answeredAtLength},
      ),
    );

    /// Opens Search a little up from its end, and presses the button back
    /// until your first question lands.
    Future<void> backToTheFirst(WidgetTester tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);
      await pressBack(tester);
      await pressBack(tester);
      await pressBack(tester);
    }

    testWidgets('when you scroll down past its top, '
        'then the button back starts fading in.', (tester) async {
      await backToTheFirst(tester);

      await tester.drag(
        find.byType(ThreadView),
        const Offset(0, -(threadFade + 60)),
      );
      // The list tells where its pieces are after the frame that moves
      // them, and the button answers at the next.
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);

      expect(backShown(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when you scroll down past its top, '
        'then within the limit the button back shows whole.', (tester) async {
      await backToTheFirst(tester);

      await tester.drag(
        find.byType(ThreadView),
        const Offset(0, -(threadFade + 60)),
      );
      // The list tells where its pieces are after the frame that moves
      // them, and the button answers at the next.
      await tester.pump();
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(backShown(tester), 1);
    });
  });

  testWidgets(
    'Given Search open with your last question cut at the top of the view, '
    'when you press the button back, '
    'then your last question lands just under the thread\'s fade.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: answeredAtLength},
        ),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);
      await pressBack(tester);
      // Down until its top is above the view's, its foot still in it.
      await scrollUp(tester, -(threadFade + 40));

      await pressBack(tester);

      expect(
        belowTheTop(tester, 'Keep the last search when I come back.'),
        moreOrLessEquals(threadFade),
      );
    },
  );

  group('Given Search open on a question of yours and its answer, '
      'which the view holds whole,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            YourMessage(
              id: 'q1',
              at: DateTime(2026, 11, 6, 9),
              text: 'Where does Search stand?',
            ),
            AgentMessage(
              id: 'a1',
              at: DateTime(2026, 11, 6, 9, 4),
              text: 'The results list is in.',
            ),
          ],
        },
      ),
    );

    testWidgets('when it opens, '
        'then the button back to your previous message stays hidden.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.search.id);
      await settle(tester);

      expect(backShown(tester), 0);
    });

    testWidgets('when you send it another message, '
        'then the button back to your previous message stays hidden.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      await writeInComposer(tester, 'And the empty state?');
      await tester.tap(find.bySemanticsLabel('Send'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(backShown(tester), 0);
    });
  });

  group('Given reduced motion, '
      'and Search open on three questions of yours, '
      'each answered at length, '
      'scrolled up a little from its end,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: answeredAtLength},
      ),
    );

    testWidgets(
      'when you press the button back, '
      'then at the next frame your last question rests just under the thread\'s fade.',
      (tester) async {
        setReducedMotion(tester);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        await scrollUp(tester, 100);

        await tester.tap(backToYours);
        await tester.pump();

        expect(
          belowTheTop(tester, 'Keep the last search when I come back.'),
          moreOrLessEquals(threadFade),
        );
        expect(tester.hasRunningAnimations, isFalse);
      },
    );

    testWidgets('when you press the button back, '
        'then the button to the latest shows.', (tester) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      await pressBack(tester);

      expect(opacityOf(tester, toTheLatest), 1);
    });
  });

  testWidgets(
    'Given reduced motion, '
    'and Search open on its newest page, your last question and its answer, '
    'scrolled up a little from its end, '
    'when you press the button back, '
    'then the button back shows for your second question on the page before.',
    (tester) async {
      setReducedMotion(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: answeredAtLength},
          pageSize: 2,
        ),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await scrollUp(tester, 100);

      await pressBack(tester);

      expect(backShown(tester), 1);
    },
  );
}
