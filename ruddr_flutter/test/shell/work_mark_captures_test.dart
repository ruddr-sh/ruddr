import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/work_pull_titles_test.dart' show openOwnCodeOnPhone;
import '../support/captures.dart';
import '../support/harbor_code.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import 'code_door_test.dart' show openCodeDoor;

// Design page 161's *D's list, in Code*, captured for the coordinator (A800): *The
// face in its ring*, Tide tables' own Code, and *With a team, in units*, Harbor
// map's, on the desktop and the phone, light and dark. The desktop's window is as
// tall as the list, so that all of it shows.

void main() {
  testWidgets(
    "Given Tide tables' work alone: PR #479 with 3 checks failed, #481 with 31 of 48 done, #476 passed, what it hasn't committed and a branch, and the issues it's on, on the desktop, in the light theme, "
    'when its own Code opens and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, TidesCode.backend(), size: wholeWork);

      await openCodeDoor(tester, HarborCode.tides.id);
      final size = await captureWindow(tester, 'work-mark');

      expect(size, wholeWork);
    },
  );

  testWidgets(
    "Given Tide tables' work alone: PR #479 with 3 checks failed, #481 with 31 of 48 done, #476 passed, what it hasn't committed and a branch, and the issues it's on, on the desktop, in the dark theme, "
    'when its own Code opens and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, TidesCode.backend(), size: wholeWork);

      await openCodeDoor(tester, HarborCode.tides.id);
      final size = await captureWindow(tester, 'work-mark.dark');

      expect(size, wholeWork);
    },
  );

  testWidgets(
    "Given Tide tables' work alone: PR #479 with 3 checks failed, #481 with 31 of 48 done, #476 passed, what it hasn't committed and a branch, and the issues it's on, on the phone, in the light theme, "
    'when its own Code opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(tester, TidesCode.backend());

      await openOwnCodeOnPhone(tester, HarborCode.tides.id);
      final size = await captureWindow(tester, 'work-mark-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Tide tables' work alone: PR #479 with 3 checks failed, #481 with 31 of 48 done, #476 passed, what it hasn't committed and a branch, and the issues it's on, on the phone, in the dark theme, "
    'when its own Code opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(tester, TidesCode.backend());

      await openOwnCodeOnPhone(tester, HarborCode.tides.id);
      final size = await captureWindow(tester, 'work-mark-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Harbor map's team's work: berths' PR #493 and map-builder's #485, five units, three of them on the team's row, and the issues the team is on, on the desktop, in the light theme, "
    'when its own Code opens and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, MapCode.backend(), size: wholeWork);

      await openCodeDoor(tester, HarborCode.map.id);
      final size = await captureWindow(tester, 'work-mark-team');

      expect(size, wholeWork);
    },
  );

  testWidgets(
    "Given Harbor map's team's work: berths' PR #493 and map-builder's #485, five units, three of them on the team's row, and the issues the team is on, on the desktop, in the dark theme, "
    'when its own Code opens and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, MapCode.backend(), size: wholeWork);

      await openCodeDoor(tester, HarborCode.map.id);
      final size = await captureWindow(tester, 'work-mark-team.dark');

      expect(size, wholeWork);
    },
  );

  testWidgets(
    "Given Harbor map's team's work: berths' PR #493 and map-builder's #485, five units, three of them on the team's row, and the issues the team is on, on the phone, in the light theme, "
    'when its own Code opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarborPhone(tester, MapCode.backend());

      await openOwnCodeOnPhone(tester, HarborCode.map.id);
      final size = await captureWindow(tester, 'work-mark-team-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Harbor map's team's work: berths' PR #493 and map-builder's #485, five units, three of them on the team's row, and the issues the team is on, on the phone, in the dark theme, "
    'when its own Code opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarborPhone(tester, MapCode.backend());

      await openOwnCodeOnPhone(tester, HarborCode.map.id);
      final size = await captureWindow(tester, 'work-mark-team-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
