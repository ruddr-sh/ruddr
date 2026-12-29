import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/home.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import 'home_find_test.dart' show homeGlass, typeIn;
import 'projects_test.dart' show tapAndSettle;

// Captures of what Home's Find found, marked in the chats' rows (L651), for
// the coordinator to hold to design page 129's state find-chats.

void main() {
  testWidgets("Given design page 17's chats on the phone, in the light theme, "
      "when you type 'retry' in Home's Find and the window is captured, "
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAgentsPageOnPhone(tester, AgentsPage.backend());
    await tapAndSettle(tester, homeGlass);
    await typeIn(tester, Home, 'retry');

    final size = await captureWindow(tester, 'phone-find-marks.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given design page 17's chats on the phone, in the dark theme, "
      "when you type 'retry' in Home's Find and the window is captured, "
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAgentsPageOnPhone(tester, AgentsPage.backend());
    await tapAndSettle(tester, homeGlass);
    await typeIn(tester, Home, 'retry');

    final size = await captureWindow(tester, 'phone-find-marks.dark');

    expect(size, phoneDrawing);
  });
}
