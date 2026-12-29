import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/rail_find.dart';
import '../support/system.dart';

// Captures of the rail's Find (L646), for the coordinator to hold to design
// page 129's state go: what it found, the first one ready, the archived one
// under Archived.

void main() {
  testWidgets(
    "Given design page 17's chats on the desktop, Design pages open, in the light theme, "
    "when the magnifier is clicked, 'pebble_sync' typed and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'pebble_sync');

      final size = await captureWindow(tester, 'rail-find.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats on the desktop, Design pages open, in the dark theme, "
    "when the magnifier is clicked, 'pebble_sync' typed and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'pebble_sync');

      final size = await captureWindow(tester, 'rail-find.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats on the desktop, Design pages open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );

      final size = await captureWindow(tester, 'rail-find-glass.light');

      expect(size, desktopDrawing);
    },
  );
}
