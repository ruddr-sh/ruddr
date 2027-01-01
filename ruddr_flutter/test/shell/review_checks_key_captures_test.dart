import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewChecks;

import '../support/captures.dart';
import '../support/checks_key.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of the key of a pull request's checks as they run and end (A809), for the
// coordinator: none ended, all but 9, 2 of them failed, all ended with those 2, and
// all passed. The phone's are in test/phone/review_checks_key_captures_test.dart.

/// Has [checks] come to the review, and waits out what that moves.
Future<void> _come(
  WidgetTester tester,
  FakeBackend backend,
  ReviewChecks checks,
) async {
  backend.tellReview(MadeChecks.reviewOf(checks));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given PR #212's review given the window, its 48 checks begun and none ended, in the light theme, "
    'when it is captured so, as all but 9 end, as 2 of those have failed, as the rest pass, and once all pass, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = MadeChecks.backend(counted(48, running: 48));
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      final begun = await captureWindow(tester, 'checks-key-begun');
      await _come(tester, backend, counted(48, running: 9));
      final some = await captureWindow(tester, 'checks-key-some');
      await _come(tester, backend, counted(48, running: 9, failed: 2));
      final failing = await captureWindow(tester, 'checks-key-failing');
      await _come(tester, backend, counted(48, failed: 2));
      final failed = await captureWindow(tester, 'checks-key-failed');
      await _come(tester, backend, counted(48));
      final passed = await captureWindow(tester, 'checks-key-passed');

      expect({begun, some, failing, failed, passed}, {desktopDrawing});
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its 48 checks begun and none ended, in the dark theme, "
    'when it is captured so, as all but 9 end, as 2 of those have failed, as the rest pass, and once all pass, '
    'then each capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = MadeChecks.backend(counted(48, running: 48));
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      final begun = await captureWindow(tester, 'checks-key-begun.dark');
      await _come(tester, backend, counted(48, running: 9));
      final some = await captureWindow(tester, 'checks-key-some.dark');
      await _come(tester, backend, counted(48, running: 9, failed: 2));
      final failing = await captureWindow(tester, 'checks-key-failing.dark');
      await _come(tester, backend, counted(48, failed: 2));
      final failed = await captureWindow(tester, 'checks-key-failed.dark');
      await _come(tester, backend, counted(48));
      final passed = await captureWindow(tester, 'checks-key-passed.dark');

      expect({begun, some, failing, failed, passed}, {desktopDrawing});
    },
  );
}
