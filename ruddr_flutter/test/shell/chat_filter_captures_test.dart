import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_filter.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of the list's filter and its groups (L202), for the coordinator:
// design page 1's *Filter and group*, its popover open over the rail's list
// split by project, on the desktop and on the phone's Home.

void main() {
  testWidgets(
    "Given the shell page's chats in their five projects, in the light theme, "
    'when you turn on Group by project in the filter and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, projects: Projects.all),
        frame: FakeFrame(),
      );
      await deliver(tester);
      await openFilter(tester);
      await turnGrouping(tester);

      final size = await captureWindow(tester, 'grouped.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Home with the shell page's chats in their five projects, in the light theme, "
    'when you turn on Group by project in the filter, close its sheet and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, projects: Projects.all),
      );
      await deliver(tester);
      await openFilter(tester);
      await tickInFilter(tester, 'kestrel');
      await turnGrouping(tester);
      final grouped = await captureWindow(tester, 'filter.phone.light');
      await tester.tapAt(const Offset(200, 120));
      await settle(tester);

      final size = await captureWindow(tester, 'grouped.phone.light');

      expect((grouped, size), (phoneDrawing, phoneDrawing));
    },
  );

  testWidgets(
    "Given the shell page's chats in their five projects, Retry fix's Allow? waiting, in the light theme, "
    'when you untick pebble_sync in the filter, close it and the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, projects: Projects.all),
        frame: FakeFrame(),
      );
      await deliver(tester);
      await openFilter(tester);
      await tickInFilter(tester, 'pebble_sync');
      await tester.tapAt(const Offset(900, 400));
      await settle(tester);

      final size = await captureWindow(tester, 'hidden.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the shell page's chats in their five projects, Retry fix's Allow? waiting, in the dark theme, "
    'when you untick pebble_sync in the filter, close it and the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, projects: Projects.all),
        frame: FakeFrame(),
      );
      await deliver(tester);
      await openFilter(tester);
      await tickInFilter(tester, 'pebble_sync');
      await tester.tapAt(const Offset(900, 400));
      await settle(tester);

      final size = await captureWindow(tester, 'hidden.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Home with the shell page's chats in their five projects, Retry fix's Allow? waiting, in the light theme, "
    'when you untick pebble_sync in the filter, close it and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, projects: Projects.all),
      );
      await deliver(tester);
      await openFilter(tester);
      await tickInFilter(tester, 'pebble_sync');
      await tester.tapAt(const Offset(200, 120));
      await settle(tester);

      final size = await captureWindow(tester, 'hidden.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home with the shell page's chats in their five projects, Retry fix's Allow? waiting, in the dark theme, "
    'when you untick pebble_sync in the filter, close it and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest, projects: Projects.all),
      );
      await deliver(tester);
      await openFilter(tester);
      await tickInFilter(tester, 'pebble_sync');
      await tester.tapAt(const Offset(200, 120));
      await settle(tester);

      final size = await captureWindow(tester, 'hidden.phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
