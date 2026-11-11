import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/side_lines.dart';
import 'decisions_test.dart' show drawDecision;

/// Draws the card drawing in [brightness], with the rail dragged 40 px
/// narrower and the side panel 80 px wider, and waits out what they move.
Future<void> drawResized(WidgetTester tester, Brightness brightness) async {
  await drawDecision(
    tester,
    brightness,
    backend: DecisionsPage.backend(
      threads: {
        DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
      },
    ),
    chat: DecisionsPage.designPages.id,
    decision: DecisionsPage.p8.id,
  );
  await dragMouse(tester, railLineOf(tester), -40);
  await dragMouse(tester, panelLineOf(tester), -80);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    'Given the card drawing in the light theme, the rail dragged 40 px narrower and the side panel 80 px wider, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawResized(tester, Brightness.light);

      final size = await captureWindow(tester, 'resized.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the card drawing in the dark theme, the rail dragged 40 px narrower and the side panel 80 px wider, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawResized(tester, Brightness.dark);

      final size = await captureWindow(tester, 'resized.dark');

      expect(size, desktopDrawing);
    },
  );
}
