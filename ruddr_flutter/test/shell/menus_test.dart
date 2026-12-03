import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show PlusMenu;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LivePageRow;
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuDivider, MenuItem, MenuPanel;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart' show showProject;
import '../support/chat_menu.dart'
    show
        menuOf,
        overviewArchivedFoot,
        overviewMenuOf,
        overviewRowOf,
        railRowOf,
        rightClick,
        showAgentsPage;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/templates.dart' show openChatOf;
import '../support/threads.dart';
import 'icon_tips_test.dart' show inChat, keyBeside, menuItem;
import 'new_page_test.dart' show drift, livePagesOf;
import 'quick_note_test.dart' show noteDialog;
import 'web_page_test.dart' show addressField;
import 'window_keys_test.dart' show openDesignPages, openDrift, withAllDoors;

// Each thing has one menu (navigation.md, *Doors, menus and keys*, rule 2;
// design page 23, Menus): a chat's, opened by its ⋯ or a right-click on its
// row, with New page beside New thread, an archived chat's in its project's
// Overview too; the rail's +, with New note…; and a live page's, opened by
// its head's ⋯ or a right-click on its row in Pages.

/// What the menu that shows holds, in its order: each item's words, and
/// `—` for a line between them.
String menuShown(WidgetTester tester) => [
  for (final widget in tester.widgetList<Widget>(
    find.descendant(
      of: find.byType(MenuPanel),
      matching: find.byWidgetPredicate(
        (widget) => widget is MenuItem || widget is MenuDivider,
      ),
    ),
  ))
    widget is MenuItem ? widget.label : '—',
].join(', ');

/// The rail's +.
Finder get railPlus =>
    find.descendant(of: find.byType(PlusMenu), matching: iconNamed('New'));

/// Drift's row in Design pages' Pages, its one live page.
Finder get driftRow => find.byType(LivePageRow);

/// Goes from drift's page up to Design pages' Pages, its row among them,
/// through the chat's Pages door (live.md, *Round 2: the head beside the
/// page*).
Future<void> upToPages(WidgetTester tester) async {
  await tapThenSettle(tester, pagesButton);
}

void main() {
  group(
    'Given Design pages open on the desktop, with its page, decisions and threads,',
    () {
      testWidgets(
        "when the chat's ⋯ is clicked, "
        'then its menu holds New thread, New page, Rename, Start fresh, Review its work, a line, Archive and Delete….',
        (tester) async {
          await openDesignPages(tester, withAllDoors());

          await tapThenSettle(tester, inChat(iconNamed('More')));

          expect(
            menuOf(tester),
            'New thread, New page, Rename, Start fresh, Review its work, —, Archive, Delete…',
          );
        },
      );

      testWidgets("when the chat's ⋯ is clicked, "
          'then its New page names Ctrl+T beside it.', (tester) async {
        await openDesignPages(tester, withAllDoors());

        await tapThenSettle(tester, inChat(iconNamed('More')));

        expect(keyBeside(tester, 'New page'), 'Ctrl+T');
      });

      testWidgets("when Design pages' row is right-clicked, "
          'then its menu holds what its ⋯ holds, in the same order.', (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());

        await rightClick(tester, railRowOf('Design pages'));
        await letPageSettle(tester);

        expect(
          menuOf(tester),
          'New thread, New page, Rename, Start fresh, Review its work, —, Archive, Delete…',
        );
      });

      testWidgets("when New page is chosen in the chat's ⋯, "
          "then the panel opens on Design pages' new page.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await tapThenSettle(tester, inChat(iconNamed('More')));

        await tapThenSettle(tester, menuItem('New page'));

        expect(
          (open: panelOf(tester).open, newPage: panelOf(tester).newPageOf),
          (open: true, newPage: PagesPage.chat.id),
        );
      });

      testWidgets("when New page is chosen on Brief's row, "
          "then Brief opens, its panel on Brief's new page.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await tester.ensureVisible(railRowOf('Brief'));
        await letPageSettle(tester);
        await rightClick(tester, railRowOf('Brief'));
        await letPageSettle(tester);

        await tapThenSettle(tester, menuItem('New page'));

        expect(
          (open: openChatOf(tester), newPage: panelOf(tester).newPageOf),
          (open: DecisionsPage.brief.id, newPage: DecisionsPage.brief.id),
        );
      });

      testWidgets(
        "when the rail's + is clicked, "
        'then its menu holds New chat, New team…, Bring in…, New note…, a line, New project… and Roles and teams.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());

          await tapThenSettle(tester, railPlus);

          expect(
            menuShown(tester),
            'New chat, New team…, Bring in…, New note…, —, New project…, Roles and teams',
          );
        },
      );

      testWidgets("when the rail's + is clicked, "
          'then its New note… names Ctrl+Shift+N beside it.', (tester) async {
        await openDesignPages(tester, withAllDoors());

        await tapThenSettle(tester, railPlus);

        expect(keyBeside(tester, 'New note…'), 'Ctrl+Shift+N');
      });

      testWidgets("when New note… is chosen in the rail's +, "
          'then the note dialog opens.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        await tapThenSettle(tester, railPlus);

        await tapThenSettle(tester, menuItem('New note…'));

        expect(noteDialog, findsOneWidget);
      });
    },
  );

  group("Given drift's page live in Design pages, its Pages listing it,", () {
    testWidgets(
      'when its row is right-clicked, '
      "then its head's menu opens: Forward, a line, Address…, Copy the address, Open in your browser, a line, Pin and Close the page.",
      (tester) async {
        await openDrift(tester);
        await upToPages(tester);

        await rightClick(tester, driftRow);
        await letPageSettle(tester);

        expect(
          menuShown(tester),
          'Forward, —, Address…, Copy the address, Open in your browser, —, '
          'Pin: keep it awake when away, Close the page',
        );
      },
    );

    testWidgets('when its row is right-clicked and Close the page chosen, '
        'then the page closes.', (tester) async {
      await openDrift(tester);
      await upToPages(tester);
      await rightClick(tester, driftRow);
      await letPageSettle(tester);

      await tapThenSettle(tester, menuItem('Close the page'));

      expect(livePagesOf(tester), isEmpty);
    });

    testWidgets(
      'when its row is right-clicked and Address… chosen, '
      "then the page shows again, its head taking an address in its title's place.",
      (tester) async {
        await openDrift(tester);
        await upToPages(tester);
        await rightClick(tester, driftRow);
        await letPageSettle(tester);

        await tapThenSettle(tester, menuItem('Address…'));

        expect(
          (
            shows: panelOf(tester).webShown,
            address: tester.widget<EditableText>(addressField).controller.text,
          ),
          (shows: drift, address: 'pub.dev/packages/drift'),
        );
      },
    );
  });

  group(
    "Given herdr's Overview, its Archived open, listing the archived chat Brief, round 3,",
    () {
      testWidgets('when its row is right-clicked, '
          'then its menu holds Reopen, a line and Delete…, as its ⋯ does.', (
        tester,
      ) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await showProject(tester, Projects.herdr.id);
        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        await rightClick(tester, overviewRowOf('Brief, round 3'));
        await settle(tester);

        expect(menuOf(tester), 'Reopen, —, Delete…');
      });

      testWidgets('when its ⋯ is clicked, '
          'then its menu holds Reopen, a line and Delete….', (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await showProject(tester, Projects.herdr.id);
        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        await tester.tap(overviewMenuOf('Brief, round 3'));
        await settle(tester);

        expect(menuOf(tester), 'Reopen, —, Delete…');
      });
    },
  );
}
