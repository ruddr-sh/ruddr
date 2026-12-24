import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/machine.dart' show inMachinePanel, openMachineSheet;
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Design page 119's states of Pause all's sheet (A489; handbrake/p1 A, p3
// A): `#desk-a`, `#desk-many`, `#desk-go` and `#desk-back` on the desktop,
// `#phone-a` and `#phone-go` on the phone, each in both themes, beside the
// page's drawings.

/// Holds [button] for its whole second with [kind] of pointer and takes the
/// pointer away, so that no hover stays over what it leaves.
Future<void> pull(
  WidgetTester tester,
  Finder button, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  final press = await pressOn(tester, button, kind: kind);
  await tester.pump(Motion.holdFor);
  await press.up();
  if (kind == PointerDeviceKind.mouse) await press.moveTo(Offset.zero);
  await press.removePointer();
  await opens(tester);
}

/// The desktop's window with [chats], Pause all just pulled.
Future<LateReturn> showPausing(WidgetTester tester, List<Chat> chats) async {
  setDesktopDrawingSize(tester);
  final backend =
      await showPauseAll(
            tester,
            chats,
            backend: LateReturn.new,
            frame: FakeFrame(),
          )
          as LateReturn;
  await pull(tester, holdButton('Pause all'));
  return backend;
}

/// `#desk-go`: every agent has stopped, the sheet still open.
Future<LateReturn> showAllPaused(WidgetTester tester) async {
  final backend = await showPausing(tester, PauseStepsPage.running);
  backend.turnsEnd();
  await deliver(tester);
  await settle(tester);
  return backend;
}

/// `#desk-back`: the PC restarted at 18:51 with the sheet open, and seven of
/// the sixteen are back.
Future<void> showComingBack(WidgetTester tester) async {
  final backend = await showAllPaused(tester);
  backend
    ..restarts(PauseStepsPage.restartedAt)
    ..comeBack(PauseStepsPage.paused, back: PauseStepsPage.back);
  await deliver(tester);
  await settle(tester);
}

/// `#phone-a`: Pause all just pulled at the machine's sheet's foot.
Future<LateReturn> showPausingOnPhone(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  final backend = await showSteps(
    tester,
    PauseStepsPage.running,
    backend: LateReturn.new,
  );
  await openMachineSheet(tester);
  await pull(
    tester,
    inMachinePanel(holdButton('Hold to pause all')),
    kind: PointerDeviceKind.touch,
  );
  return backend;
}

/// `#phone-go`: every agent has stopped, the sheet still open.
Future<void> showAllPausedOnPhone(WidgetTester tester) async {
  final backend = await showPausingOnPhone(tester);
  backend.turnsEnd();
  await deliver(tester);
  await settle(tester);
}

/// The phone's screen with 47 agents, Pause all just pulled.
Future<void> showManyOnPhone(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await showSteps(tester, PauseStepsPage.many, backend: LateReturn.new);
  await openMachineSheet(tester);
  await pull(
    tester,
    inMachinePanel(holdButton('Hold to pause all')),
    kind: PointerDeviceKind.touch,
  );
}

void main() {
  testWidgets(
    'Given Pausing all with eleven of sixteen stopped, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPausing(tester, PauseStepsPage.running);

      final size = await captureWindow(tester, 'handbrake-a.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pausing all with eleven of sixteen stopped, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPausing(tester, PauseStepsPage.running);

      final size = await captureWindow(tester, 'handbrake-a.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pausing all with 47 agents, six at work, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPausing(tester, PauseStepsPage.many);

      final size = await captureWindow(tester, 'handbrake-many.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pausing all with 47 agents, six at work, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPausing(tester, PauseStepsPage.many);

      final size = await captureWindow(tester, 'handbrake-many.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given All paused, in the light theme, '
      'when the window is captured, '
      "then the capture is the size of a desktop drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAllPaused(tester);

    final size = await captureWindow(tester, 'handbrake-go.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given All paused, in the dark theme, '
      'when the window is captured, '
      "then the capture is the size of a desktop drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAllPaused(tester);

    final size = await captureWindow(tester, 'handbrake-go.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Coming back after a restart, seven of sixteen back, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showComingBack(tester);

      final size = await captureWindow(tester, 'handbrake-back.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Coming back after a restart, seven of sixteen back, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showComingBack(tester);

      final size = await captureWindow(tester, 'handbrake-back.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pausing all on the phone with eleven of sixteen stopped, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPausingOnPhone(tester);

      final size = await captureWindow(tester, 'handbrake-phone-a.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Pausing all on the phone with eleven of sixteen stopped, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPausingOnPhone(tester);

      final size = await captureWindow(tester, 'handbrake-phone-a.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given All paused on the phone, in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAllPausedOnPhone(tester);

    final size = await captureWindow(tester, 'handbrake-phone-go.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given All paused on the phone, in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAllPausedOnPhone(tester);

    final size = await captureWindow(tester, 'handbrake-phone-go.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given Pausing all on the phone with 47 agents, six at work, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showManyOnPhone(tester);

      final size = await captureWindow(tester, 'handbrake-phone-many.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Pausing all on the phone with 47 agents, six at work, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showManyOnPhone(tester);

      final size = await captureWindow(tester, 'handbrake-phone-many.dark');

      expect(size, phoneDrawing);
    },
  );
}
