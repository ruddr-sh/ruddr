import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LivePageRow;
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuDivider, MenuItem, MenuPanel;

import '../support/agents_page_fixtures.dart';
import '../support/app.dart' show showProject;
import '../support/chat_menu.dart' as chat_menu show menuItem;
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
import '../support/keys.dart' show tipSays;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/templates.dart' show openChatOf;
import '../support/threads.dart';
import 'icon_tips_test.dart' show inChat, menuItem;
import 'new_page_test.dart' show drift, livePagesOf;
import 'web_page_test.dart' show addressField;
import 'window_keys_test.dart' show openDesignPages, openDrift, withAllDoors;

// Each thing has one menu (navigation.md, *Doors, menus and keys*, rule 2;
// design page 23, Menus): a chat's, opened by its ⋯ or a right-click on its
// row, with New page between New thread and New terminal in its first row
// (small-r4/p2 A), an archived chat's in its project's
// Overview too; and a live page's, opened by its head's ⋯ or a right-click
// on its row in Pages. The rail's + opens none (navigation.md, *One + per
// page*).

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

/// Drift's row in Design pages' Pages, its one live page.
Finder get driftRow => find.byType(LivePageRow);

/// Goes from drift's page up to Design pages' Pages, its row among them,
/// through the chat's Pages door (live.md, *Round 2: the head beside the
/// page*).
Future<void> upToPages(WidgetTester tester) async {
  await tapThenSettle(tester, pagesButton);
}

void main() {
  readsSemantics();

  group(
    'Given Design pages open on the desktop, with its page, decisions and threads,',
    () {
      testWidgets(
        "when the chat's ⋯ is clicked, "
        "then its menu holds New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, a line, Archive and Delete… (small-r4/p2 A).",
        (tester) async {
          await openDesignPages(tester, withAllDoors());

          await tapThenSettle(tester, inChat(iconNamed('More')));

          expect(
            menuOf(tester),
            'New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, —, Archive, Delete…',
          );
        },
      );

      testWidgets(
        "when the chat's ⋯ is clicked and the pointer rests on New's page, "
        'then its tip says New page, naming Ctrl+T (small-r4/p2 A).',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await tapThenSettle(tester, inChat(iconNamed('More')));

          await restOn(tester, chat_menu.menuItem('New page'));

          expect(
            tipSays(chat_menu.menuItem('New page'), 'New page', keys: 'Ctrl+T'),
            findsOneWidget,
          );
        },
      );

      testWidgets("when Design pages' row is right-clicked, "
          'then its menu holds what its ⋯ holds, in the same order.', (
        tester,
      ) async {
        await openDesignPages(tester, withAllDoors());

        await rightClick(tester, railRowOf('Design pages'));
        await letPageSettle(tester);

        expect(
          menuOf(tester),
          'New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, —, Archive, Delete…',
        );
      });

      testWidgets("when New page is chosen in the chat's ⋯, "
          "then the panel opens on Design pages' new page.", (tester) async {
        await openDesignPages(tester, withAllDoors());
        await tapThenSettle(tester, inChat(iconNamed('More')));

        await tapThenSettle(tester, chat_menu.menuItem('New page'));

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

        await tapThenSettle(tester, chat_menu.menuItem('New page'));

        expect(
          (open: openChatOf(tester), newPage: panelOf(tester).newPageOf),
          (open: DecisionsPage.brief.id, newPage: DecisionsPage.brief.id),
        );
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
    "Given kestrel's Overview, its Archived open, listing the archived chat Brief, round 3,",
    () {
      testWidgets('when its row is right-clicked, '
          'then its menu holds Reopen, a line and Delete…, as its ⋯ does.', (
        tester,
      ) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await showProject(tester, Projects.kestrel.id);
        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        await rightClick(tester, overviewRowOf('Brief, round 3'));
        await settle(tester);

        expect(menuOf(tester), 'Reopen, —, Delete…');
      });

      testWidgets('when its ⋯ is clicked, '
          'then its menu holds Reopen, a line and Delete….', (tester) async {
        await showAgentsPage(tester, AgentsPage.backend());
        await showProject(tester, Projects.kestrel.id);
        await tester.tap(overviewArchivedFoot);
        await settle(tester);

        await tester.tap(overviewMenuOf('Brief, round 3'));
        await settle(tester);

        expect(menuOf(tester), 'Reopen, —, Delete…');
      });
    },
  );
}
