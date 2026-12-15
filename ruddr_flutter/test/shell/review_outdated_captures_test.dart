import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a review's threads on lines a later commit moved past
// (A196), for the coordinator to hold to review.md's *A GitHub thread*
// and round 2's pin 5: given the window, the picker's outdated thread open
// in its pile at its foot, quoting its line as it was; the thread on a
// file gone from the review open alone in the code's place; the review's
// head saying a commit waits while you're in a thread (review/p5 D); and
// the phone's sheet on the outdated one.

/// The review with your note on the picker's line 12, changed since, and
/// your note on the model list, gone from the review, both outdated.
FakeBackend outdatedBackend() {
  final gone = ReviewPage.goneNote;
  return ReviewPage.backend(
    view: ReviewPage.viewOf([
      ReviewPage.changedNote,
      PageEntry(
        kind: gone.kind,
        at: gone.at,
        id: 'n2',
        note: 'n2',
        words: gone.words,
        path: gone.path,
        text: gone.text,
        address: gone.address,
      ),
    ]),
    review: ReviewPage.reviewOf(
      state: ReviewPage.stateOf(
        places: {
          'n1': (path: null, side: CodeSide.head),
          'n2': (path: null, side: CodeSide.head),
        },
      ),
    ),
  );
}

/// Opens the review given the window, its list on Threads, and clicks the
/// row reading [row].
Future<void> openRowGivenTheWindow(WidgetTester tester, String row) async {
  await startWithReview(tester, outdatedBackend());
  await openReviewExpanded(tester);
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords(row)));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given the review given the window, the picker's line 12 changed since your note on it and the model list gone from the review, in the light theme, "
    "when Threads and the picker's row are clicked in its list and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openRowGivenTheWindow(tester, 'Line 12  picker.dart');

      final size = await captureWindow(tester, 'review-outdated.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's line 12 changed since your note on it and the model list gone from the review, in the dark theme, "
    "when Threads and the picker's row are clicked in its list and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openRowGivenTheWindow(tester, 'Line 12  picker.dart');

      final size = await captureWindow(tester, 'review-outdated.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's line 12 changed since your note on it and the model list gone from the review, in the light theme, "
    "when Threads and the model list's row are clicked in its list and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openRowGivenTheWindow(tester, 'Lines 5–6  model_list.dart');

      final size = await captureWindow(tester, 'review-outdated-gone.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's line 12 changed since your note on it and the model list gone from the review, its picker's thread open from its row in Threads, in the light theme, "
    "when an agent's third commit comes, held while you're in the thread, and the window is captured, "
    "then the capture holds the review's head saying a commit waits.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = outdatedBackend();
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Line 12  picker.dart')));
      await letPageSettle(tester);
      backend.tellReview(
        ReviewPage.atThird(
          places: {
            'n1': (path: null, side: CodeSide.head),
            'n2': (path: null, side: CodeSide.head),
          },
        ),
      );
      await letPageSettle(tester);

      await captureWindow(tester, 'review-held-head.light');

      expect(find.textContaining('a commit waits'), findsOneWidget);
    },
  );

  testWidgets(
    "Given the review docked beside Design pages, the picker's line 12 changed since your note on it and the model list gone from the review, its picker's thread open from its row in Threads, in the light theme, "
    "when an agent's third commit comes, held while you're in the thread, and the window is captured, "
    "then the capture holds the review's bar saying a commit waits.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = outdatedBackend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await showReviewList(tester);
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Line 12  picker.dart')));
      await letPageSettle(tester);
      backend.tellReview(
        ReviewPage.atThird(
          places: {
            'n1': (path: null, side: CodeSide.head),
            'n2': (path: null, side: CodeSide.head),
          },
        ),
      );
      await letPageSettle(tester);

      await captureWindow(tester, 'review-held-docked.light');

      expect(find.text('A commit waits'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages open on the phone, the picker's line 12 changed since your note on it, its thread open in the sheet from its row in Threads, in the light theme, "
    "when an agent's third commit comes, held while you're in the thread, and the window is captured, "
    "then the capture holds the review's bar saying a commit waits.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = outdatedBackend();
      await openReviewOnPhone(tester, backend);
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Line 12  picker.dart')));
      await letPageSettle(tester);
      backend.tellReview(
        ReviewPage.atThird(
          places: {
            'n1': (path: null, side: CodeSide.head),
            'n2': (path: null, side: CodeSide.head),
          },
        ),
      );
      await letPageSettle(tester);

      await captureWindow(tester, 'review-held-phone.light');

      expect(find.textContaining('a commit waits'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages open on the phone, the picker's line 12 changed since your note on it, in the light theme, "
    "when Open review, its list's Threads and the picker's row are tapped and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, outdatedBackend());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Line 12  picker.dart')));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-outdated-phone.light');

      expect(size, phoneDrawing);
    },
  );
}
