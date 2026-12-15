import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;

import '../shell/chat_threads_test.dart' show fieldIn, headingOf;
import '../shell/thread_words_test.dart'
    show
        levels,
        levelsAt,
        markOf,
        marksLines,
        onItMessage,
        onItWords,
        startedLast;
import '../support/app.dart' show messageOf;
import '../support/motion.dart';
import '../support/selection.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'threads_test.dart' show pressBack;

// Words you select in a chat's message start a thread on them on the phone
// too (A304; docs.md, *A note on words*): the platform's toolbar offers
// Start a thread after its own items, the new card opens in the phone's
// Threads quoting the words, the words stay marked in the message while the
// thread is open, and once sent, its chip sits under the message.

/// Selects [words] in the paragraph [text] finds by touch, from the middle
/// of their first letter to the middle of their last.
Future<void> longPressWords(WidgetTester tester, Finder text, String words) {
  final lines = wordsLinesIn(tester, text, words);
  return longPressAcross(
    tester,
    from: lines.first.centerLeft + const Offset(2, 0),
    to: lines.last.centerRight - const Offset(2, 0),
  );
}

/// Selects [words] in the paragraph [text] finds by touch, opens the rest
/// of the toolbar and taps Start a thread there.
Future<void> startThreadOn(
  WidgetTester tester,
  Finder text,
  String words,
) async {
  await longPressWords(tester, text, words);
  await openToolbarRest(tester);
  await tester.tap(inMenu('Start a thread'));
}

/// The new thread's card's send button.
Finder get sendInCard =>
    find.descendant(of: replyCard, matching: find.byType(SendButton));

/// Writes [text] in the new thread's card and taps its send, and waits for
/// the thread to start.
Future<void> sendFromCard(WidgetTester tester, String text) async {
  await tester.enterText(fieldIn(replyCard), text);
  // The frame its send comes in, as words are written.
  await tester.pump();
  await tester.tap(sendInCard);
  await settle(tester);
}

void main() {
  group('Given Design pages with its threads, on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend());

    testWidgets(
      'when "$levels" in the coordinator\'s "On it" is long-pressed across and the rest of its toolbar opened, '
      "then the toolbar offers the system's own items, then Start a thread last (A304).",
      (tester) async {
        await startThreadedPhone(tester, backend);

        await longPressWords(tester, onItMessage, levels);
        final row = toolbarLabels(tester);
        await openToolbarRest(tester);

        expect(
          (row: row.join(', '), rest: toolbarLabels(tester).join(', ')),
          (row: 'Search, Copy, Share', rest: 'Select all, Start a thread'),
        );
      },
    );

    testWidgets(
      "when your ask's words and the coordinator's are long-pressed across together and the rest of its toolbar opened, "
      'then the toolbar offers no Start a thread (A304).',
      (tester) async {
        await startThreadedPhone(tester, backend);
        final ask = wordsLinesIn(
          tester,
          messageOf(Threaded.askThreads.text),
          Threaded.askThreads.text,
        );
        final onIt = wordsLinesIn(tester, onItMessage, Threaded.onIt.text);

        await longPressAcross(
          tester,
          from: ask.first.centerLeft + const Offset(2, 0),
          to: onIt.last.centerRight - const Offset(2, 0),
        );
        await openToolbarRest(tester);

        expect(inMenu('Start a thread'), findsNothing);
      },
    );

    group(
      'when "$levels" in the coordinator\'s "On it" is long-pressed across and Start a thread tapped in its toolbar,',
      () {
        testWidgets(
          "then the phone's Threads shows a new card under New, before Waiting on you, its head quoting the words (A304).",
          (tester) async {
            await startThreadedPhone(tester, backend);

            await startThreadOn(tester, onItMessage, levels);
            await settle(tester);

            final card = tester.getRect(replyCard);
            expect(
              (
                screen: find.byType(ThreadsScreen).evaluate().length,
                underNew: tester.getRect(headingOf('New')).bottom <= card.top,
                beforeWaiting:
                    card.bottom <=
                    tester.getRect(headingOf('Waiting on you')).top,
                head: find
                    .descendant(
                      of: replyCard,
                      matching: find.text('On “$levels”'),
                    )
                    .evaluate()
                    .length,
              ),
              (screen: 1, underNew: true, beforeWaiting: true, head: 1),
            );
          },
        );

        testWidgets(
          'then the words are marked in the message under the Threads screen (A304).',
          (tester) async {
            await startThreadedPhone(tester, backend);

            await startThreadOn(tester, onItMessage, levels);
            await settle(tester);

            final mark = markOf(tester);
            expect(
              mark.marked,
              marksLines(wordsLinesIn(tester, onItWords, levels)),
            );
            expect(mark.shown, 1);
          },
        );

        testWidgets(
          "then the mark comes in as the Threads screen slides in, on its way midway and whole by motion.md's limit (A304).",
          (tester) async {
            await startThreadedPhone(tester, backend);

            await startThreadOn(tester, onItMessage, levels);
            await tester.pump();
            await tester.pump(midMotion);
            final midway = markOf(tester).shown;
            await tester.pump(motionLimit - midMotion);

            expect((midway > 0 && midway < 1, markOf(tester).shown), (true, 1));
          },
        );
      },
    );

    testWidgets(
      'when "$levels" in the coordinator\'s "On it" is long-pressed across, Start a thread tapped in its toolbar, and Back pressed, '
      "then the mark goes out under the Threads screen as the card closes, a step at each frame until gone by motion.md's limit (A304).",
      (tester) async {
        await startThreadedPhone(tester, backend);
        await startThreadOn(tester, onItMessage, levels);
        await settle(tester);

        await tester.binding.handlePopRoute();
        final marks = await eachFrame(
          tester,
          motionLimit,
          () => markOf(tester).shown,
        );

        expect(marks, stepsEachFrameTo(0));
        expect(find.byType(ThreadsScreen), findsOneWidget);
      },
    );

    group(
      'when "$levels" in the coordinator\'s "On it" is long-pressed across, Start a thread tapped in its toolbar, "Which levels first?" sent from its card, and Back pressed twice,',
      () {
        Future<void> sendThenBackTwice(WidgetTester tester) async {
          await startThreadOn(tester, onItMessage, levels);
          await settle(tester);
          await sendFromCard(tester, 'Which levels first?');
          await pressBack(tester);
          await pressBack(tester);
        }

        testWidgets(
          'then the server starts a thread from the message, on the words (A304).',
          (tester) async {
            await startThreadedPhone(tester, backend);

            await sendThenBackTwice(tester);

            final started = startedLast(backend);
            expect(
              (started.fromItem, started.words, started.topic),
              (Threaded.onIt.id, levelsAt, 'Which levels first?'),
            );
          },
        );

        testWidgets(
          'then the chat shows again, its chip under the message (A304).',
          (tester) async {
            await startThreadedPhone(tester, backend);

            await sendThenBackTwice(tester);

            final started = startedLast(backend);
            expect(
              (
                find.byType(ThreadsScreen).evaluate().length,
                tester.getTopLeft(lineOf(started)).dy >
                    tester.getBottomLeft(onItMessage).dy,
              ),
              (0, true),
            );
          },
        );

        testWidgets(
          'then the words are no longer marked in the message, the thread closed (A304).',
          (tester) async {
            await startThreadedPhone(tester, backend);

            await sendThenBackTwice(tester);

            expect(markOf(tester).shown, 0);
          },
        );
      },
    );
  });

  group(
    'Given Design pages with its threads, on the phone, under reduced motion,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when "$levels" in the coordinator\'s "On it" is long-pressed across and Start a thread tapped in its toolbar, '
        'then one frame marks the words whole (A304).',
        (tester) async {
          setReducedMotion(tester);
          await startThreadedPhone(tester, backend);

          await startThreadOn(tester, onItMessage, levels);
          await tester.pump();

          expect(markOf(tester).shown, 1);
        },
      );

      testWidgets(
        'when "$levels" in the coordinator\'s "On it" is long-pressed across, Start a thread tapped in its toolbar, and Back pressed, '
        'then the mark goes at once, never partly there (A304).',
        (tester) async {
          setReducedMotion(tester);
          await startThreadedPhone(tester, backend);
          await startThreadOn(tester, onItMessage, levels);
          await settle(tester);

          await tester.binding.handlePopRoute();
          final marks = await eachFrame(
            tester,
            motionLimit,
            () => markOf(tester).shown,
          );

          expect(
            (
              between: marks.where((mark) => mark > 0 && mark < 1).length,
              last: marks.last,
            ),
            (between: 0, last: 0.0),
            reason: 'the mark at each frame: $marks',
          );
        },
      );
    },
  );
}
