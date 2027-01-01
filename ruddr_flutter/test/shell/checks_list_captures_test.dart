import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewChecks;

import '../support/captures.dart';
import '../support/check_jobs.dart';
import '../support/check_logs.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/system.dart';

// Captures of the list of a pull request's checks (A814; design page 163's states),
// for the coordinator. The phone's are in test/phone/checks_list_captures_test.dart.

/// As wide as a desktop drawing, and tall enough for the page's list.
const _window = Size(1280, 1080);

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
    "Given PR #212's review given the window on its checks, its 506 checks just begun, in the light theme, "
    'when its list is captured so, as all but nine end, as a job of it is opened, as one has failed, as all have passed, and with fourteen checks, '
    'then each capture is as large as the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = CheckLogs.backend(ManyChecks.begun);
      await openChecksOn(tester, backend, window: _window);

      final begun = await captureWindow(tester, 'checks-list-begun');
      await _come(tester, backend, ManyChecks.still);
      final still = await captureWindow(tester, 'checks-list-still');
      await pressOn(tester, checkLine('Bootstrap tests'));
      final opened = await captureWindow(tester, 'checks-list-opened');
      await pressOn(tester, checkLine('Bootstrap tests'));
      await _come(tester, backend, ManyChecks.failed);
      final failed = await captureWindow(tester, 'checks-list-failed');
      await _come(tester, backend, ManyChecks.ended);
      final passed = await captureWindow(tester, 'checks-list-passed');
      await _come(tester, backend, fewChecks);
      final few = await captureWindow(tester, 'checks-list-few');

      expect({begun, still, opened, failed, passed, few}, {_window});
    },
  );

  testWidgets(
    "Given PR #212's review given the window on its checks, its 506 checks just begun, in the dark theme, "
    'when its list is captured so, as all but nine end, as a job of it is opened, as one has failed, as all have passed, and with fourteen checks, '
    'then each capture is as large as the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = CheckLogs.backend(ManyChecks.begun);
      await openChecksOn(tester, backend, window: _window);

      final begun = await captureWindow(tester, 'checks-list-begun.dark');
      await _come(tester, backend, ManyChecks.still);
      final still = await captureWindow(tester, 'checks-list-still.dark');
      await pressOn(tester, checkLine('Bootstrap tests'));
      final opened = await captureWindow(tester, 'checks-list-opened.dark');
      await pressOn(tester, checkLine('Bootstrap tests'));
      await _come(tester, backend, ManyChecks.failed);
      final failed = await captureWindow(tester, 'checks-list-failed.dark');
      await _come(tester, backend, ManyChecks.ended);
      final passed = await captureWindow(tester, 'checks-list-passed.dark');
      await _come(tester, backend, fewChecks);
      final few = await captureWindow(tester, 'checks-list-few.dark');

      expect({begun, still, opened, failed, passed, few}, {_window});
    },
  );
}
