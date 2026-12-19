import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetThread;

import '../shell/review_outdated_test.dart' show quotedIn;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// A review's threads on lines a later commit moved past, on the phone
// (A196): a row in the list's Threads opens each in the page's sheet, as
// today, one whose lines moved naming them where they are now (S284), one
// outdated quoting its lines as they were.

/// The thread the sheet shows.
Finder get sheetThread => inReviewSheet(find.byType(SheetThread));

/// Opens the review on the phone on [backend], then its list's Threads,
/// and taps the row reading [row], waiting out what each moves.
Future<void> openRowOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  String row,
) async {
  await openReviewOnPhone(tester, backend);
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords(row)));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages open on the phone, and your note on the picker's line 40 as its first commit left it, which the second pushed down to 41, "
    "when Open review, its list's Threads and your note's row are tapped, "
    'then the sheet comes up on your thread, on picker.dart 41.',
    (tester) async {
      await openRowOnPhone(
        tester,
        ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
        ),
        'Line 41  picker.dart',
      );

      expect(
        find.descendant(
          of: sheetThread,
          matching: find.textContaining(
            'On “picker.dart 41”',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, and your note on the picker's line 12 as its first commit wrote it, which the second changed since, "
    "when Open review, its list's Threads and your note's row are tapped, "
    'then the sheet comes up on your thread, quoting its line 12 as the first commit wrote it.',
    (tester) async {
      await openRowOnPhone(
        tester,
        ReviewPage.placedBackend(ReviewPage.changedNote),
        'Line 12  picker.dart',
      );

      expect(
        quotedIn(tester, sheetThread),
        '12     final chosen = ref.watch(chosenProvider);',
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review, '
    "when Open review, its list's Threads and your note's row are tapped, "
    'then the sheet comes up on your thread, quoting its lines 5 and 6 as the first commit wrote them.',
    (tester) async {
      await openRowOnPhone(
        tester,
        ReviewPage.placedBackend(ReviewPage.goneNote),
        'Lines 5–6  model_list.dart',
      );

      expect(
        quotedIn(tester, sheetThread),
        '5   final List<Model> models;\n'
        '6   final Model? picked;',
      );
    },
  );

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

      testWidgets("when an agent's third commit pushes its lines down to 44, "
          'then the sheet still shows your thread on picker.dart 41.', (
        tester,
      ) async {
        await openRowOnPhone(tester, backend, 'Line 41  picker.dart');

        backend.tellReview(
          ReviewPage.atThird(
            places: {
              'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head),
            },
          ),
        );
        await settle(tester);

        expect(
          find.descendant(
            of: sheetThread,
            matching: find.textContaining(
              'On “picker.dart 41”',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when an agent's third commit pushes its lines down to 44, "
          "then the review's bar says a commit waits.", (tester) async {
        await openRowOnPhone(tester, backend, 'Line 41  picker.dart');

        backend.tellReview(
          ReviewPage.atThird(
            places: {
              'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head),
            },
          ),
        );
        await settle(tester);

        expect(find.textContaining('a commit waits'), findsOneWidget);
      });

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and Android's Back then takes the sheet back to its list, "
        "then your thread's row there reads line 44.",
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

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(
            inReviewList(findWords('Line 44  picker.dart')),
            findsOneWidget,
          );
        },
      );
    },
  );
}
