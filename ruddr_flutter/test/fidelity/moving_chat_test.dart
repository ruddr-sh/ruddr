import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../support/captures.dart';
import '../support/motion.dart';
import '../support/moving_chat.dart';
import '../support/phone.dart' show phoneDrawing, setPhoneDrawingSize;
import '../support/system.dart';
import '../support/transcript.dart' show agents, sendWithButton, yours;

// A chat handed from Claude to Codex while Claude works (A525), on the
// desktop and the phone: your message as it waits for Claude to end, and the
// chat once Codex took it and answered.

/// Retry fix in [brightness], Claude at work in it, Codex picked, and your
/// "Then rinse it." waiting for Claude to end.
Future<MovingChat> showWaiting(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final chat = MovingChat(
    kind: wire.AgentKind.claude,
    state: wire.AgentState.working,
    lines: [
      yours('m1', 'Sweep the quay.', second: 0),
      command('c1', 'sleep 25; echo swept', second: 1),
    ],
  );
  await chat.open(tester);
  await chat.picks(tester, wire.AgentKind.codex);
  await sendWithButton(tester, 'Then rinse it.');
  await chat.tells(
    tester,
    items: [kept('held:2', 'Then rinse it.', second: 10)],
  );
  await settle(tester);
  return chat;
}

/// That chat once Claude ended with "Swept.", and Codex took your message
/// and answered it.
Future<void> showMoved(WidgetTester tester, Brightness brightness) async {
  final chat = await showWaiting(tester, brightness);
  await chat.tells(
    tester,
    items: [
      command('c1', 'sleep 25; echo swept', second: 1, runs: false),
      agents('r1', 'Swept.', second: 26),
    ],
  );
  await chat.goesTo(tester, wire.AgentState.idle);
  await chat.leavesItsAgentFor(tester, wire.AgentKind.codex);
  await chat.comesIn(
    tester,
    moved(
      'handover:1',
      from: wire.AgentKind.claude,
      to: wire.AgentKind.codex,
      second: 27,
    ),
  );
  await chat.takes(
    tester,
    kept: 'held:2',
    line: yours('m2', 'Then rinse it.', second: 28),
  );
  await chat.tells(tester, items: [agents('r2', 'Rinsed.', second: 29)]);
  await chat.goesTo(tester, wire.AgentState.idle);
  await settle(tester);
}

void main() {
  testWidgets(
    'Given Retry fix open on the desktop in the light theme, Claude at work in it and Codex picked to take it over, '
    "when your 'Then rinse it.' is kept for Codex and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showWaiting(tester, Brightness.light);

      final size = await captureWindow(tester, 'moving-chat-waits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix open on the desktop in the light theme, Claude at work in it and Codex picked to take it over, '
    "when Claude ends, Codex takes your 'Then rinse it.' and answers, and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showMoved(tester, Brightness.light);

      final size = await captureWindow(tester, 'moving-chat-moved.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix open on the desktop in the dark theme, Claude at work in it and Codex picked to take it over, '
    "when your 'Then rinse it.' is kept for Codex and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showWaiting(tester, Brightness.dark);

      final size = await captureWindow(tester, 'moving-chat-waits.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix open on the desktop in the dark theme, Claude at work in it and Codex picked to take it over, '
    "when Claude ends, Codex takes your 'Then rinse it.' and answers, and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showMoved(tester, Brightness.dark);

      final size = await captureWindow(tester, 'moving-chat-moved.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix open on the phone in the light theme, Claude at work in it and Codex picked to take it over, '
    "when your 'Then rinse it.' is kept for Codex and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showWaiting(tester, Brightness.light);

      final size = await captureWindow(tester, 'moving-chat-waits-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Retry fix open on the phone in the light theme, Claude at work in it and Codex picked to take it over, '
    "when Claude ends, Codex takes your 'Then rinse it.' and answers, and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showMoved(tester, Brightness.light);

      final size = await captureWindow(tester, 'moving-chat-moved-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Retry fix open on the phone in the dark theme, Claude at work in it and Codex picked to take it over, '
    "when your 'Then rinse it.' is kept for Codex and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showWaiting(tester, Brightness.dark);

      final size = await captureWindow(tester, 'moving-chat-waits-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Retry fix open on the phone in the dark theme, Claude at work in it and Codex picked to take it over, '
    "when Claude ends, Codex takes your 'Then rinse it.' and answers, and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showMoved(tester, Brightness.dark);

      final size = await captureWindow(tester, 'moving-chat-moved-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
