import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;

import '../support/app.dart' show inChatArea;
import '../support/motion.dart' show midMotion, motionLimit;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_notes_test.dart' show line42, noteBackend;

// Note writes a note on the review itself, for what belongs to no line
// (review.md, round 4's *Note*; S206, A159): its box opens first in the
// list's Threads, the list showing on Threads; its thread stands in its
// group there, The review on its row, and opens under it, the code staying
// where it is; its reply, Waits and Send notes go as a thread on lines'
// do.

/// Note, on the review's bar.
Finder get noteButton => inReview(find.text('Note'));

/// The new note's box in the review's list, and a thread's card there.
Finder get boxInList =>
    inReviewList(find.bySemanticsLabel(RegExp('^A new note')));
Finder get cardInList => inReviewList(find.byType(NoteCard));

/// The row of a thread on the review itself in the list's Threads.
Finder get itselfRow => inReviewList(find.text('The review'));

/// Clicks Note, writes [words] in its box and sends them, and waits out
/// what that moves.
Future<void> noteOnTheReview(WidgetTester tester, String words) async {
  await tester.tap(noteButton);
  await letPageSettle(tester);
  await tester.enterText(
    find.descendant(of: boxInList, matching: find.byType(EditableText)),
    words,
  );
  await tester.pump();
  await tester.tap(
    find.descendant(of: boxInList, matching: find.bySemanticsLabel('Send')),
  );
  await letPageSettle(tester);
}

/// The line of your note on the review itself in Design pages' chat.
Finder get itselfLine => inChatArea('Your note on the review');

/// Clicks Threads in the review's list, then the row of the thread on the
/// review itself, and waits out what that moves.
Future<void> openItsThread(WidgetTester tester) async {
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(itselfRow);
  await letPageSettle(tester);
}

void main() {
  group(
    "Given the review given the window, your note on lines 42 to 43 and its agent's reply,",
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend(thread: [ReviewPage.reply]));

      testWidgets(
        'when Note is clicked on its bar, '
        "then a new note on the review opens first in its list's Threads, above the thread on lines 42 to 43.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(noteButton);
          await letPageSettle(tester);

          expect(
            (
              on: find
                  .descendant(
                    of: boxInList,
                    matching: find.text('On “the review”'),
                  )
                  .evaluate()
                  .length,
              above:
                  tester.getBottomLeft(boxInList).dy <=
                  tester
                      .getTopLeft(
                        inReviewList(findWords('Lines 42–43  picker.dart')),
                      )
                      .dy,
            ),
            (on: 1, above: true),
          );
        },
      );

      testWidgets('when Note is clicked on its bar twice, '
          "then its list's Threads holds no new note.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(noteButton);
        await letPageSettle(tester);
        await tester.tap(noteButton);
        await letPageSettle(tester);

        expect(boxInList, findsNothing);
      });

      testWidgets('when Note is clicked, and Escape is pressed in its box, '
          "then its list's Threads holds no new note.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(noteButton);
        await letPageSettle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(boxInList, findsNothing);
      });
    },
  );

  group(
    'Given the review given the window, its notes going together, no note on it yet,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        'when a note on the review is written with Note and sent, '
        'then the server keeps it on the review itself, with no lines and no commit.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await noteOnTheReview(tester, 'Split it in two?');

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                (page, entry.kind, entry.path, entry.address, entry.words),
            ],
            [
              (
                ReviewPage.id,
                PageEntryKind.note,
                'review',
                null,
                'Split it in two?',
              ),
            ],
          );
        },
      );

      testWidgets(
        'when a note on the review is written with Note and sent, '
        "then its list's Threads holds its row, The review, under Answered, as what waits is your Send.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await noteOnTheReview(tester, 'Split it in two?');

          expect(reviewListed(tester).skip(4).take(4), [
            'ANSWERED',
            '1',
            'The review',
            'Split it in two?',
          ]);
        },
      );

      testWidgets('when a note on the review is written with Note and sent, '
          'then its card opens under its row.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await noteOnTheReview(tester, 'Split it in two?');

        expect(
          tester.getTopLeft(cardInList).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(itselfRow).dy),
        );
      });

      testWidgets('when a note on the review is written with Note and sent, '
          'then its card says it waits for Send notes.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await noteOnTheReview(tester, 'Split it in two?');

        expect(
          find.descendant(
            of: cardInList,
            matching: find.text('Waits for Send notes'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when a note on the review is written with Note and sent, and Send notes is clicked, '
        'then its card no longer says it waits.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await noteOnTheReview(tester, 'Split it in two?');

          await tester.tap(inReview(find.text('Send notes')));
          await letPageSettle(tester);

          expect(
            (
              card: cardInList.evaluate().length,
              waits: find
                  .descendant(
                    of: cardInList,
                    matching: find.text('Waits for Send notes'),
                  )
                  .evaluate()
                  .length,
            ),
            (card: 1, waits: 0),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, its notes all sent, your note on the review itself with its agent's reply, and your note on the removed line 12 with none,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 9),
          view: ReviewPage.viewOf([
            ReviewPage.itselfNote,
            ReviewPage.itselfReply,
            ReviewPage.removedNote,
          ]),
        ),
      );

      testWidgets('when Threads is clicked in its list, '
          'then it lists the review waiting on you, and line 12 answered.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(threadsKey);
        await letPageSettle(tester);

        expect(reviewListed(tester).skip(4), [
          'WAITING ON YOU',
          '1',
          'The review',
          '${ReviewPage.itselfNote.words} ${ReviewPage.itselfReply.words}',
          '1 reply',
          'ANSWERED',
          '1',
          'Line 12  picker.dart',
          ReviewPage.removedNote.words,
        ]);
      });

      testWidgets("when Threads and the review's row are clicked, "
          'then its card opens under its row.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openItsThread(tester);

        expect(
          tester.getTopLeft(cardInList).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(itselfRow).dy),
        );
      });

      testWidgets(
        "when Threads and the review's row are clicked, "
        "then line 12's row glides down as its card opens, within the motion limit.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);
          final line12 = inReviewList(findWords('Line 12  picker.dart'));
          final before = tester.getTopLeft(line12).dy;

          await tester.tap(itselfRow);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(line12).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(line12).dy;
          await letPageSettle(tester);
          final settled = tester.getTopLeft(line12).dy;

          expect(
            (midway: before < midway && midway < settled, atLimit: atLimit),
            (midway: true, atLimit: settled),
          );
        },
      );

      testWidgets("when Threads and the review's row are clicked, "
          'then the code stays where it was.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final before = tester.getTopLeft(codeLine(line42));

        await openItsThread(tester);

        expect(tester.getTopLeft(codeLine(line42)), before);
      });

      testWidgets(
        "when Threads and the review's row are clicked, and Escape is pressed, "
        'then its card folds away.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openItsThread(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(cardInList, findsNothing);
        },
      );

      testWidgets(
        "when Threads and the review's row are clicked, and a reply is written in its card and sent, "
        "then the server keeps the reply in the review's thread.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openItsThread(tester);

          await tester.enterText(
            find.descendant(
              of: cardInList,
              matching: find.byType(EditableText),
            ),
            'Then split it.',
          );
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: cardInList,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                (page, entry.kind, entry.note, entry.words),
            ],
            [
              (
                ReviewPage.id,
                PageEntryKind.write,
                ReviewPage.itselfNote.id,
                'Then split it.',
              ),
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' chat with the line of your note on the review itself, the note resolved, "
    'when its line is clicked, '
    'then the review opens with its card under its row, under Resolved.',
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([
          ReviewPage.itselfNote,
          PageEntry(
            kind: PageEntryKind.resolve,
            at: DateTime(2026, 11, 6, 14, 5),
            note: ReviewPage.itselfNote.id,
            upTo: 6,
          ),
        ]),
        lines: [ReviewPage.itselfLine],
      );
      await startWithReview(tester, backend);

      await tester.tap(itselfLine);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(cardInList).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(itselfRow).dy),
      );
    },
  );

  testWidgets(
    "Given Design pages' chat with the line of your note on the review itself, the note resolved, "
    'and the review opened from its line, Resolved folded by its row, '
    'when its line is clicked again, '
    'then its card opens under its row again.',
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([
          ReviewPage.itselfNote,
          PageEntry(
            kind: PageEntryKind.resolve,
            at: DateTime(2026, 11, 6, 14, 5),
            note: ReviewPage.itselfNote.id,
            upTo: 6,
          ),
        ]),
        lines: [ReviewPage.itselfLine],
      );
      await startWithReview(tester, backend);
      await tester.tap(itselfLine);
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('RESOLVED')));
      await letPageSettle(tester);

      await tester.tap(itselfLine);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(cardInList).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(itselfRow).dy),
      );
    },
  );

  testWidgets(
    "Given Design pages' chat with the line of your note on the review itself, its notes all sent, "
    'when its line is clicked, the list is folded by its button, and its line is clicked again, '
    'then its card shows in the list again.',
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([ReviewPage.itselfNote]),
        lines: [ReviewPage.itselfLine],
      );
      await startWithReview(tester, backend);

      await tester.tap(itselfLine);
      await letPageSettle(tester);
      await tester.tap(listButton);
      await letPageSettle(tester);
      await tester.tap(itselfLine);
      await letPageSettle(tester);

      expect(cardInList, findsOneWidget);
    },
  );

  group('Given the review docked beside its chat, its list folded,', () {
    late FakeBackend backend;

    setUp(() => backend = noteBackend(thread: [ReviewPage.reply]));

    testWidgets('when Note is clicked on its bar, '
        "then its list shows on Threads, a new note on the review first.", (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await tester.tap(noteButton);
      await letPageSettle(tester);

      expect(
        (
          box: boxInList.evaluate().length,
          above:
              tester.getBottomLeft(boxInList).dy <=
              tester
                  .getTopLeft(
                    inReviewList(findWords('Lines 42–43  picker.dart')),
                  )
                  .dy,
        ),
        (box: 1, above: true),
      );
    });
  });
}
