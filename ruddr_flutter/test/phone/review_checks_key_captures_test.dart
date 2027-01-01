import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewChecks;

import '../support/captures.dart';
import '../support/checks_key.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of the key of a pull request's checks on the phone as they run and end
// (A809), for the coordinator. The desktop's are in
// test/shell/review_checks_key_captures_test.dart.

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
    "Given PR #212's review on the phone, its 48 checks begun and none ended, in the light theme, "
    'when it is captured so, as all but 9 end, as 2 of those have failed, as the rest pass, and once all pass, '
    'then each capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = MadeChecks.backend(counted(48, running: 48));
      await openReviewOnPhone(tester, backend);

      final begun = await captureWindow(tester, 'checks-key-begun-phone');
      await _come(tester, backend, counted(48, running: 9));
      final some = await captureWindow(tester, 'checks-key-some-phone');
      await _come(tester, backend, counted(48, running: 9, failed: 2));
      final failing = await captureWindow(tester, 'checks-key-failing-phone');
      await _come(tester, backend, counted(48, failed: 2));
      final failed = await captureWindow(tester, 'checks-key-failed-phone');
      await _come(tester, backend, counted(48));
      final passed = await captureWindow(tester, 'checks-key-passed-phone');

      expect({begun, some, failing, failed, passed}, {phoneDrawing});
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its 48 checks begun and none ended, in the dark theme, "
    'when it is captured so, as all but 9 end, as 2 of those have failed, as the rest pass, and once all pass, '
    'then each capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = MadeChecks.backend(counted(48, running: 48));
      await openReviewOnPhone(tester, backend);

      final begun = await captureWindow(tester, 'checks-key-begun-phone.dark');
      await _come(tester, backend, counted(48, running: 9));
      final some = await captureWindow(tester, 'checks-key-some-phone.dark');
      await _come(tester, backend, counted(48, running: 9, failed: 2));
      final failing = await captureWindow(
        tester,
        'checks-key-failing-phone.dark',
      );
      await _come(tester, backend, counted(48, failed: 2));
      final failed = await captureWindow(
        tester,
        'checks-key-failed-phone.dark',
      );
      await _come(tester, backend, counted(48));
      final passed = await captureWindow(
        tester,
        'checks-key-passed-phone.dark',
      );

      expect({begun, some, failing, failed, passed}, {phoneDrawing});
    },
  );
}
