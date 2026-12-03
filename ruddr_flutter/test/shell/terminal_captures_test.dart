import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/terminal.dart';
import 'screen_box_captures_test.dart'
    show retryFix, showDesktopScreen, showPhoneScreen;

// Captures of the agent's terminal filling the chat (A173; design page 38,
// sections 1 to 3 and 6), for the coordinator to hold to the drawings: the
// desktop alone and with the phone open too, its keys taken there too, the
// narrow line over the keys note (L295), a short session fitting its
// content, hc's history scrolled back into, edge to edge, and on the phone,
// the narrow line over the keys note.

/// Retry fix's agent, its terminal having printed [earlier] lines of output
/// before its screen.
FakeBackend retryFixAfter(int earlier) =>
    FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )
      ..screens[ChatState.retryFix.id] = [
        for (var line = 1; line <= earlier; line++)
          '⏺ Read(lib/src/sync/retry_$line.dart)\n  ⎿  Read $line lines',
        FailedState.screen,
      ].join('\n');

void main() {
  testWidgets(
    "Given Retry fix's screen open on the desktop alone, its keys taken, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showDesktopScreen(tester, retryFix());
      await tester.tapAt(terminalShows(tester, find.byType(ScreenView)).center);
      await tester.pump(kDoubleTapTimeout);
      await settle(tester);

      final size = await captureWindow(tester, 'terminal-desktop-alone');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Retry fix's screen open on the desktop, a phone's view 56 by 40 watching its terminal too, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = retryFix();
      await showDesktopScreen(tester, backend);
      final phone = backend
          .terminal(
            ChatState.retryFix.id,
            Stream.value(const TerminalViewSized(cols: 56, rows: 40)),
          )
          .listen((_) {});
      addTearDown(phone.cancel);
      await settle(tester);

      final size = await captureWindow(tester, 'terminal-phone-too');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Retry fix's screen open on the desktop, a phone's view 56 by 40 watching its terminal too, its keys taken, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend = retryFix();
      await showDesktopScreen(tester, backend);
      final phone = backend
          .terminal(
            ChatState.retryFix.id,
            Stream.value(const TerminalViewSized(cols: 56, rows: 40)),
          )
          .listen((_) {});
      addTearDown(phone.cancel);
      await settle(tester);
      await tester.tapAt(terminalShows(tester, find.byType(ScreenView)).center);
      await tester.pump(kDoubleTapTimeout);
      await settle(tester);

      final size = await captureWindow(tester, 'terminal-narrow-keys');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Retry fix's screen open on the desktop, its terminal showing a short session, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final backend =
          FakeBackend(
              chats: FailedState.atRest(FailedState.blocked),
              threads: {ChatState.retryFix.id: FailedState.thread},
            )
            ..screens[ChatState.retryFix.id] =
                '⏺ The retry fix is in, and its tests pass.\n\n> ';
      await showDesktopScreen(tester, backend);

      final size = await captureWindow(tester, 'terminal-fits');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Retry fix's screen open on the desktop, 80 reads printed before it opened, scrolled back into them, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showDesktopScreen(tester, retryFixAfter(80));
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        mouse.hover(terminalShows(tester, find.byType(ScreenView)).center),
      );
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -600)));
      await settle(tester);

      final size = await captureWindow(tester, 'terminal-history');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given Retry fix's screen open on the desktop, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showDesktopScreen(tester, retryFixAfter(20));

    final size = await captureWindow(tester, 'terminal-edge');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given Retry fix's screen open on the phone, its terminal tapped, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showPhoneScreen(tester, retryFix());
      await tester.tapAt(
        terminalShows(tester, find.byType(EmergencyScreen)).center,
      );
      await tester.pump(kDoubleTapTimeout);
      await settle(tester);

      final size = await captureWindow(tester, 'terminal-phone-keys');

      expect(size, phoneDrawing);
    },
  );
}
