import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewChecks;

import '../support/captures.dart';
import '../support/check_jobs.dart';
import '../support/check_logs.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of the list of a pull request's checks on the phone (A814; design page
// 163's states), for the coordinator. The desktop's are in
// test/shell/checks_list_captures_test.dart.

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
    "Given PR #212's review on the phone on its checks, all but nine of its 506 ended, in the light theme, "
    'when its list is captured so, as a job of it is opened, as one has failed, and as all have passed, '
    'then each capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = CheckLogs.backend(ManyChecks.still);
      await openReviewOnPhone(tester, backend);
      await openChecks(tester);

      final still = await captureWindow(tester, 'checks-list-still-phone');
      await pressOn(tester, checkLine('Bootstrap tests'));
      final opened = await captureWindow(tester, 'checks-list-opened-phone');
      await pressOn(tester, checkLine('Bootstrap tests'));
      await _come(tester, backend, ManyChecks.failed);
      final failed = await captureWindow(tester, 'checks-list-failed-phone');
      await _come(tester, backend, ManyChecks.ended);
      final passed = await captureWindow(tester, 'checks-list-passed-phone');

      expect({still, opened, failed, passed}, {phoneDrawing});
    },
  );

  testWidgets(
    "Given PR #212's review on the phone on its checks, all but nine of its 506 ended, in the dark theme, "
    'when its list is captured so, as a job of it is opened, as one has failed, and as all have passed, '
    'then each capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = CheckLogs.backend(ManyChecks.still);
      await openReviewOnPhone(tester, backend);
      await openChecks(tester);

      final still = await captureWindow(tester, 'checks-list-still-phone.dark');
      await pressOn(tester, checkLine('Bootstrap tests'));
      final opened = await captureWindow(
        tester,
        'checks-list-opened-phone.dark',
      );
      await pressOn(tester, checkLine('Bootstrap tests'));
      await _come(tester, backend, ManyChecks.failed);
      final failed = await captureWindow(
        tester,
        'checks-list-failed-phone.dark',
      );
      await _come(tester, backend, ManyChecks.ended);
      final passed = await captureWindow(
        tester,
        'checks-list-passed-phone.dark',
      );

      expect({still, opened, failed, passed}, {phoneDrawing});
    },
  );
}
