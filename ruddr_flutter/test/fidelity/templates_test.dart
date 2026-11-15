import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

// Design page 17's states for starting from templates (A90): A team, New
// team's sheet from herdr's Build team, and Roles and teams, herdr's
// reviewer picked, each on the desktop in both themes, beside the page's
// drawings.

/// The team drawing: Design pages open, + → New team…, its sheet from
/// herdr's Build team.
Future<void> showTeam(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    TemplatesPage.backend(),
    chat: ChatState.designPages.id,
  );
  await chooseInPlus(tester, 'New team…');
  await settle(tester);
}

/// The roles drawing: Design pages open, + → Roles and teams, herdr's
/// reviewer picked as it opens.
Future<void> showRoles(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    TemplatesPage.backend(),
    chat: ChatState.designPages.id,
  );
  await chooseInPlus(tester, 'Roles and teams');
  await settle(tester);
}

void main() {
  testWidgets('Given the team drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showTeam(tester);

    final size = await captureWindow(tester, 'agents-team.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the team drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showTeam(tester);

    final size = await captureWindow(tester, 'agents-team.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the roles drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showRoles(tester);

    final size = await captureWindow(tester, 'agents-roles.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the roles drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showRoles(tester);

    final size = await captureWindow(tester, 'agents-roles.dark');

    expect(size, desktopDrawing);
  });
}
