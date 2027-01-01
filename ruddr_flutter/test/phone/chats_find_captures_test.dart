import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/phone/home.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/system.dart';
import 'home_find_test.dart' show homeGlass, typeIn;
import 'projects_test.dart' show homeChats, tapAndSettle;

// Captures of Home's Find in Chats on the phone finding a chat in the list
// and one archived, under Archived, open (L642), at the phone's drawing,
// light and dark, for the coordinator to hold to shell.md's One Find.

void main() {
  testWidgets(
    "Given the phone in the light theme, with design page 17's chats, three of them archived, "
    "when you type 'pebble_sync' in Home's Find and the window is captured, "
    'then the capture holds Retry fix, and Retry backoff under Archived.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPageOnPhone(tester, AgentsPage.backend());

      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'pebble_sync');
      await captureWindow(tester, 'phone-home-found-archived.light');

      expect(homeChats(tester), ['Retry fix', 'Retry backoff']);
    },
  );

  testWidgets(
    "Given the phone in the dark theme, with design page 17's chats, three of them archived, "
    "when you type 'pebble_sync' in Home's Find and the window is captured, "
    'then the capture holds Retry fix, and Retry backoff under Archived.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPageOnPhone(tester, AgentsPage.backend());

      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'pebble_sync');
      await captureWindow(tester, 'phone-home-found-archived.dark');

      expect(homeChats(tester), ['Retry fix', 'Retry backoff']);
    },
  );
}
