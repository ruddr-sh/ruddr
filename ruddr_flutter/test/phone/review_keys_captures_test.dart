import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/keys_review_fixtures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_checks.dart' show openChecks;
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a pull request's review on the phone with each page under its key
// (A788), for the coordinator to hold to design page 155's `#phone`: its list as it
// opens, on Threads, and on Checks.

void main() {
  testWidgets(
    "Given harbor's PR #5710 on the phone, its list on Threads, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, KeysReview.backend());

      final size = await captureWindow(
        tester,
        'review-keys-phone-threads.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 on the phone, its list on Threads, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, KeysReview.backend());

      final size = await captureWindow(
        tester,
        'review-keys-phone-threads.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 on the phone, its list on Checks, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, KeysReview.backend());
      await openChecks(tester);

      final size = await captureWindow(
        tester,
        'review-keys-phone-checks.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given harbor's PR #5710 on the phone, its list on Checks, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, KeysReview.backend());
      await openChecks(tester);

      final size = await captureWindow(tester, 'review-keys-phone-checks.dark');

      expect(size, phoneDrawing);
    },
  );
}
