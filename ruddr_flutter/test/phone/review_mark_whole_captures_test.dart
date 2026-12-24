import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/review_fixtures.dart';
import '../support/review_marks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of what marks a whole file, or what a row names, on the phone
// (A504): the check last in the code's head, before and once all of the file
// is reviewed, over a long name on a phone 360 points wide too, and a row's
// menu in its sheet.

/// A phone as narrow as Android's usual ones.
const narrow = Size(360, 780);

/// A file whose name is longer than the head.
const longName =
    'ruddr_flutter/lib/src/shell/subscription_limits_resume_automatically_panel.dart';

void main() {
  testWidgets(
    "Given steps.dart's review open on the phone, a file of 40 changes, and the light theme, "
    'when its code shows and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = ReviewPage.backend(
        review: reviewOfChanges('lib/steps.dart', 40),
      );
      await openReviewOnPhone(tester, backend);

      await openOnPhone(tester, 'steps.dart');

      final size = await captureWindow(tester, 'review-mark-head.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given steps.dart's review open on the phone, a file of 40 changes, its code shown, and the light theme, "
    'when its check is tapped and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = ReviewPage.backend(
        review: reviewOfChanges('lib/steps.dart', 40),
      );
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'steps.dart');

      await pressHeadMark(tester);

      final size = await captureWindow(
        tester,
        'review-mark-head-reviewed.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review of a file with a long name open on a phone 360 points wide, and the light theme, "
    'when its code shows and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = ReviewPage.backend(review: reviewOfChanges(longName, 3));
      await openReviewOnPhone(tester, backend, size: narrow);

      await openOnPhone(tester, longName.split('/').last);

      final size = await captureWindow(tester, 'review-mark-head-360.light');

      expect(size, narrow);
    },
  );

  testWidgets(
    "Given the review of a file with a long name open on a phone 360 points wide, its code shown, and the light theme, "
    'when its check is tapped and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = ReviewPage.backend(review: reviewOfChanges(longName, 3));
      await openReviewOnPhone(tester, backend, size: narrow);
      await openOnPhone(tester, longName.split('/').last);

      await pressHeadMark(tester);

      final size = await captureWindow(
        tester,
        'review-mark-head-360-reviewed.light',
      );

      expect(size, narrow);
    },
  );

  testWidgets(
    "Given the picker's review open on the phone's list, and the light theme, "
    'when picker.dart\'s row is held and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, ReviewPage.backend());

      await holdRow(tester, 'picker.dart');

      final size = await captureWindow(tester, 'review-mark-row-menu.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given steps.dart's review open on the phone, a file of 40 changes, and the dark theme, "
    'when its code shows and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = ReviewPage.backend(
        review: reviewOfChanges('lib/steps.dart', 40),
      );
      await openReviewOnPhone(tester, backend);

      await openOnPhone(tester, 'steps.dart');

      final size = await captureWindow(tester, 'review-mark-head.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given steps.dart's review open on the phone, a file of 40 changes, its code shown, and the dark theme, "
    'when its check is tapped and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = ReviewPage.backend(
        review: reviewOfChanges('lib/steps.dart', 40),
      );
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'steps.dart');

      await pressHeadMark(tester);

      final size = await captureWindow(
        tester,
        'review-mark-head-reviewed.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review of a file with a long name open on a phone 360 points wide, and the dark theme, "
    'when its code shows and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = ReviewPage.backend(review: reviewOfChanges(longName, 3));
      await openReviewOnPhone(tester, backend, size: narrow);

      await openOnPhone(tester, longName.split('/').last);

      final size = await captureWindow(tester, 'review-mark-head-360.dark');

      expect(size, narrow);
    },
  );

  testWidgets(
    "Given the review of a file with a long name open on a phone 360 points wide, its code shown, and the dark theme, "
    'when its check is tapped and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = ReviewPage.backend(review: reviewOfChanges(longName, 3));
      await openReviewOnPhone(tester, backend, size: narrow);
      await openOnPhone(tester, longName.split('/').last);

      await pressHeadMark(tester);

      final size = await captureWindow(
        tester,
        'review-mark-head-360-reviewed.dark',
      );

      expect(size, narrow);
    },
  );

  testWidgets(
    "Given the picker's review open on the phone's list, and the dark theme, "
    'when picker.dart\'s row is held and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, ReviewPage.backend());

      await holdRow(tester, 'picker.dart');

      final size = await captureWindow(tester, 'review-mark-row-menu.dark');

      expect(size, phoneDrawing);
    },
  );
}
