import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/code_cursor.dart' show pathBarIn, pathSegment;
import '../support/keys.dart' show pressKey;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_itself_test.dart' show cardAlone, cardInList, openItsThread;
import 'review_notes_test.dart' show standsBetween;
import 'review_outdated_test.dart'
    show card, clickRowInThreads, inIt, line41, line42, short;

// In a review, every way you move goes where you ask, with a thread open
// or not (L293; review.md, *The thread you're in holds still until you
// leave it*: what holds is what the app moves, never what you do).
// Leaving the file of the thread you're in takes you out of it, and it
// stands as the rest do (review-threads/p1 A); its row in Threads takes
// you in again.

/// Whether [line], a row of the review's code, stands in the code's view:
/// built, and inside it.
bool inView(WidgetTester tester, Finder line) =>
    line.evaluate().isNotEmpty &&
    tester.getRect(reviewCode).overlaps(tester.getRect(line));

/// The first line of the helpers' file, which the second commit added.
Finder get helpersLine1 => codeLine('line1');

/// Picks [file] from the menu of the path bar's file segment, which reads
/// [shown], and waits out what it moves.
Future<void> pickFromPath(
  WidgetTester tester, {
  required String shown,
  required String file,
}) async {
  await tester.tap(pathSegment(shown));
  await letPageSettle(tester);
  await tester.tap(
    find.descendant(of: find.byType(MenuPanel), matching: find.text(file)),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given the review given the window, helpers.dart before the picker, and your note on the picker's line 41, its thread open from its row in Threads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        ),
      );

      testWidgets("when the path bar's picker.dart picks helpers.dart, "
          "then the path bar reads helpers.dart's path, its line 1 in view.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');

        await pickFromPath(tester, shown: 'picker.dart', file: 'helpers.dart');

        expect(
          (path: pathBarIn(tester).last, line1: inView(tester, helpersLine1)),
          (path: 'helpers.dart', line1: true),
        );
      });

      testWidgets(
        "when the path bar's picker.dart picks helpers.dart, and helpers.dart then picks picker.dart again, "
        'then its card stands between line 41 and line 42, you out of its thread (review-threads/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          await pickFromPath(
            tester,
            shown: 'picker.dart',
            file: 'helpers.dart',
          );

          await pickFromPath(
            tester,
            shown: 'helpers.dart',
            file: 'picker.dart',
          );

          expect(
            (
              inIt: inIt(tester),
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
            ),
            (inIt: false, between: true),
          );
        },
      );

      testWidgets(
        "when the path bar's picker.dart picks helpers.dart, and its row in Threads is then clicked, "
        "then its card stands between line 41 and line 42, in the code's view, you in its thread.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          await pickFromPath(
            tester,
            shown: 'picker.dart',
            file: 'helpers.dart',
          );

          await clickRowInThreads(tester, 'Line 41  picker.dart');

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
              inIt: inIt(tester),
            ),
            (between: true, inView: true, inIt: true),
          );
        },
      );
    },
  );

  // j and k across All changes, the picker's first change in front of
  // you: k goes back to helpers.dart's, another file, and j on to the
  // picker's second, the thread's own.
  group(
    "Given the review given a window 480 tall, on All changes, helpers.dart before the picker, your note on the picker's line 41, its thread open from its row in Threads, and the picker's line 12 then clicked,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        ),
      );

      /// Opens All changes, the thread from its row, and clicks line 12.
      Future<void> standOnLine12(WidgetTester tester) async {
        await startWithReview(tester, backend, size: short);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('All changes')));
        await letPageSettle(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');
        await tester.tap(codeLine(ReviewPage.pickerAtHead[11]));
        await letPageSettle(tester);
      }

      testWidgets('when k is pressed, '
          "then the code goes to helpers.dart's change, its line 1 in view.", (
        tester,
      ) async {
        await standOnLine12(tester);

        await pressKey(tester, LogicalKeyboardKey.keyK);
        await letPageSettle(tester);

        expect(inView(tester, helpersLine1), isTrue);
      });

      testWidgets(
        'when j is pressed, '
        "then its card stays open between line 41 and line 42, in the code's view.",
        (tester) async {
          await standOnLine12(tester);

          await pressKey(tester, LogicalKeyboardKey.keyJ);
          await letPageSettle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
            ),
            (between: true, inView: true),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, and your note on the review itself, its thread open alone in the code's place,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 9),
          view: ReviewPage.viewOf([
            ReviewPage.itselfNote,
            ReviewPage.itselfReply,
          ]),
        ),
      );

      testWidgets(
        "when Files and picker_test.dart's row are clicked in its list, "
        "then the list stays on Files, picker_test.dart's row in it, and no card stands, in it or alone.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openItsThread(tester);

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('picker_test.dart')));
          await letPageSettle(tester);

          expect(
            (
              row: inReviewList(
                find.text('picker_test.dart'),
              ).evaluate().length,
              cards: cardInList.evaluate().length + cardAlone.evaluate().length,
            ),
            (row: 1, cards: 0),
          );
        },
      );
    },
  );
}
