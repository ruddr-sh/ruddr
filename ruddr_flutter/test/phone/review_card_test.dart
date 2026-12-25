import 'package:flutter/widgets.dart' show EditableText, Widget;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPhoneCode;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetGrab;

import '../support/builds.dart' show builtOf;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../shell/review_outdated_test.dart' show line42;
import '../support/semantics.dart';
import 'review_itself_test.dart' show boxInList, phoneNote;
import 'review_outdated_test.dart' show openRowOnPhone, sheetThread;
import 'review_phone_test.dart' show phoneThreads;

// The review's one card on the phone (A213; review.md, *The thread you're
// in holds still*): the thread the sheet shows, or a new note's box in it,
// holds an agent's new head until the sheet goes back to its list or away.

/// The sheet's grab.
Finder get grabOfSheet =>
    find.descendant(of: reviewSheet, matching: find.byType(SheetGrab));

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, your note on the picker's line 41, and its thread open in the sheet from its row in Threads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
        ),
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and the sheet's grab is then swiped down by its height, "
        "then the review's bar no longer says a commit waits.",
        (tester) async {
          await openRowOnPhone(tester, backend, 'Line 41  picker.dart');
          backend.tellReview(
            ReviewPage.atThird(
              places: {
                'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head),
              },
            ),
          );
          await settle(tester);

          await tester.drag(
            grabOfSheet,
            Offset(0, tester.getSize(reviewSheet).height),
          );
          await settle(tester);

          expect(commitWaits, findsNothing);
        },
      );

      testWidgets(
        "when And here? is typed in its box, an agent's third commit pushes its lines down to 44, and A commit waits is tapped, "
        'then the sheet still shows its thread, on picker.dart 44, with your words in its box, no commit waiting (A513).',
        (tester) async {
          await openRowOnPhone(tester, backend, 'Line 41  picker.dart');
          await tester.enterText(
            inReviewSheet(find.byType(EditableText)),
            'And here?',
          );
          backend.tellReview(
            ReviewPage.atThird(
              places: {
                'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head),
              },
            ),
          );
          await settle(tester);

          await tester.tap(commitWaits);
          await settle(tester);

          expect(
            (
              on44: find
                  .descendant(
                    of: sheetThread,
                    matching: find.textContaining(
                      'On “picker.dart 44”',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
              words: inReviewSheet(find.text('And here?')).evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (on44: 1, words: 1, waits: 0),
          );
        },
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, "
        "then the review's bar says a commit waits, and it alone builds: neither the review nor its code does (A321).",
        (tester) async {
          await openRowOnPhone(tester, backend, 'Line 41  picker.dart');

          final built = await builtOf<Widget>(() async {
            backend.tellReview(
              ReviewPage.atThird(
                places: {
                  'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head),
                },
              ),
            );
            await settle(tester);
          });

          expect(
            (
              waits: commitWaits.evaluate().length,
              bar: built.whereType<PagePhoneBar>().isNotEmpty,
              review: built.whereType<ReviewPane>().length,
              code: built.whereType<ReviewPhoneCode>().length,
            ),
            (waits: 1, bar: true, review: 0, code: 0),
          );
        },
      );
    },
  );

  group('Given Design pages open on the phone, and its review open,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      "when Note is tapped on its bar, and an agent's third commit then comes, "
      "then the review's bar says a commit waits.",
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(phoneNote);
        await letPageSettle(tester);
        backend.tellReview(ReviewPage.atThird());
        await settle(tester);

        expect(commitWaits, findsOneWidget);
      },
    );

    testWidgets(
      "when Note is tapped on its bar, an agent's third commit then comes, and Threads is tapped, "
      "then no box stands in the list, and the review's bar no longer says a commit waits.",
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(phoneNote);
        await letPageSettle(tester);
        backend.tellReview(ReviewPage.atThird());
        await settle(tester);
        await tester.tap(phoneThreads);
        await settle(tester);

        expect(
          (
            box: boxInList.evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (box: 0, waits: 0),
        );
      },
    );

    testWidgets(
      "when Note is tapped on its bar, Files picked in its list, and an agent's third commit then comes, "
      "then the review's bar says no commit waits, the box out of sight.",
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(phoneNote);
        await letPageSettle(tester);
        final boxes = boxInList.hitTestable().evaluate().length;
        await tester.tap(inReviewList(find.text('Files')));
        await letPageSettle(tester);
        backend.tellReview(ReviewPage.atThird());
        await settle(tester);

        expect(
          (
            written: boxes,
            box: boxInList.hitTestable().evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (written: 1, box: 0, waits: 0),
        );
      },
    );

    testWidgets(
      "when picker.dart is opened, its line 42 long-pressed, an agent's third commit then comes, and Threads is tapped, "
      "then no box stands in the sheet, and the review's bar no longer says a commit waits.",
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'picker.dart');
        await tester.longPress(phoneText(line42.trimLeft()));
        await letPageSettle(tester);
        backend.tellReview(ReviewPage.atThird());
        await settle(tester);
        await tester.tap(phoneThreads);
        await settle(tester);

        expect(
          (
            box: inReviewSheet(find.byType(EditableText)).evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (box: 0, waits: 0),
        );
      },
    );

    testWidgets(
      "when picker.dart is opened, its line 42 long-pressed, Why here? typed in the box, an agent's third commit then comes, and Send is tapped, "
      "then the sheet shows the saved note's thread, and the review's bar says a commit waits.",
      (tester) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'picker.dart');
        await tester.longPress(phoneText(line42.trimLeft()));
        await letPageSettle(tester);
        await tester.enterText(
          inReviewSheet(find.byType(EditableText)),
          'Why here?',
        );
        await tester.pump();
        backend.tellReview(ReviewPage.atThird());
        await settle(tester);
        await tester.tap(inReviewSheet(find.text('Add note')));
        await settle(tester);

        expect(
          (
            thread: sheetThread.evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (thread: 1, waits: 1),
        );
      },
    );
  });
}
