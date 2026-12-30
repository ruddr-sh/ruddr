import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show ThreadFocus, ThreadList, ThreadReply;

import '../support/app.dart' show ctrlEnter, deliver;
import '../support/motion.dart';
import '../support/not_sent.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'reply_card_test.dart' show replyBoxFocused, replyInThreadFrom;

// A new thread from a message that didn't go comes back to its card (A499):
// Reply in thread's card stands again with your words, the title you gave
// it and why, and stays among the chat's threads until they go or you clear
// them, wherever you go meanwhile. Before, it left for the list, and your
// words waited in a box you no longer saw.

/// Why the server refuses, and what the box says of it.
const archived = 'the chat is archived';
const notSent = 'Not sent · $archived';

const title = 'The page first';
const words = 'Which come first?';

/// Reply in thread's card's fields: its title's, then its words'.
Finder get replyFields =>
    find.descendant(of: replyCard, matching: find.byType(EditableText));

/// Clicks your ask's Reply in thread, titles its card [title], writes
/// [words] in its box and presses Ctrl+Enter, and lets what that sends
/// reach the window.
Future<void> replyToTheAsk(
  WidgetTester tester, {
  required String title,
  required String words,
}) async {
  await replyInThreadFrom(tester, Threaded.askThreads.text);
  await tester.enterText(replyFields.first, title);
  await tester.enterText(replyFields.last, words);
  await tester.pump();
  await ctrlEnter(tester);
  await deliver(tester);
  await letPageSettle(tester);
}

/// Presses Escape, and waits out what that moves.
Future<void> pressEscape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Design pages, its server refusing what you send as the chat is archived,',
    () {
      late ThreadedBackend backend;

      setUp(() {
        backend = Threaded.backend()..threadRefusal = archived;
      });

      testWidgets(
        'when a new thread from your ask is titled and sent, '
        'then its card holds the title and the words again, with why, the cursor in its box.',
        (tester) async {
          await startThreaded(tester, backend);

          await replyToTheAsk(tester, title: title, words: words);

          expect(
            [
              textIn(tester, replyFields.first),
              ...boxSays(tester, replyFields.last),
              replyBoxFocused(tester),
            ],
            [title, words, notSent, true],
          );
        },
      );

      testWidgets(
        'when a new thread from your ask is titled and sent, and again once the server takes it, '
        'then the server holds the one thread, on the title you gave it.',
        (tester) async {
          await startThreaded(tester, backend);
          final had = backend.threadsOf(Threaded.chat.id).length;
          await replyToTheAsk(tester, title: title, words: words);

          backend.threadRefusal = null;
          await ctrlEnter(tester);
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            [
              for (final thread
                  in backend.threadsOf(Threaded.chat.id).skip(had))
                thread.topic,
            ],
            [title],
          );
        },
      );

      testWidgets(
        'when a new thread from your ask is sent, and Escape pressed, '
        'then its card stays among the threads with the words and why, the cursor out of its box.',
        (tester) async {
          await startThreaded(tester, backend);
          await replyToTheAsk(tester, title: title, words: words);

          await pressEscape(tester);

          expect(
            [
              ...boxSays(tester, replyFields.last),
              replyBoxFocused(tester),
              panelOf(tester).threadShows,
            ],
            [words, notSent, false, const ThreadList()],
          );
        },
      );

      testWidgets(
        "when a new thread from your ask is sent, Escape pressed, and its card's box clicked, "
        "then you're in it again, the cursor in its box.",
        (tester) async {
          await startThreaded(tester, backend);
          await replyToTheAsk(tester, title: title, words: words);
          await pressEscape(tester);

          await tapThenSettle(tester, replyFields.last);

          expect(
            [replyBoxFocused(tester), panelOf(tester).threadShows],
            [true, ThreadReply(Threaded.askThreads.id)],
          );
        },
      );

      testWidgets(
        'when a new thread from your ask is sent, its words cleared, and Escape pressed, '
        'then its card is gone.',
        (tester) async {
          await startThreaded(tester, backend);
          await replyToTheAsk(tester, title: title, words: words);

          await tester.enterText(replyFields.last, '');
          await settle(tester);
          await pressEscape(tester);

          expect(replyCard, findsNothing);
        },
      );

      testWidgets(
        'when a new thread from your ask is sent, A context with no window opened before the server refuses it, and the list scrolled to its top, '
        'then its card stands among the threads with the words and why, A context with no window still the one you are in.',
        (tester) async {
          final answers = Completer<void>();
          backend.threadsAfter = answers.future;
          await startThreaded(tester, backend);
          await replyToTheAsk(tester, title: title, words: words);
          await tester.ensureVisible(headOfCard(Threaded.context));
          await settle(tester);
          await tapThenSettle(tester, headOfCard(Threaded.context));

          answers.complete();
          await deliver(tester);
          await letPageSettle(tester);
          // It comes back over the one you're in, which stays where it stands.
          threadsScroll(tester).jumpTo(0);
          await settle(tester);

          expect(
            [...boxSays(tester, replyFields.last), panelOf(tester).threadShows],
            [words, notSent, ThreadFocus(Threaded.context.id)],
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages on the phone, its server refusing what you send as the chat is archived, '
    'when a new thread from your ask is titled and sent, '
    'then its card holds the title and the words again, with why.',
    (tester) async {
      final backend = Threaded.backend()..threadRefusal = archived;
      await startThreadedPhone(tester, backend);
      final ask = tester.getRect(
        find.text(Threaded.askThreads.text, findRichText: true),
      );
      await tester.tapAt(Offset(ask.center.dx, ask.bottom - 8));
      await settle(tester);
      await tester.ensureVisible(replyInThreadOn(Threaded.askThreads.text));
      await settle(tester);
      await tapThenSettle(tester, replyInThreadOn(Threaded.askThreads.text));

      await tester.enterText(replyFields.first, title);
      await tester.enterText(replyFields.last, words);
      await settle(tester);
      await tester.tap(
        find.descendant(of: replyCard, matching: find.bySemanticsLabel('Send')),
      );
      await deliver(tester);
      await letPageSettle(tester);

      expect(
        [
          textIn(tester, replyFields.first),
          ...boxSays(tester, replyFields.last),
        ],
        [title, words, notSent],
      );
    },
  );
}
