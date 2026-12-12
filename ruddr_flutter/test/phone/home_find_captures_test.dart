import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';

import '../shell/projects_rail_test.dart' show projectView, viewLink;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'home_find_test.dart' show findOf;
import 'projects_test.dart' show tapAndSettle;

// Captures of Find on Home's Chats and on a project's Overview on the
// phone (L391), at the phone's drawing, 412 × 915, light and dark, for the
// coordinator to hold to navigation.md's every list Find: beside Chats and
// Projects, and beside Overview over Larch, as on Roles and teams.

/// Starts the app on the phone in [brightness], on Home's Chats, with the
/// chats of five projects and their teams.
Future<void> showHome(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
}

void main() {
  testWidgets(
    'Given the phone in the light theme, with the chats of five projects and their teams, '
    'when Home shows and the window is captured, '
    "then the capture holds Home's Chats, Find beside Chats and Projects.",
    (tester) async {
      await showHome(tester, Brightness.light);

      await captureWindow(tester, 'phone-home-find.light');

      expect(findOf(Home), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone in the dark theme, with the chats of five projects and their teams, '
    'when Home shows and the window is captured, '
    "then the capture holds Home's Chats, Find beside Chats and Projects.",
    (tester) async {
      await showHome(tester, Brightness.dark);

      await captureWindow(tester, 'phone-home-find.dark');

      expect(findOf(Home), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone in the light theme, with the chats of five projects and their teams, Home in Projects, Larch open, '
    'when its Overview is tapped and the window is captured, '
    "then the capture holds Larch's Overview, Find beside its title.",
    (tester) async {
      await showHome(tester, Brightness.light);
      await tapAndSettle(tester, viewLink('Projects'));

      await tapAndSettle(tester, projectView('Overview'));
      await captureWindow(tester, 'phone-overview-find.light');

      expect(findOf(ProjectScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone in the dark theme, with the chats of five projects and their teams, Home in Projects, Larch open, '
    'when its Overview is tapped and the window is captured, '
    "then the capture holds Larch's Overview, Find beside its title.",
    (tester) async {
      await showHome(tester, Brightness.dark);
      await tapAndSettle(tester, viewLink('Projects'));

      await tapAndSettle(tester, projectView('Overview'));
      await captureWindow(tester, 'phone-overview-find.dark');

      expect(findOf(ProjectScreen), findsOneWidget);
    },
  );
}
