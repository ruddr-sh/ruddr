import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart';
import 'roles_screen_test.dart';

// Captures of Roles and teams on the phone (A248), for the coordinator to
// hold to design page 68's Roles and teams: its lists (`#ph-list`), your
// reviewer's screen (`#ph-role`), its instructions full screen
// (`#ph-edit`) and Small team's screen (`#ph-tmpl`), from a new chat in
// pebble_sync.

/// Opens Roles and teams from a new chat's Role in pebble_sync, on the
/// phone in [brightness], with page 17's roles and team templates, your
/// reviewer with page 68's instructions, letting it come.
Future<void> showRoles(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openNewChatsRoleIn(
    tester,
    TemplatesPage.backend(bodies: {yourReviewer: TemplatesPage.reviewerBody}),
    project: Projects.pebbleSync.name,
  );
  await pickInRole(tester, 'Roles and teams…');
}

void main() {
  testWidgets(
    "Given the phone in the light theme, with page 17's roles and team templates, and a new chat from Chats' + in pebble_sync, its card's Role open, "
    'when Roles and teams… is picked and the window is captured, '
    'then the capture holds its lists, Roles and Teams, yours under Everywhere.',
    (tester) async {
      await showRoles(tester, Brightness.light);

      await captureWindow(tester, 'phone-roles-list.light');

      expect(listedOf(tester), startsWith('ROLES · Everywhere'));
    },
  );

  testWidgets(
    "Given the phone in the light theme, with page 17's roles and team templates, your reviewer with page 68's instructions, and Roles and teams open from a new chat in pebble_sync, "
    'when your reviewer is tapped and the window is captured, '
    "then the capture holds its screen, Everywhere, Codex · sol · high and its instructions.",
    (tester) async {
      await showRoles(tester, Brightness.light);
      await tester.tap(on(rolesScreen, find.text('reviewer')));
      await settle(tester);

      await captureWindow(tester, 'phone-roles-role.light');

      expect(
        on(templateScreen, find.text('Codex · sol · high')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the phone in the light theme, with page 17's roles and team templates, your reviewer with page 68's instructions, and its screen open from Roles and teams, from a new chat in pebble_sync, "
    'when Edit is tapped and the window is captured, '
    "then the capture holds its instructions full screen, Done in the bar.",
    (tester) async {
      await showRoles(tester, Brightness.light);
      await tester.tap(on(rolesScreen, find.text('reviewer')));
      await settle(tester);
      await tester.tap(on(templateScreen, find.text('Edit')));
      await settle(tester);

      await captureWindow(tester, 'phone-roles-edit.light');

      expect(on(instructionsScreen, buttonSaying('Done')), findsOneWidget);
    },
  );

  testWidgets(
    "Given the phone in the light theme, with page 17's roles and team templates, and Roles and teams open from a new chat in pebble_sync, "
    'when Small team is tapped and the window is captured, '
    "then the capture holds its screen, its three agents as New team's rows.",
    (tester) async {
      await showRoles(tester, Brightness.light);
      await tester.tap(on(rolesScreen, find.text('Small team')));
      await settle(tester);

      await captureWindow(tester, 'phone-roles-team.light');

      expect(phoneTeamRowsOf(tester), hasLength(3));
    },
  );

  testWidgets(
    "Given the phone in the dark theme, with page 17's roles and team templates, and a new chat from Chats' + in pebble_sync, its card's Role open, "
    'when Roles and teams… is picked and the window is captured, '
    'then the capture holds its lists, Roles and Teams, yours under Everywhere.',
    (tester) async {
      await showRoles(tester, Brightness.dark);

      await captureWindow(tester, 'phone-roles-list.dark');

      expect(listedOf(tester), startsWith('ROLES · Everywhere'));
    },
  );

  testWidgets(
    "Given the phone in the dark theme, with page 17's roles and team templates, your reviewer with page 68's instructions, and Roles and teams open from a new chat in pebble_sync, "
    'when your reviewer is tapped and the window is captured, '
    "then the capture holds its screen, Everywhere, Codex · sol · high and its instructions.",
    (tester) async {
      await showRoles(tester, Brightness.dark);
      await tester.tap(on(rolesScreen, find.text('reviewer')));
      await settle(tester);

      await captureWindow(tester, 'phone-roles-role.dark');

      expect(
        on(templateScreen, find.text('Codex · sol · high')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the phone in the dark theme, with page 17's roles and team templates, your reviewer with page 68's instructions, and its screen open from Roles and teams, from a new chat in pebble_sync, "
    'when Edit is tapped and the window is captured, '
    "then the capture holds its instructions full screen, Done in the bar.",
    (tester) async {
      await showRoles(tester, Brightness.dark);
      await tester.tap(on(rolesScreen, find.text('reviewer')));
      await settle(tester);
      await tester.tap(on(templateScreen, find.text('Edit')));
      await settle(tester);

      await captureWindow(tester, 'phone-roles-edit.dark');

      expect(on(instructionsScreen, buttonSaying('Done')), findsOneWidget);
    },
  );

  testWidgets(
    "Given the phone in the dark theme, with page 17's roles and team templates, and Roles and teams open from a new chat in pebble_sync, "
    'when Small team is tapped and the window is captured, '
    "then the capture holds its screen, its three agents as New team's rows.",
    (tester) async {
      await showRoles(tester, Brightness.dark);
      await tester.tap(on(rolesScreen, find.text('Small team')));
      await settle(tester);

      await captureWindow(tester, 'phone-roles-team.dark');

      expect(phoneTeamRowsOf(tester), hasLength(3));
    },
  );
}
