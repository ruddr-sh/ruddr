import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/system.dart';

// A Mac's window (platform.md, *A Mac's window*; design page 105, section
// `win`): the whole of it, Search's chat open, as macOS's own lights stand
// over the list's head and as full screen takes them away. macOS draws the
// lights, so a capture has the room they take, empty.

/// How far macOS's lights reach in a window with a unified toolbar, as
/// macOS 27.0.1 places them.
const _lights = 79.0;

/// A window beside other work, narrow enough for the phone's layout.
const _narrow = Size(500, 700);

/// Starts the app on the shell drawing's chats in a Mac's window of [size],
/// its lights reaching [lights], and opens Search.
Future<void> showSearchOnAMac(
  WidgetTester tester, {
  required double lights,
  Size size = desktopDrawing,
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    frame: FakeFrame(lights: lights),
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Search open in a Mac's window in the light theme, macOS's lights over the list, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchOnAMac(tester, lights: _lights);

      final size = await captureWindow(tester, 'mac-window-a.light');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given Search open in a Mac's window in the dark theme, macOS's lights over the list, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchOnAMac(tester, lights: _lights);

      final size = await captureWindow(tester, 'mac-window-a.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given Search open in a Mac's window in the light theme, in full screen, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchOnAMac(tester, lights: 0);

      final size = await captureWindow(tester, 'mac-window-full.light');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given Search open in a Mac's window in the dark theme, in full screen, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchOnAMac(tester, lights: 0);

      final size = await captureWindow(tester, 'mac-window-full.dark');

      expect(size, desktopDrawing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given Search open in a Mac's window 500 × 700 in the light theme, macOS's lights over its bar, "
    'when the window is captured, '
    'then the capture is as large as the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchOnAMac(tester, lights: _lights, size: _narrow);

      final size = await captureWindow(tester, 'mac-window-narrow.light');

      expect(size, _narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "Given Search open in a Mac's window 500 × 700 in the dark theme, macOS's lights over its bar, "
    'when the window is captured, '
    'then the capture is as large as the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchOnAMac(tester, lights: _lights, size: _narrow);

      final size = await captureWindow(tester, 'mac-window-narrow.dark');

      expect(size, _narrow);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
