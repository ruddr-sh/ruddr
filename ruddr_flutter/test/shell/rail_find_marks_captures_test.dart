import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/rail_find.dart';
import '../support/system.dart';

// Captures of what the rail's Find found, marked in the chats' rows (L651),
// for the coordinator to hold to design page 129's state find-chats.

void main() {
  testWidgets(
    "Given design page 17's chats on the desktop, in the light theme, "
    "when the magnifier is clicked, 'retry' typed and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'retry');

      final size = await captureWindow(tester, 'rail-find-marks.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given design page 17's chats on the desktop, in the dark theme, "
      "when the magnifier is clicked, 'retry' typed and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAgentsPage(
      tester,
      AgentsPage.backend(),
      chat: ChatState.designPages.id,
    );
    await clickRailGlass(tester);
    await typeInRailFind(tester, 'retry');

    final size = await captureWindow(tester, 'rail-find-marks.dark');

    expect(size, desktopDrawing);
  });
}
