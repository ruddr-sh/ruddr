import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

void main() {
  testWidgets(
    'Given Home with the drawing\'s chats on the phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
      // The working avatar keeps moving; wait only for finite transitions.
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'home.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Home with the drawing\'s chats on the phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.chats));
      // The working avatar keeps moving; wait only for finite transitions.
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'home.dark');

      expect(size, phoneScreen);
    },
  );
}
