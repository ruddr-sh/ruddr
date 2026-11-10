import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/queue_back_test.dart' show pressUp, waiting;
import '../shell/queue_test.dart' show asked;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Starts the app as a desktop drawing, with Design pages at work on the
/// Projects view and your two messages in its queue, and opens it. A
/// working agent's avatar loops, so it waits only for the chat's opening.
Future<void> showTwoQueued(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          asked('Draw the Projects view.'),
          waiting('live:q:1', 'And the same in dark theme.'),
          waiting('live:q:2', 'Then the phone width.'),
        ],
      },
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, ChatState.designPages.id);
}

/// Presses Up in the empty composer, and lets your messages fold away.
Future<void> pullBack(WidgetTester tester) async {
  await pressUp(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given your two messages queued in Design pages, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showTwoQueued(tester);

      final size = await captureWindow(tester, 'queue-back-before.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your two messages queued in Design pages, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showTwoQueued(tester);

      final size = await captureWindow(tester, 'queue-back-before.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your two messages pulled back from Design pages' queue by Up, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showTwoQueued(tester);
      await pullBack(tester);

      final size = await captureWindow(tester, 'queue-back-after.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given your two messages pulled back from Design pages' queue by Up, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showTwoQueued(tester);
      await pullBack(tester);

      final size = await captureWindow(tester, 'queue-back-after.dark');

      expect(size, desktopDrawing);
    },
  );
}
