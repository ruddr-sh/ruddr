import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/found_words.dart';
import '../support/motion.dart';
import '../support/rail_find.dart';
import 'new_chat_draft_test.dart' show leaveNewChatWith;

// What the rail's Find found, marked in the chats' rows (design page 129,
// state find-chats; L651): the words you type as Find finds them, where they
// stand in a row's name, its project and its line, by the mark the
// Decisions' Find has, over the row's own look.

void main() {
  group("Given design page 17's chats on the desktop, the rail's Find open,", () {
    testWidgets(
      "when you type 'backoff', which Retry backoff has in its name and in its line, "
      'then its row marks it in both.',
      (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await clickRailGlass(tester);

        await typeInRailFind(tester, 'backoff');

        expect(marksIn(tester, archivedRowOf('Retry backoff')), [
          'backoff',
          'backoff',
        ]);
      },
    );

    testWidgets("when you type 'basalt', the first word of Triage's project, "
        'then its row marks Basalt there alone.', (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'basalt');

      expect(marksIn(tester, foundRowOf('Triage')), ['Basalt']);
    });

    testWidgets(
      "when you type 'git push', which Retry fix's Allow? asks to run, "
      'then its row marks it in what it asks.',
      (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await clickRailGlass(tester);

        await typeInRailFind(tester, 'git push');

        expect(marksIn(tester, foundRowOf('Retry fix')), ['git push']);
      },
    );

    testWidgets(
      "when you type 'TWO lay', the start of Search's line, in other letters, "
      "then its row marks 'Two layouts', to the end of its last word.",
      (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await clickRailGlass(tester);

        await typeInRailFind(tester, 'TWO lay');

        expect(marksIn(tester, foundRowOf('Search')), ['Two layouts']);
      },
    );

    testWidgets("when you type 'chat 5', Contagens' number, "
        'then its row shows with nothing marked in it.', (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'chat ${ChatState.contagens.id.value}');

      expect(foundRowOf('Contagens'), findsOneWidget);
      expect(marksIn(tester, foundRowOf('Contagens')), isEmpty);
    });

    testWidgets("when you type 'retry' and then click Find's ×, "
        "then Retry fix's row marks nothing.", (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());
      await clickRailGlass(tester);

      await typeInRailFind(tester, 'retry');
      await tester.tap(closeRailFind);
      await settle(tester);

      expect(marksIn(tester, railRowOf('Retry fix')), isEmpty);
    });

    testWidgets(
      "when you type 'retry', the first word of Retry fix, which waits on you, "
      'then the word is as bold and as dark under its mark as before.',
      (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await clickRailGlass(tester);
        final before = lookOf(tester, railRowOf('Retry fix'), 'Retry');

        await typeInRailFind(tester, 'retry');

        expect(marksIn(tester, foundRowOf('Retry fix')), contains('Retry'));
        expect(lookOf(tester, foundRowOf('Retry fix'), 'Retry'), before);
      },
    );
  });

  testWidgets(
    "Given design page 17's chats on the desktop, a new chat left with 'Draw a new rail' in its box, "
    "when you type 'new' in the rail's Find, "
    'then its row marks it in New chat, muted as before, and in none of the words you left.',
    (tester) async {
      await showAgentsPage(tester, AgentsPage.backend());
      await leaveNewChatWith(tester, 'Draw a new rail');
      final before = lookOf(tester, railRowOf('New chat'), 'New');

      await clickRailGlass(tester);
      await typeInRailFind(tester, 'new');

      expect(marksIn(tester, foundRowOf('New chat')), ['New']);
      expect(lookOf(tester, foundRowOf('New chat'), 'New'), before);
    },
  );
}
