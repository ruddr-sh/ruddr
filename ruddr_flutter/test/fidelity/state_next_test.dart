import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Design page 47's Next (design/state/round3.html, `#next-a` and
// `#next-alone`; state-r3/p2 A): each lane names its next unit, the
// coordinator's holds the land queue, and Next › opens the queues alone; on
// the phone upright, the lands first, Next on the selector opening them.

/// A desktop window where Today and Next is as wide as the page draws it,
/// 660.
const next660 = Size(1052, 800);

/// Opens Sync v2's state with its land queue on the desktop, in [next660].
Future<void> openLandingOnDesktop(WidgetTester tester) async {
  await showStatePage(
    tester,
    StatePage.backend(state: StatePage.landing),
    StatePage.syncV2.id,
    window: next660,
  );
  await openState(tester);
}

/// Opens Sync v2's state with its land queue upright on the phone.
Future<void> openLandingOnPhone(WidgetTester tester) async {
  await showStatePageOnPhone(
    tester,
    StatePage.backend(state: StatePage.landing),
    StatePage.syncV2.id,
  );
  await openState(tester);
}

void main() {
  testWidgets(
    'Given Sync v2 with its land queue, its state open in a window 1052 wide, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLandingOnDesktop(tester);

      expect(await captureWindow(tester, 'a246/next-a.light'), next660);
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, its state open in a window 1052 wide, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLandingOnDesktop(tester);

      expect(await captureWindow(tester, 'a246/next-a.dark'), next660);
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, its state open on Next › in a window 1052 wide, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLandingOnDesktop(tester);
      await tapAndLetEnd(tester, nextOverColumn);

      expect(await captureWindow(tester, 'a246/next-alone.light'), next660);
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, its state open on Next › in a window 1052 wide, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLandingOnDesktop(tester);
      await tapAndLetEnd(tester, nextOverColumn);

      expect(await captureWindow(tester, 'a246/next-alone.dark'), next660);
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, its state open upright on the phone, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLandingOnPhone(tester);

      expect(
        await captureWindow(tester, 'a246/phone-next.light'),
        phoneDrawing,
      );
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, its state open upright on the phone, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLandingOnPhone(tester);

      expect(await captureWindow(tester, 'a246/phone-next.dark'), phoneDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, its state open upright on the phone, Next chosen, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLandingOnPhone(tester);
      await tapAndLetEnd(tester, zoomTab('Next'));

      expect(
        await captureWindow(tester, 'a246/phone-next-alone.light'),
        phoneDrawing,
      );
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, its state open upright on the phone, Next chosen, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openLandingOnPhone(tester);
      await tapAndLetEnd(tester, zoomTab('Next'));

      expect(
        await captureWindow(tester, 'a246/phone-next-alone.dark'),
        phoneDrawing,
      );
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, Schema export queued after A3\'s land and Offline banner wraps held until A3 lands, its state open on Next › in a window 1052 wide, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showStatePage(
        tester,
        StatePage.backend(state: StatePage.waitingOnA3),
        StatePage.syncV2.id,
        window: next660,
      );
      await openState(tester);
      await tapAndLetEnd(tester, nextOverColumn);

      expect(await captureWindow(tester, 's407/next-alone.light'), next660);
    },
  );

  testWidgets(
    'Given Sync v2 with its land queue, Schema export queued after A3\'s land and Offline banner wraps held until A3 lands, its state open on Next › in a window 1052 wide, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showStatePage(
        tester,
        StatePage.backend(state: StatePage.waitingOnA3),
        StatePage.syncV2.id,
        window: next660,
      );
      await openState(tester);
      await tapAndLetEnd(tester, nextOverColumn);

      expect(await captureWindow(tester, 's407/next-alone.dark'), next660);
    },
  );
}
