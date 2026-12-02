import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show FakeFrame;
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/side_lines.dart';
import '../support/system.dart';

// Captures of a review docked beside its chat (L278): in a 1920 window, its
// panel dragged as wide as it goes, the list in a column at the code's
// left; and at a desktop drawing's size, at the panel's drawn width, the
// list in the code's place, as its button shows it.

/// A window wide enough for a panel dragged wide to hold both.
const wideWindow = Size(1920, 1080);

/// The review docked in a 1920 window, its panel dragged as wide as it goes.
Future<void> showWide(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(),
    frame: FakeFrame(),
    size: wideWindow,
  );
  await openReviewDocked(tester);
  await dragMouse(tester, panelLineOf(tester), -wideWindow.width / 2);
  await letPageSettle(tester);
}

/// The review docked at a desktop drawing's size, at the panel's drawn
/// width, its list shown in the code's place.
Future<void> showNarrow(WidgetTester tester) async {
  await startWithReview(tester, ReviewPage.backend(), frame: FakeFrame());
  await openReviewDocked(tester);
  await showReviewList(tester);
}

void main() {
  testWidgets(
    'Given the review docked in a 1920 window, its panel dragged as wide as it goes, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWide(tester);

      final size = await captureWindow(tester, 'review-beside-wide.light');

      expect(size, wideWindow);
    },
  );

  testWidgets(
    'Given the review docked in a 1920 window, its panel dragged as wide as it goes, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showWide(tester);

      final size = await captureWindow(tester, 'review-beside-wide.dark');

      expect(size, wideWindow);
    },
  );

  testWidgets(
    "Given the review docked at the panel's drawn width, its list shown in the code's place, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNarrow(tester);

      final size = await captureWindow(tester, 'review-beside-narrow.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review docked at the panel's drawn width, its list shown in the code's place, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNarrow(tester);

      final size = await captureWindow(tester, 'review-beside-narrow.dark');

      expect(size, desktopDrawing);
    },
  );
}
