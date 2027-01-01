import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/server_service.dart';
import 'package:ruddr_flutter/src/shell/startup.dart' show FootLineView;
import 'package:ruddr_flutter/src/shell/wsl.dart';

import '../support/app.dart' show deliver, mouseIn;
import '../support/captures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/phone.dart' show phoneDrawing;
import '../support/server_service.dart';
import '../support/system.dart';
import '../support/wsl.dart';
import 'foot_failure_room_test.dart' show reason400;

// Captures of the window's foot on the way back (A179; design page 41, 3),
// for the coordinator to hold to the page's bars: WSL off, each step, WSL's
// start failed, a Mac's server switched off (A539), and hc's core not
// answering, at the desktop drawing's size, the foot its last 30 px; and Home's foot on the phone with hc's core not
// answering, which no page draws.

/// Starts the window on Windows, its server's machine read, with [wsl], and
/// loses the server, as WSL is off.
Future<FakeBackend> showWslOff(WidgetTester tester, FakeWsl wsl) async {
  final backend = FakeBackend(machine: MachinePage.drawn);
  await showDesktop(
    tester,
    backend,
    overrides: [wslProvider.overrideWithValue(wsl)],
  );
  backend.loseServer(after: const Duration(seconds: 3));
  await deliver(tester);
  await settle(tester);
  return backend;
}

/// Clicks Start the WSL, and lets its first step show, 900 ms on: it's said
/// after half a second, and opens over the bar's motion.
Future<void> startTheWsl(WidgetTester tester) async {
  await tester.tap(onBar(find.text('Start the WSL')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('Given WSL off, the server lost, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showWslOff(tester, FakeWsl());

    final size = await captureWindow(tester, 'startup-off.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given WSL off, the server lost, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showWslOff(tester, FakeWsl());

    final size = await captureWindow(tester, 'startup-off.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given WSL frozen, answering nothing, and the server lost, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWslOff(tester, FakeWsl()..silent = true);

      final size = await captureWindow(tester, 'startup-silent.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given WSL frozen, answering nothing, and the server lost, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showWslOff(tester, FakeWsl()..silent = true);

      final size = await captureWindow(tester, 'startup-silent.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given WSL off, the server lost, and a start that takes its time, in the light theme, '
    'when Start the WSL is clicked and the window captured 900 ms later, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWslOff(tester, FakeWsl(stopsLate: false)..held = Completer());

      await startTheWsl(tester);
      final size = await captureWindow(tester, 'startup-wsl.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given WSL off and the server lost, in the light theme, '
      'when Start the WSL is clicked, WSL starts, and the window is captured 900 ms later, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showWslOff(tester, FakeWsl());

    await startTheWsl(tester);
    final size = await captureWindow(tester, 'startup-server.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given WSL off and the server lost, in the light theme, '
      'when Start the WSL is clicked, WSL starts, the server answers, and the window is captured 900 ms later, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final backend = await showWslOff(tester, FakeWsl());
    await startTheWsl(tester);

    backend.reachServer();
    await deliver(tester);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    final size = await captureWindow(tester, 'startup-core.light');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given WSL off, the server lost, and a start that fails, WSL saying the distribution is being updated, in the light theme, '
    'when Start the WSL is clicked and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWslOff(
        tester,
        FakeWsl()
          ..failure = const WslFailed('The distribution is being updated.'),
      );

      await startTheWsl(tester);
      final size = await captureWindow(tester, 'startup-failed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given WSL off, the server lost, and a start that fails for a reason of 400 characters, in the light theme, '
    'when Start the WSL is clicked and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWslOff(tester, FakeWsl()..failure = WslFailed(reason400));

      await startTheWsl(tester);
      final size = await captureWindow(tester, 'startup-failed-long.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given WSL off, the server lost, and a start that fails for a reason of 400 characters, in the dark theme, '
    'when Start the WSL is clicked and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showWslOff(tester, FakeWsl()..failure = WslFailed(reason400));

      await startTheWsl(tester);
      final size = await captureWindow(tester, 'startup-failed-long.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given WSL whose start failed for a reason of 400 characters, in the light theme, '
    'when the pointer rests on it and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showWslOff(tester, FakeWsl()..failure = WslFailed(reason400));
      await startTheWsl(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(find.byType(FootLineView)));
      await settle(tester);
      final size = await captureWindow(tester, 'startup-failed-long.tip');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a Mac whose server you switched off in Login Items, the server lost, in the light theme, '
    'when the pointer rests on the foot and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(machine: MachinePage.drawn);
      await showDesktop(
        tester,
        backend,
        overrides: [
          serverServiceProvider.overrideWithValue(
            FakeServerService(ServerStands.switchedOff),
          ),
        ],
      );
      backend.loseServer(after: const Duration(seconds: 3));
      await deliver(tester);
      // Its line opens in: a tip comes as the mouse moves onto one there.
      await settle(tester);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(find.byType(FootLineView)));
      await settle(tester);
      final size = await captureWindow(tester, 'startup-switched-off.tip');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the server answering and hc's core not, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        FakeBackend(machine: MachinePage.drawn.copyWith(coreAnswers: false)),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'startup-core-missing.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the server answering and hc's core not, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        FakeBackend(machine: MachinePage.drawn.copyWith(coreAnswers: false)),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'startup-core-missing.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Home on the phone, its server answering and hc's core not, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        FakeBackend(machine: MachinePage.drawn.copyWith(coreAnswers: false)),
      );

      final size = await captureWindow(
        tester,
        'startup-core-missing.phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home on the phone, its server answering and hc's core not, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhone(
        tester,
        FakeBackend(machine: MachinePage.drawn.copyWith(coreAnswers: false)),
      );

      final size = await captureWindow(
        tester,
        'startup-core-missing.phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
