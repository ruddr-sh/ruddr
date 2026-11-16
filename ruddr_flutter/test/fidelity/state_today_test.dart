import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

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

/// Opens Sync v2's state on a day with a park, and rests the mouse on its
/// wait: The repeat, built from 15:00 to 15:40, parked at 16:10 on a
/// repeated finding and parked still, while the implementer built the next
/// one from 16:20 to 17:30, which its reviewer passed at 18:05.
Future<void> openTodayParked(WidgetTester tester) async {
  await showStatePage(
    tester,
    StatePage.backend(
      state: StatePage.today.copyWith(
        units: [
          StatePage.unit(
            'R1',
            'The repeat',
            status: UnitStatus.parked,
            place: 1,
            steps: [
              StatePage.step(UnitStepKind.started, 15, 0, 'implementer'),
              StatePage.step(UnitStepKind.done, 15, 40, 'implementer'),
              StatePage.step(
                UnitStepKind.findings,
                16,
                10,
                'reviewer',
                round: 3,
              ),
              StatePage.step(UnitStepKind.parked, 16, 10, 'reviewer', round: 3),
            ],
          ),
          StatePage.unit(
            'N1',
            'The next one',
            status: UnitStatus.passed,
            place: 2,
            steps: [
              StatePage.step(UnitStepKind.started, 16, 20, 'implementer'),
              StatePage.step(UnitStepKind.done, 17, 30, 'implementer'),
              StatePage.step(UnitStepKind.passed, 18, 5, 'reviewer'),
            ],
          ),
        ],
      ),
    ),
    StatePage.syncV2.id,
  );
  await openState(tester);
  await restMouseOn(tester, barOf('The repeat', TodayWork.wait).last);
}

void main() {
  testWidgets(
    'Given Sync v2 on a day with a unit parked at 16:10 and parked still, its state open, the mouse on its wait, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTodayParked(tester);

      final size = await captureWindow(tester, 'state-gtoday-parked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 on a day with a unit parked at 16:10 and parked still, its state open, the mouse on its wait, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTodayParked(tester);

      final size = await captureWindow(tester, 'state-gtoday-parked.dark');

      expect(size, desktopDrawing);
    },
  );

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
