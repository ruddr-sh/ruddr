import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/out_of_reach.dart'
    show serverAddressProvider;

import '../shell/projects_rail_test.dart' show projectView;
import '../shell/waits_for_test.dart' show holdWork;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';

// A132 (design page 26, loading/p1 B, p2 A, p3 A), captured for the
// coordinator's gate, light and dark: Code's Work on its way on the desktop,
// Ruddr's face working over its words; the same with the server lost, the
// status bar painted and the face still; its read failed; and on the
// phone, Code on its way under its switch, and Home with the server lost
// on a Tailscale address, its foot painted.

/// Code's Work on [backend] as Code is clicked, in [brightness], with its
/// face come in.
Future<void> drawCode(
  WidgetTester tester,
  Brightness brightness,
  FakeBackend backend, {
  bool lost = false,
  bool phone = false,
}) async {
  setSystemBrightness(tester, brightness);
  if (phone) {
    await startOnKestrelPhone(tester, backend);
  } else {
    await startOnKestrel(tester, backend);
  }
  if (lost) {
    backend.loseServer(after: const Duration(seconds: 3));
    await deliver(tester);
  }
  await tester.tap(projectView('Code'));
  await tester.pump();
  await tester.pump(onItsWayAfter);
  await tester.pump(motionLimit);
}

/// The backend with kestrel's work held on its way.
FakeBackend heldWork() {
  final backend = CodeWork.backend();
  holdWork(backend);
  return backend;
}

/// The backend whose read of kestrel's work fails for no answer in 20 s.
FakeBackend failingWork() => CodeWork.backend()
  ..workFailure = TimeoutException('reviews.work', const Duration(seconds: 20));

/// Home on the phone in [brightness], its server at a Tailscale address,
/// lost.
Future<void> drawHomeLost(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setPhoneDrawingSize(tester);
  final backend = CodeWork.backend();
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(CodeWork.now),
    overrides: [
      serverAddressProvider.overrideWithValue(
        Uri.parse('http://pc.tailnet.ts.net:8740/'),
      ),
    ],
  );
  backend.loseServer(after: const Duration(seconds: 3));
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets("Given Code's Work on its way on the desktop in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawCode(tester, Brightness.light, heldWork());

    final size = await captureWindow(tester, 'code-reading.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Code's Work on its way on the desktop in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawCode(tester, Brightness.dark, heldWork());

    final size = await captureWindow(tester, 'code-reading.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given Code's Work on its way on the desktop in the light theme, the server lost, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCode(tester, Brightness.light, heldWork(), lost: true);

      final size = await captureWindow(tester, 'code-lost.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Code's Work on its way on the desktop in the dark theme, the server lost, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCode(tester, Brightness.dark, heldWork(), lost: true);

      final size = await captureWindow(tester, 'code-lost.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Code's Work failed to read on the desktop in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCode(tester, Brightness.light, failingWork());

      final size = await captureWindow(tester, 'code-failed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Code's Work failed to read on the desktop in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawCode(tester, Brightness.dark, failingWork());

      final size = await captureWindow(tester, 'code-failed.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given Code's Work on its way on the phone in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await drawCode(tester, Brightness.light, heldWork(), phone: true);

    final size = await captureWindow(tester, 'code-reading-phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given Code's Work on its way on the phone in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await drawCode(tester, Brightness.dark, heldWork(), phone: true);

    final size = await captureWindow(tester, 'code-reading-phone.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given Home on the phone in the light theme, its server at a Tailscale address, lost, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await drawHomeLost(tester, Brightness.light);

      final size = await captureWindow(tester, 'home-lost-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Home on the phone in the dark theme, its server at a Tailscale address, lost, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await drawHomeLost(tester, Brightness.dark);

      final size = await captureWindow(tester, 'home-lost-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
