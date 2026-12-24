import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show openMachineSheet;
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// The shell page's Pause all (A86): its pausewait, pausing and paused
// states on the desktop, and the phone's foot at rest, pausing, waiting
// and paused, each in both themes, beside the page's drawings.

/// Holds Pause all, which reads [label], for its whole second with [kind]
/// of pointer, as the page's states are pulled, and takes the pointer away,
/// so that no hover stays over the bar.
Future<void> pullPauseAll(
  WidgetTester tester, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
  String label = 'Pause all',
}) async {
  final press = await pressOn(tester, holdButton(label), kind: kind);
  await tester.pump(Motion.holdFor);
  await press.up();
  await press.removePointer();
  await opens(tester);
}

/// Opens the machine's sheet from Home's foot and holds Pause all at its
/// foot for its whole second with a finger, as the phone pulls it (L129).
Future<void> pullPauseAllOnPhone(WidgetTester tester) async {
  await openMachineSheet(tester);
  await pullPauseAll(
    tester,
    kind: PointerDeviceKind.touch,
    label: 'Hold to pause all',
  );
}

/// The pausewait drawing: Retry fix's push waiting for your Allow?, Pause
/// all held, and what blocks it open over the bar's end.
Future<void> showPauseWait(WidgetTester tester) async {
  await showPauseAll(tester, PauseAllPage.blocked, frame: FakeFrame());
  await pullPauseAll(tester);
  await settle(tester);
}

/// The pausing drawing: five turns running as Pause all is held, its sheet
/// open over the window. Their avatars work, and never come to rest.
Future<void> showPausing(WidgetTester tester) async {
  await showPauseAll(tester, PauseAllPage.running, frame: FakeFrame());
  await pullPauseAll(tester);
}

/// The pausing sheet with the window away: Search at work, whose row is its
/// first, and Home, both on an older Claude Code, so that each face at work
/// wears its ring (A482).
Future<void> showPausingAway(WidgetTester tester) async {
  const older = AgentVersion(runs: '2.1.300', newer: '2.1.330');
  final frame = FakeFrame();
  await showPauseAll(tester, frame: frame, [
    for (final chat in PauseAllPage.running)
      if (chat.id == ChatState.search.id || chat.id == ChatState.home.id)
        chat.copyWith(
          state: AgentState.working,
          word: 'working',
          latestAt: PauseAllPage.drawnAt,
          agentVersion: older,
        )
      else
        chat,
  ]);
  await pullPauseAll(tester);
  frame.focused.value = false;
  await tester.pump();
  await tester.pump(motionLimit);
}

/// The paused drawing: every agent paused by Pause all, Search open, its
/// composer saying it paused with everything else.
Future<void> showPaused(WidgetTester tester) async {
  await showPauseAll(tester, PauseAllPage.paused, frame: FakeFrame());
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

void main() {
  testWidgets('Given the pausewait drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await showPauseWait(tester);

    final size = await captureWindow(tester, 'pausewait.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pausewait drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await showPauseWait(tester);

    final size = await captureWindow(tester, 'pausewait.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pausing drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await showPausing(tester);

    final size = await captureWindow(tester, 'pausing.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pausing drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await showPausing(tester);

    final size = await captureWindow(tester, 'pausing.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the pausing sheet with the window away, Search at work on its first row, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showPausingAway(tester);

      final size = await captureWindow(tester, 'pausing-away.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the pausing sheet with the window away, Search at work on its first row, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await showPausingAway(tester);

      final size = await captureWindow(tester, 'pausing-away.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the paused drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await showPaused(tester);

    final size = await captureWindow(tester, 'paused.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the paused drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await showPaused(tester);

    final size = await captureWindow(tester, 'paused.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the phone's Home, every agent at rest, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showPauseAll(tester, PauseAllPage.atRest);
      await settle(tester);

      final size = await captureWindow(tester, 'pause-all-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given the phone's Home, every agent at rest, in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await showPauseAll(tester, PauseAllPage.atRest);
    await settle(tester);

    final size = await captureWindow(tester, 'pause-all-phone.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given the phone's pausing sheet, five turns running, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showPauseAll(tester, PauseAllPage.running);
      await pullPauseAllOnPhone(tester);

      final size = await captureWindow(tester, 'pausing-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's pausing sheet, five turns running, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await showPauseAll(tester, PauseAllPage.running);
      await pullPauseAllOnPhone(tester);

      final size = await captureWindow(tester, 'pausing-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's pausewait, Retry fix's push waiting for your Allow?, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showPauseAll(tester, PauseAllPage.blocked);
      await pullPauseAllOnPhone(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'pausewait-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's pausewait, Retry fix's push waiting for your Allow?, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await showPauseAll(tester, PauseAllPage.blocked);
      await pullPauseAllOnPhone(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'pausewait-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's Home, every agent paused by Pause all, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showPauseAll(tester, PauseAllPage.paused);
      await settle(tester);

      final size = await captureWindow(tester, 'paused-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's Home, every agent paused by Pause all, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await showPauseAll(tester, PauseAllPage.paused);
      await settle(tester);

      final size = await captureWindow(tester, 'paused-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
