import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fidelity/picker_test.dart'
    show drawNewOpen, drawPhoneRoles, drawRoles;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone_screen.dart';
import 'agent_card_models_test.dart' show searchModels;
import 'agent_card_test.dart' show chooseAgent, openRoles;

// Captures of the one agent's card (A140; design page 28, section pick;
// picker.md, *It lives with the agent*), for the coordinator: a running
// Claude chat's, its roles dropped down, its models found from ⋯ (A191), a
// new chat's on Codex, and the phone's sheet, each at the page's time on
// its fixtures.

void main() {
  testWidgets(
    "Given Design pages open at rest, herdr's coordinator on Claude running Opus · max, with your roles coordinator, implementer and reviewer, in the light theme, "
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRoles(tester, Brightness.light);

      final size = await captureWindow(tester, 'card.claude.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest, herdr's coordinator on Claude running Opus · max, with your roles coordinator, implementer and reviewer, in the dark theme, "
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRoles(tester, Brightness.dark);

      final size = await captureWindow(tester, 'card.claude.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest, herdr's coordinator on Claude running Opus · max, with your roles coordinator, implementer and reviewer, in the light theme, "
    'when its card opens, its role is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRoles(tester, Brightness.light);
      await openRoles(tester);

      final size = await captureWindow(tester, 'card.roles.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest, herdr's coordinator on Claude running Opus · max, with your roles coordinator, implementer and reviewer, in the light theme, "
    'when its card opens, ⋯ is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRoles(tester, Brightness.light);
      await searchModels(tester);

      final size = await captureWindow(tester, 'card.models.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages open at rest, herdr's coordinator on Claude running Opus · max, with your roles coordinator, implementer and reviewer, in the dark theme, "
    'when its card opens, ⋯ is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawRoles(tester, Brightness.dark);
      await searchModels(tester);

      final size = await captureWindow(tester, 'card.models.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new chat opened with + from Design pages, in the light theme, '
    'when its card opens, Codex is chosen as its agent and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNewOpen(tester, Brightness.light);
      await chooseAgent(tester, 'Codex');
      await settle(tester);

      final size = await captureWindow(tester, 'card.new-codex.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new chat opened with + from Design pages, in the dark theme, '
    'when its card opens, Codex is chosen as its agent and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNewOpen(tester, Brightness.dark);
      await chooseAgent(tester, 'Codex');
      await settle(tester);

      final size = await captureWindow(tester, 'card.new-codex.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone at rest, herdr's coordinator on Claude running Opus · max, with your roles coordinator, implementer and reviewer, in the light theme, "
    "when the app bar's avatar is tapped and the window is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      await drawPhoneRoles(tester, Brightness.light);

      final size = await captureWindow(tester, 'card.phone.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Design pages on the phone at rest, herdr's coordinator on Claude running Opus · max, with your roles coordinator, implementer and reviewer, in the light theme, "
    "when the app bar's avatar and ⋯ are tapped and the window is captured, "
    "then the capture is the size of the phone's screen.",
    (tester) async {
      await drawPhoneRoles(tester, Brightness.light);
      await searchModels(tester);

      final size = await captureWindow(tester, 'card.phone-models.light');

      expect(size, phoneScreen);
    },
  );
}
