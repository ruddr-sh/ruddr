import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/machine.dart' show inMachinePanel, openMachineSheet;
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Design page 119's states of Pause all's sheet (A489, A494; handbrake/p1 A,
// p2 C, p3 A): `#desk-ask`, `#desk-a`, `#desk-compact`, `#desk-many`,
// `#desk-go` and `#desk-back` on the desktop, `#phone-ask`, `#phone-a` and
// `#phone-go` on the phone, and what the narrowest phone asks, each in both
// themes, beside the page's drawings.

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

/// `#desk-ask`: Pause all just clicked, on a server that can compact first.
Future<FakeBackend> showAsking(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  final backend = await showPauseAll(
    tester,
    PauseStepsPage.twoLarge(PauseStepsPage.running),
    backend: PauseStepsPage.compacting,
    frame: FakeFrame(),
  );
  await tester.tap(holdButton('Pause all'));
  await opens(tester);
  return backend;
}

/// `#desk-compact`: pulled from there to compact first, Search's coordinator
/// 22 s into its compaction and Retry fix's tester 29 s into its own.
Future<void> showCompacting(WidgetTester tester) async {
  final backend = await showAsking(tester);
  await tester.tap(compactsSwitch);
  await opens(tester);
  await tester.tap(sheetButton('Pause all'));
  await opens(tester);
  for (final (id, ran) in [(ChatState.search.id, 22), (const ChatId(31), 29)]) {
    await tellRow(
      tester,
      backend,
      id,
      (chat) => chat.copyWith(compactingSince: PauseStepsPage.reads(ran)),
    );
  }
  await settle(tester);
}

/// `#phone-ask`, on a screen of [size]: Pause all just tapped at the
/// machine's sheet's foot.
Future<void> showAskingOnPhone(WidgetTester tester, Size size) async {
  setWindowSize(tester, size);
  await showSteps(
    tester,
    PauseStepsPage.running,
    backend: PauseStepsPage.compacting,
  );
  await openMachineSheet(tester);
  await tester.tap(inMachinePanel(holdButton('Pause all')));
  await opens(tester);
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
    inMachinePanel(holdButton('Pause all')),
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
    inMachinePanel(holdButton('Pause all')),
    kind: PointerDeviceKind.touch,
  );
}

void main() {
  testWidgets(
    'Given Pause all asking, five of sixteen at work, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAsking(tester);

      final size = await captureWindow(tester, 'handbrake-ask.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pause all asking, five of sixteen at work, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAsking(tester);

      final size = await captureWindow(tester, 'handbrake-ask.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pausing all to compact first, two compacting, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showCompacting(tester);

      final size = await captureWindow(tester, 'handbrake-compact.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pausing all to compact first, two compacting, in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showCompacting(tester);

      final size = await captureWindow(tester, 'handbrake-compact.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Pause all asking on the phone, five of sixteen at work, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAskingOnPhone(tester, phoneDrawing);

      final size = await captureWindow(tester, 'handbrake-phone-ask.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Pause all asking on the phone, five of sixteen at work, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAskingOnPhone(tester, phoneDrawing);

      final size = await captureWindow(tester, 'handbrake-phone-ask.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Pause all asking on the narrowest phone, five of sixteen at work, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of that phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAskingOnPhone(tester, narrowPhone);

      final size = await captureWindow(tester, 'handbrake-phone-ask-360.light');

      expect(size, narrowPhone);
    },
  );

  testWidgets(
    'Given Pause all asking on the narrowest phone, five of sixteen at work, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of that phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAskingOnPhone(tester, narrowPhone);

      final size = await captureWindow(tester, 'handbrake-phone-ask-360.dark');

      expect(size, narrowPhone);
    },
  );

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
