import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';

import '../shell/projects_rail_test.dart' show projectView, viewLink;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'home_find_test.dart' show findOf, homeGlass;
import 'projects_test.dart' show tapAndSettle;

// Captures of Find on Home's Chats and on a project's Overview on the
// phone (L391), at the phone's drawing, 412 × 915, light and dark, for the
// coordinator to hold to navigation.md's every list Find: beside Chats and
// Projects, and beside Overview over Larch, as on Roles and teams. Home's
// stands as its glass, and opens across the bar from it, also 360 × 800
// (L397; doors/p2 A, pin 4).

/// Starts the app on the phone in [brightness], on Home's Chats, with the
/// chats of five projects and their teams, the phone [size], its drawing's
/// unless given.
Future<void> showHome(
  WidgetTester tester,
  Brightness brightness, {
  Size size = phoneDrawing,
}) async {
  setSystemBrightness(tester, brightness);
  setWindowSize(tester, size);
  await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
}

void main() {
  testWidgets(
    'Given the phone in the light theme, with the chats of five projects and their teams, '
    'when Home shows and the window is captured, '
    "then the capture holds Home's Chats, Find as its glass beside Chats and Projects (L397).",
    (tester) async {
      await showHome(tester, Brightness.light);

      await captureWindow(tester, 'phone-home-find.light');

      expect(homeGlass, findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone in the dark theme, with the chats of five projects and their teams, '
    'when Home shows and the window is captured, '
    "then the capture holds Home's Chats, Find as its glass beside Chats and Projects (L397).",
    (tester) async {
      await showHome(tester, Brightness.dark);

      await captureWindow(tester, 'phone-home-find.dark');

      expect(homeGlass, findsOneWidget);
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

  testWidgets(
    'Given the phone 360 wide in the light theme, with the chats of five projects and their teams, '
    'when Home shows and the window is captured, '
    "then the capture holds Home's Chats, Find as its glass beside Chats and Projects (L397).",
    (tester) async {
      await showHome(tester, Brightness.light, size: const Size(360, 800));

      await captureWindow(tester, 'phone-home-glass-360.light');

      expect(homeGlass, findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone 360 wide in the dark theme, with the chats of five projects and their teams, '
    'when Home shows and the window is captured, '
    "then the capture holds Home's Chats, Find as its glass beside Chats and Projects (L397).",
    (tester) async {
      await showHome(tester, Brightness.dark, size: const Size(360, 800));

      await captureWindow(tester, 'phone-home-glass-360.dark');

      expect(homeGlass, findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone 360 wide in the light theme, with the chats of five projects and their teams, '
    "when Find's glass is tapped and the window is captured, "
    "then the capture holds Home's Find open across the bar (L397).",
    (tester) async {
      await showHome(tester, Brightness.light, size: const Size(360, 800));

      await tapAndSettle(tester, homeGlass);
      await captureWindow(tester, 'phone-home-find-open-360.light');

      expect(findOf(Home), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone 360 wide in the dark theme, with the chats of five projects and their teams, '
    "when Find's glass is tapped and the window is captured, "
    "then the capture holds Home's Find open across the bar (L397).",
    (tester) async {
      await showHome(tester, Brightness.dark, size: const Size(360, 800));

      await tapAndSettle(tester, homeGlass);
      await captureWindow(tester, 'phone-home-find-open-360.dark');

      expect(findOf(Home), findsOneWidget);
    },
  );
}
