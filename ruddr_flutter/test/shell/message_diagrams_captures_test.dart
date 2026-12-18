import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/diagrams.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'decision_view_test.dart' show p10Embeds;
import 'formatted_bubble_test.dart' show answer, searchWith;

// Captures of mermaid blocks drawn as their diagrams (A346), for the
// coordinator to hold to the decisions page's `.ediag` and decisions.md's
// *Embeds*: a flowchart of two groups in an answer, on the desktop and the
// phone, light and dark; a block that can't be read, as its code with why
// under it; and P10's diagram in the side panel.

/// The answer in Search's chat: a flowchart of two groups, after the
/// agent's words on it.
final _twoGroups = answer(
  'The two sides, as they stand:\n'
  '\n'
  '${Diagrams.block(Diagrams.twoGroups)}',
);

/// The answer in Search's chat: a block that can't be read.
final _broken = answer(
  'The two sides, as they stand:\n'
  '\n'
  '${Diagrams.block(Diagrams.broken)}',
);

void main() {
  testWidgets(
    "Given an answer holding a flowchart of two groups, open in Search's chat on the desktop, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_twoGroups]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a346/desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups, open in Search's chat on the desktop, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_twoGroups]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a346/desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups, open in Search's chat on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is a phone drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_twoGroups]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a346/phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given an answer holding a flowchart of two groups, open in Search's chat on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is a phone drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_twoGroups]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a346/phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given an answer holding a flowchart whose arrow leads nowhere, open in Search's chat on the desktop, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: searchWith([_broken]));
      await showChat(tester, ChatState.search.id);

      final size = await captureWindow(tester, 'a346/broken.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P10, its context holding a mermaid diagram, in the side panel, in the dark theme, '
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDecision(tester, p10Embeds(), DecisionsPage.p10.id);

      final size = await captureWindow(tester, 'a346/p10.dark');

      expect(size, desktopDrawing);
    },
  );
}
