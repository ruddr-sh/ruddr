import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/motion.dart';
import '../support/system.dart' show setSystemBrightness;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'thread_new_to_you_test.dart' show writeInCard;
import 'unread_dot_room_test.dart' show longUnread;

// Captures of a reply's dot beside its words, under its agent's face, and of
// the same reply once the dot has gone (A798), for the coordinator to hold
// beside page 9's thread: its lines are the same in both.

void main() {
  testWidgets(
    "Given a chat's thread open in its card, its agent's long reply marked with a dot, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startThreaded(tester, longUnread());
      await tapThenSettle(tester, lineOf(Threaded.pause));

      final size = await captureWindow(tester, 'unread-dot.shown.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's thread open in its card, its agent's long reply marked with a dot, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startThreaded(tester, longUnread());
      await tapThenSettle(tester, lineOf(Threaded.pause));

      final size = await captureWindow(tester, 'unread-dot.shown.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's thread open in its card, its agent's long reply marked with a dot, in the light theme, "
    'when you write in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startThreaded(tester, longUnread());
      await tapThenSettle(tester, lineOf(Threaded.pause));

      await writeInCard(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'unread-dot.gone.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a chat's thread open in its card, its agent's long reply marked with a dot, in the dark theme, "
    'when you write in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startThreaded(tester, longUnread());
      await tapThenSettle(tester, lineOf(Threaded.pause));

      await writeInCard(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'unread-dot.gone.dark');

      expect(size, desktopDrawing);
    },
  );
}
