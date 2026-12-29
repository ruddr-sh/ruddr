import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ArchivedChats;

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/long_rail.dart' show homeList;
import '../support/motion.dart';
import 'chat_menu_test.dart' show chooseOnTriagesRow;

// Archived opens in place on the desktop, as on the phone (polish.md, *14*;
// L250): the list's last row, after its last chat, its rows opening under
// it in the list's one scroll, with no box of their own over the list; the
// open chat's row selected, and a chat archived opening in at its place.

/// The scroll that holds what [finder] finds, the nearest.
Scrollable scrollOf(WidgetTester tester, Finder finder) => tester.widget(
  find.ancestor(of: finder, matching: find.byType(Scrollable)).first,
);

void main() {
  group("Given design page 17's chats, Design pages open on the desktop,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentsPage.backend());

    testWidgets(
      'when you click the archived foot, '
      "then Retry backoff's row stands in the list's own scroll, as Triage's does.",
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);

        await tester.tap(archivedFoot);
        await settle(tester);

        expect(
          identical(
            scrollOf(tester, archivedRowOf('Retry backoff')),
            scrollOf(tester, railRowOf('Triage')),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      "when you click the archived foot and choose Archive on Triage's row, "
      'then Triage opens in first under Archived, the latest archived.',
      (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await tester.tap(archivedFoot);
        await settle(tester);

        await chooseOnTriagesRow(tester, 'Archive');

        expect(archivedRows(tester).first, 'Triage');
      },
    );
  });

  testWidgets(
    "Given design page 17's chats, Retry backoff open, archived 10 minutes ago, "
    'when you click the archived foot, '
    "then Retry backoff's row under it is selected.",
    (tester) async {
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: AgentsPage.retryBackoff.id,
      );

      await tester.tap(archivedFoot);
      await settle(tester);

      expect(
        tester.widget<ChatRow>(archivedRowOf('Retry backoff')).selected,
        isTrue,
      );
    },
  );

  testWidgets(
    "Given design page 17's chats on the phone, three of them archived, "
    'when Archived at the foot of Home is tapped, '
    "then its three rows stand in Home's own list, the latest archived first.",
    (tester) async {
      await showAgentsPageOnPhone(tester, AgentsPage.backend());

      await tester.ensureVisible(archivedFoot);
      await settle(tester);
      await tester.tap(archivedFoot);
      await settle(tester);

      expect(
        find.descendant(of: homeList, matching: find.byType(ArchivedChats)),
        findsOneWidget,
      );
      expect(archivedRows(tester), [
        'Retry backoff',
        "Probe Claude's resume",
        'Brief, round 3',
      ]);
    },
  );
}
