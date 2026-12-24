import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'demo_terminal_test.dart'
    show agentTerminal, chooseInItsMenu, openInTheDemo, typeIn;

// Captures of the demo's terminals (A399; phone.md, *A demo*): Search's
// agent's terminal as it opens, on its last command and its prompt, and
// after git status, each in the light theme and the dark, at the drawing's
// size, for the coordinator to hold to the page.

void main() {
  testWidgets(
    "Given an Android phone that holds no token, in the demo, Search's chat open, in the light theme, "
    "when Agent's terminal is chosen in its menu and the screen is captured, "
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");

      final size = await captureWindow(tester, 'demo-terminal.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, Search's chat open, in the dark theme, "
    "when Agent's terminal is chosen in its menu and the screen is captured, "
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");

      final size = await captureWindow(tester, 'demo-terminal.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, Search's agent's terminal open, in the light theme, "
    'when git status is typed, and Enter, and the screen is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");
      await typeIn(tester, agentTerminal, 'git status');

      final size = await captureWindow(tester, 'demo-terminal-status.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given an Android phone that holds no token, in the demo, Search's agent's terminal open, in the dark theme, "
    'when git status is typed, and Enter, and the screen is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openInTheDemo(tester, DemoWorld.searchId);
      await chooseInItsMenu(tester, "Agent's terminal");
      await typeIn(tester, agentTerminal, 'git status');

      final size = await captureWindow(tester, 'demo-terminal-status.dark');

      expect(size, phoneDrawing);
    },
  );
}
