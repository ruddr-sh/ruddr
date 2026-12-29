import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart';
import '../support/found_words.dart';
import 'home_find_test.dart' show clearOf, homeGlass, typeIn;
import 'projects_test.dart' show tapAndSettle;

// What Home's Find found, marked in the chats' rows, as in the desktop's
// (design page 129, state find-chats; L651).

/// The row of the chat named [name] in Home.
Finder homeRowOf(String name) => find.descendant(
  of: find.byType(Home),
  matching: find.byWidgetPredicate(
    (widget) => widget is ChatRow && widget.chat.name == name,
  ),
);

void main() {
  group("Given design page 17's chats on the phone, Home's Find open,", () {
    testWidgets(
      "when you type 'backoff', which Retry backoff has in its name and in its line, "
      'then its row marks it in both.',
      (tester) async {
        await showAgentsPageOnPhone(tester, AgentsPage.backend());
        await tapAndSettle(tester, homeGlass);

        await typeIn(tester, Home, 'backoff');

        expect(marksIn(tester, homeRowOf('Retry backoff')), [
          'backoff',
          'backoff',
        ]);
      },
    );

    testWidgets("when you type 'basalt', the first word of Triage's project, "
        'then its row marks Basalt there alone.', (tester) async {
      await showAgentsPageOnPhone(tester, AgentsPage.backend());
      await tapAndSettle(tester, homeGlass);

      await typeIn(tester, Home, 'basalt');

      expect(marksIn(tester, homeRowOf('Triage')), ['Basalt']);
    });

    testWidgets(
      "when you type 'TWO lay', the start of Search's line, in other letters, "
      "then its row marks 'Two layouts', to the end of its last word.",
      (tester) async {
        await showAgentsPageOnPhone(tester, AgentsPage.backend());
        await tapAndSettle(tester, homeGlass);

        await typeIn(tester, Home, 'TWO lay');

        expect(marksIn(tester, homeRowOf('Search')), ['Two layouts']);
      },
    );

    testWidgets(
      "when you type 'retry', the first word of Retry fix, which waits on you, "
      'then the word is as bold and as dark under its mark as before.',
      (tester) async {
        await showAgentsPageOnPhone(tester, AgentsPage.backend());
        await tapAndSettle(tester, homeGlass);
        final before = lookOf(tester, homeRowOf('Retry fix'), 'Retry');

        await typeIn(tester, Home, 'retry');

        expect(marksIn(tester, homeRowOf('Retry fix')), contains('Retry'));
        expect(lookOf(tester, homeRowOf('Retry fix'), 'Retry'), before);
      },
    );

    testWidgets("when you type 'retry' and then tap Find's ×, "
        "then Retry fix's row marks nothing.", (tester) async {
      await showAgentsPageOnPhone(tester, AgentsPage.backend());
      await tapAndSettle(tester, homeGlass);

      await typeIn(tester, Home, 'retry');
      await tapAndSettle(tester, clearOf(Home));

      expect(marksIn(tester, homeRowOf('Retry fix')), isEmpty);
    });
  });
}
