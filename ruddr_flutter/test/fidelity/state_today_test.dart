import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Design page 8's G, Today and Next (A91b), beside the page's gtoday.

/// Opens Sync v2's state with its team's units, as you come back to it,
/// and rests the mouse on Batch retries' block, the first of the
/// implementer's Next: at the drawing's size, Next fits it and says how
/// many more.
Future<void> openTodayResting(WidgetTester tester) async {
  await showStatePage(
    tester,
    StatePage.backend(state: StatePage.today),
    StatePage.syncV2.id,
  );
  await openState(tester);
  await restMouseOn(tester, nextBlockOf('Batch retries'));
}

void main() {
  testWidgets(
    "Given Sync v2 coming back with its team's units, its state open, the mouse on Schema export, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTodayResting(tester);

      final size = await captureWindow(tester, 'state-gtoday.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, its state open, the mouse on Schema export, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTodayResting(tester);

      final size = await captureWindow(tester, 'state-gtoday.dark');

      expect(size, desktopDrawing);
    },
  );
}
