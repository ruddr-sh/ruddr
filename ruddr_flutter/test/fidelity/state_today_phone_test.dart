import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Design page 8's round 2 (design/state/round2.html, v2), Today and Next on
// the phone, settled as B with the owner's notes: its states b, bnext, side
// and full, each under one name across the devices, by its width: b at
// 412, bnext at 412 and 1280, side at 915 and 1280, full at 915.

/// Opens Sync v2's state with its team's units, as you come back to it, on
/// the phone in [window], upright as the phone's drawing unless given.
Future<void> openOnPhone(
  WidgetTester tester, {
  Size window = phoneDrawing,
}) async {
  await showStatePageOnPhone(
    tester,
    StatePage.backend(state: StatePage.today),
    StatePage.syncV2.id,
    window: window,
  );
  await openState(tester);
}

/// Opens Sync v2's state with its team's units, as you come back to it, in
/// a desktop window the size of a drawing.
Future<void> openOnDesktop(WidgetTester tester) async {
  await showStatePage(
    tester,
    StatePage.backend(state: StatePage.today),
    StatePage.syncV2.id,
  );
  await openState(tester);
}

/// Chooses Next on the selector, the queues alone.
Future<void> chooseNext(WidgetTester tester) =>
    tapAndLetEnd(tester, zoomTab('Next'));

/// Puts the state full screen by its button.
Future<void> expand(WidgetTester tester) => tapAndLetEnd(
  tester,
  inState(
    find.byWidgetPredicate(
      (widget) => widget is IconButtonGhost && widget.label == 'Expand',
    ),
  ),
);

void main() {
  testWidgets(
    "Given Sync v2's state open upright on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(tester);

      expect(await captureWindow(tester, 'a98/b.412.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open upright on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(tester);

      expect(await captureWindow(tester, 'a98/b.412.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open upright on the phone, Next chosen, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(tester);
      await chooseNext(tester);

      expect(await captureWindow(tester, 'a98/bnext.412.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open upright on the phone, Next chosen, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(tester);
      await chooseNext(tester);

      expect(await captureWindow(tester, 'a98/bnext.412.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's state open on the desktop, Next chosen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(tester);
      await chooseNext(tester);

      expect(
        await captureWindow(tester, 'a98/bnext.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync v2's state open on the desktop, Next chosen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(tester);
      await chooseNext(tester);

      expect(
        await captureWindow(tester, 'a98/bnext.1280.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync v2's state open on the phone turned sideways, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the phone turned.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(tester, window: phoneSideways);

      expect(await captureWindow(tester, 'a98/side.915.light'), phoneSideways);
    },
  );

  testWidgets(
    "Given Sync v2's state open on the phone turned sideways, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the phone turned.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(tester, window: phoneSideways);

      expect(await captureWindow(tester, 'a98/side.915.dark'), phoneSideways);
    },
  );

  testWidgets("Given Sync v2's state open on the desktop, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openOnDesktop(tester);

    expect(await captureWindow(tester, 'a98/side.1280.light'), desktopDrawing);
  });

  testWidgets("Given Sync v2's state open on the desktop, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openOnDesktop(tester);

    expect(await captureWindow(tester, 'a98/side.1280.dark'), desktopDrawing);
  });

  testWidgets(
    "Given Sync v2's state full screen on the phone turned sideways, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the phone turned.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(tester, window: phoneSideways);
      await expand(tester);

      expect(await captureWindow(tester, 'a98/full.915.light'), phoneSideways);
    },
  );

  testWidgets(
    "Given Sync v2's state full screen on the phone turned sideways, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the phone turned.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(tester, window: phoneSideways);
      await expand(tester);

      expect(await captureWindow(tester, 'a98/full.915.dark'), phoneSideways);
    },
  );
}
