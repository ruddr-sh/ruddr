import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

/// Starts the app as a desktop drawing on the team state's chats with
/// [member] in its place, and opens [member]'s chat, its thread
/// [ForwardState.prototyperThread] when it is the prototyper.
Future<void> showMemberOn(WidgetTester tester, Chat member) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ForwardState.chatsWith(member),
      threads: {TeamState.prototyper.id: ForwardState.prototyperThread},
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, member.id);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given the prototyper's chat in the light theme, its Allow? forwarded with Search's note, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showMemberOn(tester, ForwardState.forwarded);

      final size = await captureWindow(tester, 'forward.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the prototyper's chat in the dark theme, its Allow? forwarded with Search's note, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showMemberOn(tester, ForwardState.forwarded);

      final size = await captureWindow(tester, 'forward.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the prototyper's chat in the light theme, its Allow? with Search, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showMemberOn(tester, ForwardState.asking);

      final size = await captureWindow(tester, 'forward-waits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the prototyper's chat in the dark theme, its Allow? with Search, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showMemberOn(tester, ForwardState.asking);

      final size = await captureWindow(tester, 'forward-waits.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the reviewer's chat in the light theme, its stop forwarded with the server's reason, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showMemberOn(tester, ForwardState.stopForwarded);

      final size = await captureWindow(tester, 'forward-stop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the reviewer's chat in the dark theme, its stop forwarded with the server's reason, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showMemberOn(tester, ForwardState.stopForwarded);

      final size = await captureWindow(tester, 'forward-stop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Home on the phone in the light theme, the prototyper's Allow? forwarded with Search's note, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ForwardState.chatsWith(ForwardState.forwarded),
        ),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'forward-home.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Home on the phone in the dark theme, the prototyper's Allow? forwarded with Search's note, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ForwardState.chatsWith(ForwardState.forwarded),
        ),
      );
      await settle(tester);

      final size = await captureWindow(tester, 'forward-home.dark');

      expect(size, phoneScreen);
    },
  );
}
