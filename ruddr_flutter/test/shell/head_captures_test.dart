import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/chat_head_test.dart' show openTheChat;
import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_head_fixtures.dart';
import '../support/system.dart' show setSystemBrightness;
import 'chat_head_rows_test.dart' show openInWindow, teamOfEight;

// Captures of A131's head, for the coordinator to hold beside the phone's
// drawing, `.doors` (design/phone/index.html): both of its forms on the
// desktop, one line and two rows, and on the phone, the doors with their
// names and as their icons.

void main() {
  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, in the light theme, '
    'when it opens in a window 1280 wide and the window is captured, '
    'then the capture is the window, its head on one line.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInWindow(tester, teamOfEight(), width: 1280);

      final size = await captureWindow(tester, 'head.one-line.light');

      expect(size, const Size(1280, 800));
    },
  );

  testWidgets(
    'Given Conflict resolution v2 with a team of eight and three doors, in the light theme, '
    'when it opens in a window 1000 wide and the window is captured, '
    'then the capture is the window, its head in two rows.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInWindow(tester, teamOfEight(), width: 1000);

      final size = await captureWindow(tester, 'head.two-rows.light');

      expect(size, const Size(1000, 800));
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone with a team of three and three doors, in the light theme, '
    'when it opens and the window is captured, '
    "then the capture is the size of the phone's drawing, its doors named.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTheChat(
        tester,
        PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      );

      final size = await captureWindow(tester, 'head.phone.named.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Conflict resolution v2 on the phone with a team of eight and three doors, in the light theme, '
    'when it opens and the window is captured, '
    "then the capture is the size of the phone's drawing, its doors as their icons.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTheChat(
        tester,
        PhoneHead.backend(team: 8, doors: PhoneHead.allDoors),
      );

      final size = await captureWindow(tester, 'head.phone.icons.light');

      expect(size, phoneDrawing);
    },
  );
}
