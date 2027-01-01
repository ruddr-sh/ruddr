import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/role_menu.dart' show RoleMenuPanel;

import '../shell/agent_card_test.dart' show openRoles;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart';

// Captures of teams on the phone (A247), for the coordinator to hold to
// design page 68: a new chat's Role in pebble_sync, its roles, your Small
// team and Empty (`#role-sheet`); New team's sheet on Small team
// (`#ph-team`, Its members); and its reviewer's card (A member tapped).

/// Opens Home on the phone with page 17's roles and team templates in
/// [brightness], then a new chat from Chats' +, in pebble_sync, and the
/// Role of its card, standing in its chat area (A262), letting each come.
Future<void> showRoleSheet(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showAgentsPageOnPhone(tester, TemplatesPage.backend());
  await chooseNewChat(tester);
  await settle(tester);
  await openRoles(tester);
}

void main() {
  testWidgets(
    "Given the phone at Home in the light theme, with page 17's roles and team templates, "
    "when a new chat's Role opens in pebble_sync and the window is captured, "
    'then the capture holds the roles, then Small team and Empty under its line.',
    (tester) async {
      await showRoleSheet(tester, Brightness.light);

      await captureWindow(tester, 'phone-teams-role-sheet.light');

      expect(
        find.descendant(
          of: find.byType(RoleMenuPanel),
          matching: itemSaying('Small team'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the phone at Home in the dark theme, with page 17's roles and team templates, "
    "when a new chat's Role opens in pebble_sync and the window is captured, "
    'then the capture holds the roles, then Small team and Empty under its line.',
    (tester) async {
      await showRoleSheet(tester, Brightness.dark);

      await captureWindow(tester, 'phone-teams-role-sheet.dark');

      expect(
        find.descendant(
          of: find.byType(RoleMenuPanel),
          matching: itemSaying('Small team'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the phone at Home in the light theme, with page 17's roles and team templates, and a new chat's Role open in pebble_sync, "
    'when Small team is picked and the window is captured, '
    "then the capture holds New team's sheet on Small team, its three rows.",
    (tester) async {
      await showRoleSheet(tester, Brightness.light);
      await pickInRole(tester, 'Small team');

      await captureWindow(tester, 'phone-teams-team.light');

      expect(phoneTeamRowsOf(tester), hasLength(3));
    },
  );

  testWidgets(
    "Given the phone at Home in the dark theme, with page 17's roles and team templates, and a new chat's Role open in pebble_sync, "
    'when Small team is picked and the window is captured, '
    "then the capture holds New team's sheet on Small team, its three rows.",
    (tester) async {
      await showRoleSheet(tester, Brightness.dark);
      await pickInRole(tester, 'Small team');

      await captureWindow(tester, 'phone-teams-team.dark');

      expect(phoneTeamRowsOf(tester), hasLength(3));
    },
  );

  testWidgets(
    "Given the phone at Home in the light theme, with page 17's roles and team templates, and New team's sheet open on Small team from a new chat in pebble_sync, "
    "when its reviewer's row is tapped and the window is captured, "
    "then the capture holds the reviewer's card over the sheet, in Small team.",
    (tester) async {
      await showRoleSheet(tester, Brightness.light);
      await pickInRole(tester, 'Small team');
      await tester.tap(teamRowOf('reviewer'));
      await settle(tester);

      await captureWindow(tester, 'phone-teams-member.light');

      expect(
        inMemberCard('reviewer', find.text('in Small team')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the phone at Home in the dark theme, with page 17's roles and team templates, and New team's sheet open on Small team from a new chat in pebble_sync, "
    "when its reviewer's row is tapped and the window is captured, "
    "then the capture holds the reviewer's card over the sheet, in Small team.",
    (tester) async {
      await showRoleSheet(tester, Brightness.dark);
      await pickInRole(tester, 'Small team');
      await tester.tap(teamRowOf('reviewer'));
      await settle(tester);

      await captureWindow(tester, 'phone-teams-member.dark');

      expect(
        inMemberCard('reviewer', find.text('in Small team')),
        findsOneWidget,
      );
    },
  );
}
