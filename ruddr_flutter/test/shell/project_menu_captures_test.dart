import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show showProject;
import '../support/captures.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/new_project_fixtures.dart';
import '../support/system.dart';
import 'project_menu_test.dart' show openMenuOf;
import 'project_rename_test.dart' show pebbleSyncRow;

// Captures of a project's menu from its row at the rail's foot (L708), over
// the row, in both themes.

void main() {
  testWidgets(
    "Given Projects open on pebble_sync's Overview, its row at the rail's foot, in the light theme, "
    "when its row's ⋯ is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(tester, ProjectOfYourOwn.backend());
      await showProject(tester, Projects.pebbleSync.id);
      await openMenuOf(tester, pebbleSyncRow);

      final size = await captureWindow(tester, 'l708-project-menu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Projects open on pebble_sync's Overview, its row at the rail's foot, in the dark theme, "
    "when its row's ⋯ is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPage(tester, ProjectOfYourOwn.backend());
      await showProject(tester, Projects.pebbleSync.id);
      await openMenuOf(tester, pebbleSyncRow);

      final size = await captureWindow(tester, 'l708-project-menu.dark');

      expect(size, desktopDrawing);
    },
  );
}
