import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_marks.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of what marks a whole file, or what a row names, on the desktop
// (A504): the code's head once all of the file is reviewed, its mark the
// green check, and a row's menu under the pointer.

void main() {
  testWidgets(
    "Given the picker's review given the window, picker.dart picked in its list, and the light theme, "
    'when Mark file reviewed is clicked and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewOnFile(tester, 'picker.dart');

      await pressHeadMark(tester);

      final size = await captureWindow(
        tester,
        'review-mark-window-reviewed.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the picker's review given the window, and the light theme, "
    'when picker.dart\'s row is right-clicked and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);

      await askRow(tester, treeRowOf('picker.dart'));

      final size = await captureWindow(tester, 'review-mark-window-menu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the picker's review given the window, picker.dart picked in its list, and the dark theme, "
    'when Mark file reviewed is clicked and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewOnFile(tester, 'picker.dart');

      await pressHeadMark(tester);

      final size = await captureWindow(
        tester,
        'review-mark-window-reviewed.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given the picker's review given the window, and the dark theme, "
      'when picker.dart\'s row is right-clicked and the window is captured, '
      'then the capture is the size of the window.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startWithReview(tester, ReviewPage.backend());
    await openReviewExpanded(tester);

    await askRow(tester, treeRowOf('picker.dart'));

    final size = await captureWindow(tester, 'review-mark-window-menu.dark');

    expect(size, desktopDrawing);
  });
}
