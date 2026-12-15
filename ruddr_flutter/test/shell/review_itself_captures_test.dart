import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_itself_test.dart' show itselfRow;

// Captures of a note on the review itself (A159), for the coordinator to
// hold to review.md's round 4 and round 5's *Threads*: given the window,
// its thread open alone in the code's place, The review waiting on you over
// line 12 answered in the list's Threads. The phone's are in test/phone/review_itself_captures_test.dart.

/// The review given the window, its list on Threads, the thread on the
/// review itself open alone in the code's place.
Future<void> showItsThread(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      row: ReviewPage.row.copyWith(sentUpTo: 9),
      view: ReviewPage.viewOf([
        ReviewPage.itselfNote,
        ReviewPage.itselfReply,
        ReviewPage.removedNote,
      ]),
    ),
  );
  await openReviewExpanded(tester);
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(itselfRow);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given the review given the window, its thread on the review itself open alone in the code's place, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showItsThread(tester);

      final size = await captureWindow(tester, 'review-itself.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, its thread on the review itself open alone in the code's place, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showItsThread(tester);

      final size = await captureWindow(tester, 'review-itself.dark');

      expect(size, desktopDrawing);
    },
  );
}
