import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;

import '../phone/home_find_test.dart' show homeGlass, typeIn;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart' show showAgentsPage, showAgentsPageOnPhone;
import '../support/fixtures.dart';
import '../support/messages_find.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/rail_find.dart';
import '../support/system.dart';
import 'chat_find_test.dart' show foundIn, said, searchSaying;

// Captures of what Find found in your messages (A630), for the coordinator to
// hold to design page 133's `#find-a`, `#find-open` and `#phone-a`: a chat
// found by its row over Messages, whose rows are yours, an agent's and an
// archived chat's.

/// Design page 17's chats, three of which say retry in their messages:
/// Design pages in one of yours, Cadernos, and Retry backoff, archived.
FakeBackend retrySaid() {
  final backend = AgentsPage.backend();
  Chat named(String name) =>
      backend.chats.firstWhere((chat) => chat.name == name);
  return backend
    ..messagesSaying = (_) => [
      saysIn(
        named('Design pages'),
        'Ask it again once the retry has run, then tell me what it says.',
        by: FoundKind.yours,
        at: DateTime(2026, 11, 4, 21, 59),
        count: 12,
      ),
      saysIn(
        named('Search'),
        'The page ends with retry, so nobody has to type it.',
        at: DateTime(2026, 10, 19, 9),
        count: 3,
      ),
      saysIn(
        named('Retry backoff'),
        'Does retry need sudo?',
        at: DateTime(2026, 10, 2, 9),
      ),
    ];
}

void main() {
  testWidgets(
    "Given design page 17's chats on the desktop, three of which say retry in their messages, in the light theme, "
    "when 'retry' is typed in the rail's Find and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(tester, retrySaid(), chat: ChatState.designPages.id);
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'retry');

      final size = await captureWindow(tester, 'messages-find.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats on the desktop, three of which say retry in their messages, in the dark theme, "
    "when 'retry' is typed in the rail's Find and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPage(tester, retrySaid(), chat: ChatState.designPages.id);
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'retry');

      final size = await captureWindow(tester, 'messages-find.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search on the desktop, whose message of twelve days ago alone says lantern, in the light theme, '
    'when its row under Messages is clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      final lantern = said('Is the lantern lit?', back: 12, n: 3);
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: searchSaying([lantern])
          ..messagesSaying = (_) => [
            MessagesIn(
              chat: ChatState.search.id,
              newest: foundIn(lantern),
              at: lantern.at,
              by: FoundKind.yours,
              count: 1,
            ),
          ],
      );
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'lantern');
      await tester.tap(messageRowOf('Search'));
      await settle(tester);

      final size = await captureWindow(tester, 'messages-find-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the rail's Find on the desktop, and a server that takes its time over the messages, in the light theme, "
    "when 'retry' is typed, the search takes a while and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        retrySaid()..holdsMessages = true,
        chat: ChatState.designPages.id,
      );
      await clickRailGlass(tester);
      await typeInRailFind(tester, 'retry');
      await tester.pump(onItsWayAfter);
      await settle(tester);

      final size = await captureWindow(tester, 'messages-find-looks.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats on the phone, three of which say retry in their messages, in the light theme, "
    "when 'retry' is typed in Home's Find and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPageOnPhone(tester, retrySaid());
      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'retry');

      final size = await captureWindow(tester, 'phone-messages-find.light');

      expect(size, phoneDrawing);
    },
  );
}
