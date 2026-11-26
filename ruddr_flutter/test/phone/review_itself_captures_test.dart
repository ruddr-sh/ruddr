import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_itself_test.dart' show phoneNote;

// Captures of a note on the review itself on the phone (A159), for the
// coordinator to hold to review.md's round 4: Note's box at the top of the
// sheet's threads, your note on lines 42 to 43 under it.

/// The review on the phone, Note's box at the top of the sheet's threads,
/// your note on lines 42 to 43 under it.
Future<void> showNoteOnPhone(WidgetTester tester) async {
  await openReviewOnPhone(
    tester,
    ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
  );
  await tester.tap(phoneNote);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given the review on the phone, Note's box at the top of the sheet's threads, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNoteOnPhone(tester);

      final size = await captureWindow(tester, 'review-itself-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review on the phone, Note's box at the top of the sheet's threads, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNoteOnPhone(tester);

      final size = await captureWindow(tester, 'review-itself-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
