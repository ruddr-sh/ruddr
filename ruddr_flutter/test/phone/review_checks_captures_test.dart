import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a PR's checks in its review on the phone (A488, A788), for the
// coordinator to hold to design page 155's `#phone`: the review's list as it
// opens, on its Threads, and on its Checks.

void main() {
  testWidgets(
    "Given PR #212's review on the phone, its list on its Threads, in the light theme, "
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
    "Given PR #212's review on the phone, its list on its Threads, in the dark theme, "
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
    "Given PR #212's review on the phone, its list on its Checks, in the light theme, "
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
    "Given PR #212's review on the phone, its list on its Checks, in the dark theme, "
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
