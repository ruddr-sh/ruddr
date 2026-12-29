import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ArchivedChats;
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/agents_page_fixtures.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/list_find.dart' show foundSaid;
import '../support/motion.dart';
import 'home_find_test.dart' show clearOf, findOf, homeGlass, typeIn;
import 'home_swipe_test.dart' show swipeAcross, tapView;
import 'projects_test.dart' show homeChats, tapAndSettle;

// What Find in Home's chats finds, and that it shows it (shell.md, *One
// Find*; L642): a chat by what its row says, its name, its role, its
// project and its last line, or by its number; one archived under Archived,
// which opens as Find finds in it, and is as you had it once Find is
// cleared; and how many counts the rows that show.

/// What Home's Find says it found, as `1 found`.
String? said(WidgetTester tester) => foundSaid(tester, find.byType(Home));

/// How tall the archived chats stand, their foot and their rows.
double archivedHeight(WidgetTester tester) =>
    tester.getSize(find.byType(ArchivedChats)).height;

void main() {
  group(
    "Given design page 17's chats on the phone, Retry backoff archived among three, Archived folded,",
    () {
      testWidgets(
        "when you type 'backoff' in Home's Find, "
        'then Retry backoff alone shows, under Archived, and Find says 1 found.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'backoff');

          expect(homeChats(tester), ['Retry backoff']);
          expect(archivedRows(tester), ['Retry backoff']);
          expect(said(tester), '1 found');
        },
      );

      testWidgets("when you type 'backoff' in Home's Find, "
          'then midway Retry backoff opens in under Archived.', (tester) async {
        await showAgentsPageOnPhone(tester, AgentsPage.backend());
        await tapAndSettle(tester, homeGlass);
        final folded = archivedHeight(tester);

        await tester.enterText(
          find.descendant(
            of: findOf(Home),
            matching: find.byType(EditableText),
          ),
          'backoff',
        );
        await tester.pump();
        await tester.pump(midMotion);
        final midway = archivedHeight(tester);
        await settle(tester);

        expect(midway, inExclusiveRange(folded, archivedHeight(tester)));
      });

      testWidgets(
        "when you type 'backoff' in Home's Find and then tap its ×, "
        'then Archived is folded again, and Home lists every chat as before.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());
          final before = homeChats(tester);

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'backoff');
          await tapAndSettle(tester, clearOf(Home));

          expect(archivedRows(tester), isEmpty);
          expect(homeChats(tester), before);
        },
      );

      testWidgets(
        "when you type 'backoff' in Home's Find and swipe left across what it found, "
        'then Projects shows, with no stop at Focus.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'backoff');
          await swipeAcross(tester, -.8);

          expect(
            containerOf(tester).read(railProvider).view,
            RailView.projects,
          );
        },
      );

      testWidgets(
        "when you type 'pebble_sync' in Home's Find, the project of a chat in the list and of one archived, "
        'then both show, each in its place, and Find says 2 found.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'pebble_sync');

          expect(homeChats(tester), ['Retry fix', 'Retry backoff']);
          expect(archivedRows(tester), ['Retry backoff']);
          expect(said(tester), '2 found');
        },
      );

      testWidgets(
        "when you type 'implementer' in Home's Find, the name of a member of Brief, round 3, archived, "
        'then Brief, round 3 alone shows, whose row holds its team, and Find says 1 found.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'implementer');

          expect(homeChats(tester), ['Brief, round 3']);
          expect(said(tester), '1 found');
        },
      );

      testWidgets(
        "when you type 'git push' in Home's Find, what Retry fix's Allow? asks to run, "
        'then Retry fix shows alone, whose row says so.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'git push');

          expect(homeChats(tester), ['Retry fix']);
        },
      );

      testWidgets("when you type '7' in Home's Find, "
          'then Cadernos, chat 7, shows alone.', (tester) async {
        await showAgentsPageOnPhone(tester, AgentsPage.backend());

        await tapAndSettle(tester, homeGlass);
        await typeIn(tester, Home, '7');

        expect(homeChats(tester), ['Cadernos']);
      });

      testWidgets("when you type 'chat 31' in Home's Find, "
          "then Probe Claude's resume, chat 31, shows alone, under Archived.", (
        tester,
      ) async {
        await showAgentsPageOnPhone(tester, AgentsPage.backend());

        await tapAndSettle(tester, homeGlass);
        await typeIn(tester, Home, 'chat 31');

        expect(homeChats(tester), ["Probe Claude's resume"]);
        expect(archivedRows(tester), ["Probe Claude's resume"]);
      });

      testWidgets("when you type 'marsh' in Home's Find, which no row says, "
          'then no chat shows, nor Archived, and Find says 0 found.', (
        tester,
      ) async {
        await showAgentsPageOnPhone(tester, AgentsPage.backend());

        await tapAndSettle(tester, homeGlass);
        await typeIn(tester, Home, 'marsh');

        expect(homeChats(tester), isEmpty);
        expect(archivedFoot, findsNothing);
        expect(said(tester), '0 found');
      });
    },
  );

  testWidgets(
    "Given design page 17's chats on the phone, three archived, Archived open, "
    "when you type 'backoff' in Home's Find and then tap its ×, "
    'then Archived is open still, its three chats under it.',
    (tester) async {
      await showAgentsPageOnPhone(tester, AgentsPage.backend());
      await tester.ensureVisible(archivedFoot);
      await tapAndSettle(tester, archivedFoot);

      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'backoff');
      await tapAndSettle(tester, clearOf(Home));

      expect(archivedRows(tester), [
        'Retry backoff',
        "Probe Claude's resume",
        'Brief, round 3',
      ]);
    },
  );

  testWidgets(
    'Given Cadernos, chat 7, started on issue #31 on the phone, and another chat numbered 31, '
    "when you type '#31' in Home's Find, "
    'then Cadernos shows alone.',
    (tester) async {
      await showAgentsPageOnPhone(
        tester,
        AgentsPage.backend(
          chats: [
            for (final chat in AgentsPage.chats)
              chat.id == ChatState.cadernos.id
                  ? chat.copyWith(issues: const [31])
                  : chat,
          ],
        ),
      );

      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, '#31');

      expect(homeChats(tester), ['Cadernos']);
    },
  );

  testWidgets('Given Triage in the role of a navigator on the phone, '
      "when you type 'navigator' in Home's Find, "
      'then Triage shows alone.', (tester) async {
    await showAgentsPageOnPhone(
      tester,
      AgentsPage.backend(
        chats: [
          for (final chat in AgentsPage.chats)
            chat.id == ChatState.triage.id
                ? chat.copyWith(role: 'navigator')
                : chat,
        ],
      ),
    );

    await tapAndSettle(tester, homeGlass);
    await typeIn(tester, Home, 'navigator');

    expect(homeChats(tester), ['Triage']);
  });

  group(
    "Given design page 17's chats on the phone, Home in Focus, field_notebook hidden in the filter and its three chats resting,",
    () {
      testWidgets(
        "when you type 'field_notebook' in Home's Find, "
        'then its three chats show, as All shows them, and Find says 3 found.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());
          await _focusHidingFieldNotebook(tester);

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'field_notebook');

          expect(homeChats(tester), ['Observações', 'Contagens', 'Cadernos']);
          expect(said(tester), '3 found');
        },
      );

      testWidgets(
        "when you type 'field_notebook' in Home's Find and then tap its ×, "
        'then Home is in Focus again, listing what it listed.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());
          await _focusHidingFieldNotebook(tester);
          final before = homeChats(tester);

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'field_notebook');
          await tapAndSettle(tester, clearOf(Home));

          expect(homeChats(tester), before);
        },
      );

      testWidgets(
        "when you type 'field_notebook' in Home's Find and tap Focus, "
        'then Find is cleared, and Home lists what Focus listed.',
        (tester) async {
          await showAgentsPageOnPhone(tester, AgentsPage.backend());
          await _focusHidingFieldNotebook(tester);
          final before = homeChats(tester);

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'field_notebook');
          await tapView(tester, 'Focus');

          expect(said(tester), isNull);
          expect(homeChats(tester), before);
        },
      );
    },
  );
}

/// Shows Home's Focus, field_notebook hidden in the filter.
Future<void> _focusHidingFieldNotebook(WidgetTester tester) async {
  containerOf(tester).read(railChoicesProvider.notifier)
    ..look(ChatsLens.focus)
    ..tick(Projects.fieldNotebook.id);
  await settle(tester);
}
