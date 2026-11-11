import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

// A working avatar while the window isn't focused (avatars.md, *Light on the
// GPU*): it stands still in its ring of ink, as under reduced motion, as the
// shell page draws `d-chat` and `p-home` with app.css's reduced motion.

/// Starts the app on the chat drawing's chats in a desktop window, opens
/// Search, as the page draws the chat, and takes the focus from the window.
Future<void> leaveChatDrawing(WidgetTester tester) async {
  final frame = FakeFrame();
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    frame: frame,
  );
  openChat(tester, ChatState.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  frame.focused.value = false;
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts the app on Home with the drawing's chats on the phone, and puts it
/// behind the system's.
Future<void> leaveHome(WidgetTester tester) async {
  setWindowSize(tester, phoneScreen);
  addTearDown(
    () => tester.binding.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    ),
  );
  await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
  await tester.pump(motionLimit);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given the chat drawing in the light theme, with the window not focused, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await leaveChatDrawing(tester);

      final size = await captureWindow(tester, 'chat-away.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the chat drawing in the dark theme, with the window not focused, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await leaveChatDrawing(tester);

      final size = await captureWindow(tester, 'chat-away.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Home with the drawing's chats on the phone in the light theme, "
    'behind the system\'s, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await leaveHome(tester);

      final size = await captureWindow(tester, 'home-away.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Home with the drawing's chats on the phone in the dark theme, "
    'behind the system\'s, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await leaveHome(tester);

      final size = await captureWindow(tester, 'home-away.dark');

      expect(size, phoneScreen);
    },
  );
}
