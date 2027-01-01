import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pull_checks.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;

// Captures of a PR's checks in its review (A488), for the coordinator to hold
// to design page 155's `#list-checks`: PR #212 given the window, one of its
// checks failed and rested on, one running; and one of them cancelled beside
// one that failed (S897). The phone's are in
// test/phone/review_checks_captures_test.dart.

void main() {
  testWidgets(
    "Given PR #212's review given the window, on its checks, the mouse on the one that failed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, MadeChecks.backend(MadeChecks.drawn));
      await openReviewExpanded(tester);
      await openChecksAlone(tester);
      await restOn(tester, checkLine(MadeChecks.failedName));

      final size = await captureWindow(tester, 'review-checks.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, on its checks, the mouse on the one that failed, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, MadeChecks.backend(MadeChecks.drawn));
      await openReviewExpanded(tester);
      await openChecksAlone(tester);
      await restOn(tester, checkLine(MadeChecks.failedName));

      final size = await captureWindow(tester, 'review-checks.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, on its checks, one failed, one cancelled and one passed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (S897).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        MadeChecks.backend(MadeChecks.withCancelled),
      );
      await openReviewExpanded(tester);
      await openChecksAlone(tester);

      final size = await captureWindow(tester, 'review-checks-cancelled.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, on its checks, one failed, one cancelled and one passed, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing (S897).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        MadeChecks.backend(MadeChecks.withCancelled),
      );
      await openReviewExpanded(tester);
      await openChecksAlone(tester);

      final size = await captureWindow(tester, 'review-checks-cancelled.dark');

      expect(size, desktopDrawing);
    },
  );
}
