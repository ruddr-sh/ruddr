import 'package:flutter/material.dart' show AdaptiveTextSelectionToolbar;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/selection.dart' show longPressAt;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A reply you queued in one of a chat's threads comes back into the
// thread's box on the phone, as a message queued in the chat comes back
// into its composer (chat.md, *A queued message comes back into the box*;
// A282): at a long press on it, at once, with no menu between, or a tap on
// its Queued line, and the box takes the keys. What you queued in the chat
// itself, or in another thread, stays queued (A703).

/// Your reply's words in A context with no window's card.
Finder get replyInCard => find.descendant(
  of: cardOf(Threaded.context),
  matching: find.text('And the sheet on the phone?'),
);

/// The Queued line under your reply in A context with no window's card.
Finder get queuedInCard =>
    find.descendant(of: cardOf(Threaded.context), matching: queuedLineWords);

/// The Queued line under your message in the open chat.
Finder get queuedInOpenChat =>
    find.descendant(of: find.byType(ThreadView), matching: queuedLineWords);

/// Starts the app on the phone on [backend] with Design pages open, and
/// opens its Threads, which shows A context with no window open.
Future<void> openThreadsOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startThreadedPhone(tester, backend);
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
}

/// Starts the app on the phone on [backend] with Design pages open, and
/// opens A context with no window whole, on its own screen, from its card
/// in Threads.
Future<void> openContextWholeOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openThreadsOnPhone(tester, backend);
  await tapThenSettle(tester, headOfCard(Threaded.context));
  await tapThenSettle(tester, iconNamed('Open in the panel'));
}

/// What [field] holds, and whether it has the keys.
({String text, bool keys}) heldIn(WidgetTester tester, Finder field) => (
  text: textIn(tester, field),
  keys: tester.widget<EditableText>(field).focusNode.hasFocus,
);

void main() {
  group('Given Design pages on the phone, its Threads open on A context with no window, '
      'and your reply And the sheet on the phone? queued in it,', () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend());

    testWidgets(
      'when you hold your reply until it is a long press, '
      "then the thread's box holds it, and has the keys, before the touch lifts.",
      (tester) async {
        await openThreadsOnPhone(tester, backend);
        backend.writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);
        await settle(tester);

        final touch = await longPressAt(
          tester,
          tester.getRect(replyInCard).topLeft + const Offset(8, 8),
        );
        await deliver(tester);
        final held = heldIn(tester, contextBoxField);
        await touch.up();

        expect(held, (text: 'And the sheet on the phone?', keys: true));
      },
    );

    testWidgets(
      'when you long-press your reply, '
      "then no menu shows over its words, held or in any frame after the touch lifts until motion.md's limit passes.",
      (tester) async {
        await openThreadsOnPhone(tester, backend);
        backend.writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);
        await settle(tester);
        int menus() =>
            find.byType(AdaptiveTextSelectionToolbar).evaluate().length;

        final touch = await longPressAt(
          tester,
          tester.getRect(replyInCard).topLeft + const Offset(8, 8),
        );
        final held = menus();
        await touch.up();
        final lifted = await eachFrame(tester, motionLimit, menus);

        expect([held, ...lifted], everyElement(0));
      },
    );

    testWidgets('when its Queued line is tapped on Queued, '
        "then the thread's box holds your reply, and has the keys.", (
      tester,
    ) async {
      await openThreadsOnPhone(tester, backend);
      backend.writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);
      await settle(tester);

      // Its first word, clear of Interrupt and send.
      await tester.tapAt(tester.getTopLeft(queuedInCard) + const Offset(12, 6));
      await deliver(tester);
      await settle(tester);

      expect(heldIn(tester, contextBoxField), (
        text: 'And the sheet on the phone?',
        keys: true,
      ));
    });

    testWidgets('when its Queued line is tapped on Queued, '
        "then no menu shows, in any frame until motion.md's limit passes.", (
      tester,
    ) async {
      await openThreadsOnPhone(tester, backend);
      backend.writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);
      await settle(tester);
      int menus() =>
          find.byType(AdaptiveTextSelectionToolbar).evaluate().length;

      // Its first word, clear of Interrupt and send.
      await tester.tapAt(tester.getTopLeft(queuedInCard) + const Offset(12, 6));
      final shown = await eachFrame(tester, motionLimit, menus);

      expect(shown, everyElement(0));
    });
  });

  group(
    'Given Design pages on the phone, A context with no window open whole on its own screen, '
    'and your reply And the sheet on the phone? queued in it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when you hold your reply until it is a long press, '
        "then the screen's box holds it, and has the keys, before the touch lifts.",
        (tester) async {
          await openContextWholeOnPhone(tester, backend);
          backend.writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);
          await settle(tester);
          final whole = find.byType(ThreadWhole);

          final touch = await longPressAt(
            tester,
            tester.getTopLeft(
                  find.descendant(
                    of: whole,
                    matching: find.text('And the sheet on the phone?'),
                  ),
                ) +
                const Offset(8, 8),
          );
          await deliver(tester);
          final held = heldIn(tester, boxFieldIn(whole));
          await touch.up();

          expect(held, (text: 'And the sheet on the phone?', keys: true));
        },
      );

      testWidgets('when its Queued line is tapped on Queued, '
          "then the screen's box holds your reply, and has the keys.", (
        tester,
      ) async {
        await openContextWholeOnPhone(tester, backend);
        backend.writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);
        await settle(tester);
        final whole = find.byType(ThreadWhole);

        // Its first word, clear of Interrupt and send.
        await tester.tapAt(
          tester.getTopLeft(
                find.descendant(of: whole, matching: queuedLineWords),
              ) +
              const Offset(12, 6),
        );
        await deliver(tester);
        await settle(tester);

        expect(heldIn(tester, boxFieldIn(whole)), (
          text: 'And the sheet on the phone?',
          keys: true,
        ));
      });
    },
  );

  group(
    'Given Design pages on the phone, your message Then the decisions page. queued in the chat at 15:43, '
    'and your reply And the sheet on the phone? queued in its thread A context with no window at 15:44,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets("when the reply's Queued line is tapped in Threads, "
          "then the thread's box holds the reply alone (A703).", (
        tester,
      ) async {
        await openThreadsOnPhone(tester, backend);
        backend
          ..write(Threaded.chat.id, [queuedInChat])
          ..writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);
        await settle(tester);

        await tester.tapAt(
          tester.getTopLeft(queuedInCard) + const Offset(12, 6),
        );
        await deliver(tester);
        await settle(tester);

        expect(textIn(tester, contextBoxField), 'And the sheet on the phone?');
      });

      testWidgets("when your message's Queued line is tapped in the chat, "
          'then the composer holds your message alone (A703).', (tester) async {
        await startThreadedPhone(tester, backend);
        backend
          ..write(Threaded.chat.id, [queuedInChat])
          ..writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);
        await settle(tester);

        await tester.tapAt(
          tester.getTopLeft(queuedInOpenChat) + const Offset(12, 6),
        );
        await deliver(tester);
        await settle(tester);

        expect(textIn(tester, composerField), 'Then the decisions page.');
      });

      testWidgets(
        "when your message's Queued line is tapped in the chat, and its Threads opened, "
        'then the reply is queued there still, and its box empty (A703).',
        (tester) async {
          await startThreadedPhone(tester, backend);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);
          await settle(tester);

          await tester.tapAt(
            tester.getTopLeft(queuedInOpenChat) + const Offset(12, 6),
          );
          await deliver(tester);
          await settle(tester);
          await goThrough(tester, PanelKind.threads);
          await settle(tester);

          expect(replyInCard, findsOneWidget);
          expect(queuedInCard, findsOneWidget);
          expect(textIn(tester, contextBoxField), '');
        },
      );
    },
  );

  testWidgets(
    "Given Design pages on the phone, and the ask you sent from a review's sheet, Look at the tests first., queued in it, "
    'when its Queued line is tapped on Queued, '
    'then the composer stays empty, and nothing is pulled back (S934).',
    (tester) async {
      final backend = Threaded.backend()..write(Threaded.chat.id, [queuedAsk]);
      await startThreadedPhone(tester, backend);

      await tester.tapAt(
        tester.getTopLeft(queuedInOpenChat) + const Offset(12, 6),
      );
      await deliver(tester);
      await settle(tester);

      expect(textIn(tester, composerField), '');
      expect(backend.pulledFrom, isEmpty);
    },
  );
}
