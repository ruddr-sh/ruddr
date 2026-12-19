import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Save as a template (A97), beside design page 17's menu: a coordinator's
// menu from its row, Save as a template… after Rename, and its sheet, each
// on the desktop in both themes.

/// The team's menu: Design pages open with its two reviewers, its row
/// right-clicked, its menu under the pointer.
Future<void> showTeamMenu(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    TemplatesPage.backend(),
    chat: ChatState.designPages.id,
  );
  await rightClick(
    tester,
    railRowOf('Design pages'),
    at: const Offset(200, 20),
  );
  await settle(tester);
}

/// Its sheet: Save as a template… chosen in that menu.
Future<void> showSaveSheet(WidgetTester tester) async {
  await showTeamMenu(tester);
  await tester.tap(menuItem('Save as a template…'));
  await settle(tester);
}

/// The team's ⋮ on the phone, as page 17's pmenu: Design pages open, its
/// ⋮'s sheet up.
Future<void> showPhoneTeamMenu(WidgetTester tester) async {
  await showAgentsPageOnPhone(
    tester,
    TemplatesPage.backend(),
    chat: ChatState.designPages.id,
  );
  await tester.tap(headerMenu);
  await settle(tester);
}

/// Its sheet on the phone: Save as a template… chosen in that ⋮.
Future<void> showPhoneSaveSheet(WidgetTester tester) async {
  await showPhoneTeamMenu(tester);
  await tester.tap(menuItem('Save as a template…'));
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets("Given the team's ⋮ on the phone in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneTeamMenu(tester);

    final size = await captureWindow(tester, 'agents-pmenu-team.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the team's ⋮ on the phone in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneTeamMenu(tester);

    final size = await captureWindow(tester, 'agents-pmenu-team.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given Save as a template's sheet on the phone in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneSaveSheet(tester);

      final size = await captureWindow(tester, 'agents-psave-template.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Save as a template's sheet on the phone in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneSaveSheet(tester);

      final size = await captureWindow(tester, 'agents-psave-template.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given the team's menu in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showTeamMenu(tester);

    final size = await captureWindow(tester, 'agents-menu-team.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the team's menu in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showTeamMenu(tester);

    final size = await captureWindow(tester, 'agents-menu-team.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Save as a template\'s sheet in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showSaveSheet(tester);

    final size = await captureWindow(tester, 'agents-save-template.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Save as a template\'s sheet in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showSaveSheet(tester);

    final size = await captureWindow(tester, 'agents-save-template.dark');

    expect(size, desktopDrawing);
  });
}
