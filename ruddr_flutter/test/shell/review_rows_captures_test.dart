import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show mouseIn;
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of the picker's review given the window, the pointer resting on
// the picker's name in its row: the row reads its lines added and removed,
// and no tip of its path covers the rows under it (L281).

/// The picker's review given the window, the pointer resting on the
/// picker's name in its row.
Future<void> restOnPicker(WidgetTester tester) async {
  await startWithReview(tester, ReviewPage.backend());
  await openReviewExpanded(tester);
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(inReviewList(find.text('picker.dart'))));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given the picker's review given the window, the pointer resting on the picker's row, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await restOnPicker(tester);

      final size = await captureWindow(tester, 'review-row-rest.light');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );

  testWidgets(
    "Given the picker's review given the window, the pointer resting on the picker's row, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await restOnPicker(tester);

      final size = await captureWindow(tester, 'review-row-rest.dark');

      expect(size, tester.view.physicalSize / tester.view.devicePixelRatio);
    },
  );
}
