import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a PR's checks in its review on the phone (A488), for the
// coordinator to hold to design page 116's `#ph-open` and `#ph-checks`: the
// row in the review's list, and the checks on their own screen.

void main() {
  testWidgets(
    "Given PR #212's review on the phone, Checks in its list, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, PullChecks.backend(PullChecks.drawn));

      final size = await captureWindow(
        tester,
        'review-checks-phone-list.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, Checks in its list, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, PullChecks.backend(PullChecks.drawn));

      final size = await captureWindow(tester, 'review-checks-phone-list.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's checks on the phone, on their own screen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, PullChecks.backend(PullChecks.drawn));
      await openChecks(tester);

      final size = await captureWindow(tester, 'review-checks-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's checks on the phone, on their own screen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, PullChecks.backend(PullChecks.drawn));
      await openChecks(tester);

      final size = await captureWindow(tester, 'review-checks-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
