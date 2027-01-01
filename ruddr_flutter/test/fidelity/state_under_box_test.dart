import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Where things stand open and taller than the thread, beside the owner's
// capture of L110: the state going under the message box as the thread
// does, no line above the box.

/// A desktop window short enough for Round 2's open state to pass under
/// its message box.
const shortWindow = Size(1280, 420);

void main() {
  testWidgets(
    "Given Round 2 working alone, its state open, taller than its thread, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the short window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showRound2(
        tester,
        QuietPage.backend(chats: QuietPage.alone(QuietPage.chatsAtRest)),
        window: shortWindow,
      );
      await openState(tester);

      final size = await captureWindow(tester, 'state-under-box.light');

      expect(size, shortWindow);
    },
  );

  testWidgets(
    "Given Round 2 working alone, its state open, taller than its thread, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the short window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showRound2(
        tester,
        QuietPage.backend(chats: QuietPage.alone(QuietPage.chatsAtRest)),
        window: shortWindow,
      );
      await openState(tester);

      final size = await captureWindow(tester, 'state-under-box.dark');

      expect(size, shortWindow);
    },
  );
}
