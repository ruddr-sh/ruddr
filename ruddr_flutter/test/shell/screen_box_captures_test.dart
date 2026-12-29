import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/terminal.dart';

// Captures of the chat's box under the agent's terminal (A172; design page
// 38, sections 4 and 6), for the coordinator to hold to the drawings:
// docked, slid up, the keys taken with their note, and Ctrl+C's question
// in the box's place; and on the phone, the keys row over the box, the
// keyboard's keys taken.

/// Retry fix stopped at Claude's dialog, its screen the failed state's.
FakeBackend retryFix() => FakeBackend(
  chats: FailedState.atRest(FailedState.blocked),
  threads: {ChatState.retryFix.id: FailedState.thread},
)..screens[ChatState.retryFix.id] = FailedState.screen;

/// Starts the app on the desktop on [backend], its clock at the failed
/// state's drawing, and opens Retry fix's screen from its card.
Future<void> showDesktopScreen(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  final start = clock.now();
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: Clock(() => FailedState.drawnAt.add(clock.now().difference(start))),
  );
  openChat(tester, ChatState.retryFix.id);
  await settle(tester);
  await tester.tap(find.text('Open its terminal'));
  await settle(tester);
}

/// Starts the app on the phone on [backend], and pushes Retry fix's chat
/// and then its screen.
Future<void> showPhoneScreen(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await tester.tap(
    find.ancestor(
      of: find.text('Retry fix · pebble_sync'),
      matching: find.byType(ChatRow),
    ),
  );
  await settle(tester);
  await tester.tap(find.text('Open its terminal'));
  await settle(tester);
}

void main() {
  testWidgets('Given Retry fix\'s screen open on the desktop, its box docked, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showDesktopScreen(tester, retryFix());

    final size = await captureWindow(tester, 'screen-box-docked');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Retry fix\'s screen open on the desktop, its box slid up with a question written in it, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showDesktopScreen(tester, retryFix());
      await tester.tap(find.byType(BoxSliver));
      await settle(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(MessageBox),
          matching: find.byType(EditableText),
        ),
        'Why does the limit question need 100 columns?',
      );
      await settle(tester);

      final size = await captureWindow(tester, 'screen-box-up');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix\'s screen open on the desktop, its terminal clicked into, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showDesktopScreen(tester, retryFix());
      await clickIntoTerminal(tester, find.byType(ScreenView));
      await settle(tester);

      final size = await captureWindow(tester, 'screen-box-keys');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix\'s screen open on the desktop, Ctrl+C pressed in its terminal, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showDesktopScreen(tester, retryFix());
      await clickIntoTerminal(tester, find.byType(ScreenView));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      final size = await captureWindow(tester, 'screen-box-ctrl-c');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given Retry fix\'s screen open on the phone, '
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await showPhoneScreen(tester, retryFix());

    final size = await captureWindow(tester, 'screen-box-phone');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given Retry fix\'s screen open on the phone, its terminal tapped, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await showPhoneScreen(tester, retryFix());
      await tester.tapAt(
        terminalShows(tester, find.byType(EmergencyScreen)).center,
      );
      await tester.pump(kDoubleTapTimeout);
      await settle(tester);

      final size = await captureWindow(tester, 'screen-box-phone-keys');

      expect(size, phoneDrawing);
    },
  );
}
