import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Design page 8's A, the one list (A91), beside the page's anew, arest,
// ahist, aread and asmall on the desktop, and pnew and pread on the phone:
// the list of a chat with no team (state-r3/p1 A).

/// Opens the state of Sync v2 working alone as you come back to it.
Future<void> openComing(WidgetTester tester) async {
  await showStatePage(
    tester,
    StatePage.backend(chats: StatePage.alone),
    StatePage.syncV2.id,
  );
  await openState(tester);
}

/// Rests the mouse on Batch uploads' row for as long as it takes to read
/// it, and leaves it there.
Future<void> restOnBatches(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(blockRow('Batch uploads')));
  await tester.pump(StatePanel.restFor);
  await letMotionEnd(tester);
}

void main() {
  testWidgets(
    'Given Sync v2 working alone, coming back, its state open, three items new to you, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openComing(tester);

      final size = await captureWindow(tester, 'state-anew.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone, coming back, its state open, three items new to you, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openComing(tester);

      final size = await captureWindow(tester, 'state-anew.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone, coming back, its state open, the mouse resting on Batch uploads until it is read, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openComing(tester);
      await restOnBatches(tester);

      final size = await captureWindow(tester, 'state-arest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone, coming back, its state open, the mouse resting on Batch uploads until it is read, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openComing(tester);
      await restOnBatches(tester);

      final size = await captureWindow(tester, 'state-arest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2 working alone, coming back, its state open, Conflict resolution's history open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openComing(tester);
      await tapAndLetEnd(tester, inState(find.text('Conflict resolution')));

      final size = await captureWindow(tester, 'state-ahist.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2 working alone, coming back, its state open, Conflict resolution's history open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openComing(tester);
      await tapAndLetEnd(tester, inState(find.text('Conflict resolution')));

      final size = await captureWindow(tester, 'state-ahist.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone, coming back, its state open, all of it read by Mark all read, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openComing(tester);
      await tapAndLetEnd(tester, inState(find.text('Mark all read')));

      final size = await captureWindow(tester, 'state-aread.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone, coming back, its state open, all of it read by Mark all read, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openComing(tester);
      await tapAndLetEnd(tester, inState(find.text('Mark all read')));

      final size = await captureWindow(tester, 'state-aread.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Flaky test's state open, one agent on one fix, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showStatePage(tester, StatePage.backend(), StatePage.flaky.id);
      await openState(tester);

      final size = await captureWindow(tester, 'state-asmall.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Flaky test's state open, one agent on one fix, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showStatePage(tester, StatePage.backend(), StatePage.flaky.id);
      await openState(tester);

      final size = await captureWindow(tester, 'state-asmall.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone on the phone, coming back, its state open, three items new to you, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showStatePageOnPhone(
        tester,
        StatePage.backend(chats: StatePage.alone),
        StatePage.syncV2.id,
      );
      await openState(tester);

      final size = await captureWindow(tester, 'phone-state-pnew.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone on the phone, coming back, its state open, three items new to you, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showStatePageOnPhone(
        tester,
        StatePage.backend(chats: StatePage.alone),
        StatePage.syncV2.id,
      );
      await openState(tester);

      final size = await captureWindow(tester, 'phone-state-pnew.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone on the phone, its state open and all of it read by Mark all read, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showStatePageOnPhone(
        tester,
        StatePage.backend(chats: StatePage.alone),
        StatePage.syncV2.id,
      );
      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('Mark all read')));

      final size = await captureWindow(tester, 'phone-state-pread.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 working alone on the phone, its state open and all of it read by Mark all read, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showStatePageOnPhone(
        tester,
        StatePage.backend(chats: StatePage.alone),
        StatePage.syncV2.id,
      );
      await openState(tester);
      await tapAndLetEnd(tester, inState(find.text('Mark all read')));

      final size = await captureWindow(tester, 'phone-state-pread.dark');

      expect(size, phoneDrawing);
    },
  );
}
