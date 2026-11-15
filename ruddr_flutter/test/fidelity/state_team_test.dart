import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Design page 8's A dot a unit (A92), beside the page's dteam.

/// Opens Sync v2's team's strip with its units, and rests the mouse on
/// Crash on an empty table's dot, the second in the reviewer's row.
Future<void> openTeamResting(WidgetTester tester) async {
  await showStatePage(
    tester,
    StatePage.backend(state: StatePage.team),
    StatePage.syncV2.id,
  );
  await openTeamStrip(tester);
  await restMouseOn(tester, unitDotOf('Crash on an empty table'));
}

void main() {
  testWidgets(
    "Given Sync v2's team's strip open with its units, the mouse on Crash on an empty table's dot, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTeamResting(tester);

      final size = await captureWindow(tester, 'state-dteam.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's team's strip open with its units, the mouse on Crash on an empty table's dot, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTeamResting(tester);

      final size = await captureWindow(tester, 'state-dteam.dark');

      expect(size, desktopDrawing);
    },
  );
}
