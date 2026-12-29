import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/decision_history_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/live_page_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart'
    show LivePageRow, NewPageField;

import '../shell/menus_test.dart' show menuShown;
import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/ask_once.dart';
import '../support/page_fixtures.dart' show ClaudeArtifact;
import '../support/pages.dart' show letPageSettle, pagesButton, siteWeb;
import '../support/chat_menu.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/phone_head_fixtures.dart';
import '../support/semantics.dart';
import 'chat_head_test.dart' show openTheChat;
import 'live_page_test.dart'
    show liveUp, openArtifact, openOpenPages, showDesignPages;
import 'threads_test.dart' show pressBack;

// Each thing has one menu on the phone too (navigation.md, *Doors, menus
// and keys*, the phone; design page 23, The phone): a chat's ⋮ holds what
// its desktop menu holds, in its groups, Archive under a line, and a long
// press on its row opens it, as on a live page's row in its Pages; and a
// decision's ⋮ holds History and Copy its id. Home's + opens none
// (navigation.md, *One + per page*).

/// The row on Home of the chat named [name].
Finder homeRowOf(String name) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.name == name,
);

/// A new page's screen, asked for alone.
Finder get newPageScreen => find.byWidgetPredicate(
  (widget) => widget is LivePageScreen && widget.alone,
);

/// Whether the field of a new page's screen holds the keys.
bool newPageHasKeys(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(NewPageField),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode
    .hasFocus;

/// Opens P8's ⋮, on its own screen, and lets its sheet rise.
Future<void> openDecisionMenu(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(DecisionScreen),
      matching: find.bySemanticsLabel('More'),
    ),
  );
  await settle(tester);
}

/// Chooses [item] in the sheet that shows, and lets what it opens settle.
Future<void> chooseInSheet(WidgetTester tester, String item) async {
  await tester.tap(find.text(item));
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given Conflict resolution v2 on the phone, with its team of three, three pages, two threads and a decision waiting on you,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneHead.backend(team: 3, doors: PhoneHead.allDoors),
      );

      testWidgets(
        'when its row on Home is long-pressed, '
        "then its sheet holds what its ⋮ holds: New's thread, page and terminal, a line, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, a line, Archive and Delete… (small-r4/p2 A).",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(PhoneHead.drawnAt),
          );

          await tester.longPress(homeRowOf('Conflict resolution v2'));
          await settle(tester);

          expect(
            (sheet: menuInSheet(tester), items: menuOf(tester)),
            (
              sheet: true,
              items:
                  "New: New thread · New page · New terminal, —, Rename, Find in this chat, Start fresh, Agent's terminal, Pause…, —, Archive, Delete…",
            ),
          );
        },
      );

      testWidgets(
        'when its row on Home is long-pressed and Delete… chosen in its sheet, '
        "then it asks to delete Conflict resolution v2, at the screen's centre (A318; L538).",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(PhoneHead.drawnAt),
          );
          await tester.longPress(homeRowOf('Conflict resolution v2'));
          await settle(tester);

          await chooseInSheet(tester, 'Delete…');

          expect(
            inQuestion(find.text('Delete Conflict resolution v2?')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when New page is chosen in its ⋮, "
        "then a new page's screen comes over the chat, its field holding the keys.",
        (tester) async {
          await openTheChat(tester, backend);

          await chooseInChatMenu(tester, 'New page');

          expect(
            (
              screen: newPageScreen.evaluate().length,
              keys: newPageHasKeys(tester),
            ),
            (screen: 1, keys: true),
          );
        },
      );

      testWidgets("when New page is chosen in its ⋮ and then Android's Back, "
          "then the chat shows again, the new page's screen gone.", (
        tester,
      ) async {
        await openTheChat(tester, backend);
        await chooseInChatMenu(tester, 'New page');

        await pressBack(tester);

        expect(
          (
            screen: newPageScreen.evaluate().length,
            chat: find.byType(ChatRow).hitTestable().evaluate().length,
            more: headerMenu.hitTestable().evaluate().length,
          ),
          (screen: 0, chat: 0, more: 1),
        );
      });
    },
  );

  group('Given P8 on its own screen on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    testWidgets('when its ⋮ is tapped, '
        'then its sheet holds History and Copy its id.', (tester) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);

      await openDecisionMenu(tester);

      expect(menuShown(tester), 'History, Copy its id');
    });

    testWidgets('when Copy its id is chosen in its ⋮, '
        'then the clipboard holds shell/p8.', (tester) async {
      final copied = clipboardOf(tester);
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      await openDecisionMenu(tester);

      await chooseInSheet(tester, 'Copy its id');

      expect(copied, ['shell/p8']);
    });

    testWidgets('when History is chosen in its ⋮, '
        'then its history shows on a screen of its own, History over P8.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      await openDecisionMenu(tester);

      await chooseInSheet(tester, 'History');

      final screen = find.byType(DecisionHistoryScreen);
      expect(
        (
          screen: screen.evaluate().length,
          title: find
              .descendant(of: screen, matching: find.text('History'))
              .evaluate()
              .length,
          code: find
              .descendant(of: screen, matching: find.textContaining('P8 · '))
              .evaluate()
              .length,
        ),
        (screen: 1, title: 1, code: 1),
      );
    });

    testWidgets("when History is chosen in its ⋮ and then Android's Back, "
        'then P8 shows on its own screen again, its history gone.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
      await openDecisionMenu(tester);
      await chooseInSheet(tester, 'History');

      await pressBack(tester);

      expect(
        (
          history: find.byType(DecisionHistoryScreen).evaluate().length,
          decision: find.byType(DecisionScreen).hitTestable().evaluate().length,
        ),
        (history: 0, decision: 1),
      );
    });
  });

  group(
    'Given P8 on its own screen on the phone, patched to v2, A now Docked, with Expand, and your note on it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 2),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
          versions: DecisionsPage.p8Versions,
        ),
      );

      testWidgets(
        "when History is chosen in its ⋮ and then v1's Show, "
        'then v1 shows on a screen of its own over the history, read-only: A as it read then, Docked, with Pop out, and no note or field to answer in.',
        (tester) async {
          await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
          await openDecisionMenu(tester);
          await chooseInSheet(tester, 'History');

          await tester.tap(find.bySemanticsLabel('Show v1'));
          await settle(tester);

          final screen = find.byType(DecisionVersionScreen);
          int onIt(Finder finder) =>
              find.descendant(of: screen, matching: finder).evaluate().length;
          expect(
            (
              screen: screen.evaluate().length,
              title: onIt(find.text('v1')),
              then: onIt(find.text('Docked, with Pop out')),
              now: onIt(find.text('Docked, with Expand')),
              note: onIt(
                find.text(
                  'Pop-out or the expand button that we have already added',
                ),
              ),
              field: onIt(find.byType(EditableText)),
              // Out of sight under it.
              history: find
                  .byType(DecisionHistoryScreen, skipOffstage: false)
                  .evaluate()
                  .length,
            ),
            (
              screen: 1,
              title: 1,
              then: 1,
              now: 0,
              note: 0,
              field: 0,
              history: 1,
            ),
          );
        },
      );
    },
  );

  group(
    "Given the artifact live on its own screen on the phone, opened from Design pages' line,",
    () {
      Future<void> openTheArtifact(WidgetTester tester) async {
        await showDesignPages(
          tester,
          siteWeb()..siteTitles[ClaudeArtifact.url] = 'Search flow map',
        );
        await openArtifact(tester);
      }

      testWidgets(
        "when the app bar's ← is tapped, the chat's Pages opened and its row there long-pressed, "
        "then its sheet holds its app bar's ⋯ menu: Back, Reload, Forward, a line, Address…, Copy the address, Open in Chrome, a line, Pin and Close the page.",
        (tester) async {
          await openTheArtifact(tester);

          await tester.tap(liveUp);
          await letPageSettle(tester);
          await tester.tap(pagesButton);
          await letPageSettle(tester);
          await tester.longPress(find.byType(LivePageRow));
          await settle(tester);

          expect(
            menuShown(tester),
            'Back, Reload, Forward, —, Address…, Copy the address, '
            'Open in Chrome, —, Pin: keep it awake when away, Close the page',
          );
        },
      );

      testWidgets(
        "when the app bar's count of open pages is tapped and then its row long-pressed, "
        "then a sheet over them holds its app bar's ⋯ menu: Back, Reload, Forward, a line, Address…, Copy the address, Open in Chrome, a line, Pin and Close the page.",
        (tester) async {
          await openTheArtifact(tester);

          await openOpenPages(tester);
          await tester.longPress(find.byType(LivePageRow));
          await settle(tester);

          expect(
            menuShown(tester),
            'Back, Reload, Forward, —, Address…, Copy the address, '
            'Open in Chrome, —, Pin: keep it awake when away, Close the page',
          );
        },
      );
    },
  );
}
