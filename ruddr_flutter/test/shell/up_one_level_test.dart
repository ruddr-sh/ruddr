import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_history.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_strip.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/terminal.dart';
import 'page_margin_test.dart' show p9Card;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'screen_keys_test.dart' show clickIntoScreen, showScreenWithKeys;

// Escape goes up one level (navigation.md, *‹ goes up one level*; design
// page 14, v9's steps 3 and 5; A79): a decision to where it was opened, the
// chat's decisions it was picked from, or else the chat or the project's
// view, the panel closing (L175), its history to it, the expanded one's
// thread column no level of its own; on a page, a question in the margin to
// its cards, the cards to the page, the page to the chat's pages; at a
// list, it closes the panel, as ✕ does. One press goes one step, the last
// opened first, of what the window shows: the state under a panel given the
// window takes none. A bar's ‹ leaves what it shows from any depth, its tip
// saying where (L115): a decision, its history open or not, for where it was
// opened, and a page, its margin, a thread or a note being written in it,
// for the chat's pages, a note's words kept.

/// Clicks Open decision on P8's card in the chat, and waits out what it
/// moves.
Future<void> openP8FromItsCard(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(DecisionCardView),
      matching: find.text('Open decision'),
    ),
  );
  await letPageSettle(tester);
}

/// Clicks Open page on the decisions page's card in the chat, and waits out
/// what it moves.
Future<void> openThePageFromItsCard(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(Button, 'Open page'));
  await letPageSettle(tester);
}

/// Presses Escape, and waits out what it moves.
Future<void> pressEscape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
}

/// The back arrow in the head of the panel's decision.
Finder get decisionBack => inPanel(find.byType(BackButtonGhost));

/// The back arrow in the head of the panel's decision's history.
Finder get historyBack => find.descendant(
  of: find.byType(DecisionHistory),
  matching: find.byType(BackButtonGhost),
);

/// The chat's decisions, listed in the side panel.
Finder get decisionsList => find.byType(ChatDecisions);

/// The side panel.
Finder get sidePanel => find.byType(SidePanelView);

/// The chat's row whose first line reads [line].
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// The chat the chat area shows.
ChatId? openChatOf(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(openChatIdProvider);

void main() {
  group(
    "Given Design pages holding the decisions page, with P9 waiting on you on it, and P8's card in its thread, P8 waiting on you,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HerdrPages.backend(lines: [DecisionsPage.p8Card]);
      });

      testWidgets(
        "when P8's Open decision is clicked, "
        "then P8's head has a back arrow, its tip saying Back to Design pages.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await openP8FromItsCard(tester);

          expect(
            tester.widget<BackButtonGhost>(decisionBack).label,
            'Back to Design pages',
          );
        },
      );

      testWidgets("when P8's Open decision is clicked and then its back arrow, "
          'then the panel closes, the chat showing.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openP8FromItsCard(tester);

        await tester.tap(decisionBack);
        await letPageSettle(tester);

        expect(sidePanel, findsNothing);
        expect(openChatOf(tester), DecisionsPage.designPages.id);
      });

      testWidgets("when P8's Open decision is clicked and Escape is pressed, "
          'then the panel closes, the chat showing.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openP8FromItsCard(tester);

        await pressEscape(tester);

        expect(sidePanel, findsNothing);
        expect(openChatOf(tester), DecisionsPage.designPages.id);
      });

      testWidgets(
        "when Decisions is clicked, P8 picked from its list and Escape pressed, "
        'then the list fades in as P8 fades out, within the motion limit.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await goThrough(tester, PanelKind.decisions);
          await tester.tap(
            find.descendant(of: decisionsList, matching: find.text('P8')),
          );
          await letPageSettle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(midMotion);
          final coming = opacityOf(tester, decisionsList);
          final going = opacityOf(tester, find.byType(DecisionPane));
          await tester.pump(motionLimit - midMotion);

          expect(coming, inExclusiveRange(0, 1));
          expect(going, inExclusiveRange(0, 1));
          expect(opacityOf(tester, decisionsList), 1);
          expect(find.byType(DecisionPane), findsNothing);
        },
      );

      testWidgets(
        "when P8's Open decision is clicked, its history opens and Escape is pressed, "
        'then P8 shows in its history\'s place.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openP8FromItsCard(tester);
          await clickHistory(tester);

          await pressEscape(tester);

          expect(find.byType(DecisionHistory), findsNothing);
          expect(find.byType(DecisionPane), findsOneWidget);
        },
      );

      testWidgets(
        "when P8's Open decision is clicked, the panel is given the window, P8's thread column opens and Escape is pressed, "
        'then the panel is back to its width, P8 still showing.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openP8FromItsCard(tester);
          await tester.tap(
            find.descendant(
              of: sidePanel,
              matching: find.bySemanticsLabel('Expand'),
            ),
          );
          await letPageSettle(tester);
          await tester.tap(inPanel(find.textContaining('Thread · ')));
          await letPageSettle(tester);

          await pressEscape(tester);

          expect(find.byType(DecisionPane), findsOneWidget);
          expect(decisionsList, findsNothing);
          expect(
            find.descendant(
              of: sidePanel,
              matching: find.bySemanticsLabel('Expand'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Decisions is clicked and Escape is pressed, '
          'then the panel closes.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await goThrough(tester, PanelKind.decisions);

        await pressEscape(tester);

        expect(sidePanel, findsNothing);
      });

      testWidgets('when Pages is clicked and Escape is pressed, '
          'then the panel closes.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await pressEscape(tester);

        expect(sidePanel, findsNothing);
      });

      testWidgets(
        "when P8's Open decision is clicked, its history opens and then its back arrow, "
        'then the panel closes, the history going with it.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openP8FromItsCard(tester);
          await clickHistory(tester);

          await tester.tap(historyBack);
          await letPageSettle(tester);

          expect(sidePanel, findsNothing);
          expect(find.byType(DecisionHistory), findsNothing);
        },
      );

      testWidgets("when P8's Open decision is clicked and its history opens, "
          "then the history's back arrow says Back to Design pages.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openP8FromItsCard(tester);

        await clickHistory(tester);

        expect(
          tester.widget<BackButtonGhost>(historyBack).label,
          'Back to Design pages',
        );
      });

      testWidgets(
        "when the decisions page's Open page is clicked, landing at P9 in the margin, "
        "then the page bar's back arrow says Back to Pages.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await openThePageFromItsCard(tester);

          expect(
            tester.widget<BackButtonGhost>(pageBarBack).label,
            'Back to Pages',
          );
        },
      );

      testWidgets(
        "when the decisions page's Open page is clicked, landing at P9 in the margin, and then the page bar's back arrow, "
        "then the panel lists Design pages' pages in the page's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openThePageFromItsCard(tester);

          await tester.tap(pageBarBack);
          await letPageSettle(tester);

          expect(find.byType(ChatPagesList), findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets(
        "when Where things stand opens at your note n1's thread in the margin, and then the page bar's back arrow, "
        "then the panel lists Design pages' pages in the page's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(
            tester,
            id: HerdrPages.state.id,
            shows: const PageNoteShows('n1'),
          );

          await tester.tap(pageBarBack);
          await letPageSettle(tester);

          expect(find.byType(ChatPagesList), findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets('when the decisions page opens with its threads away, '
          "then the page bar's back arrow says Back to Pages.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await openPageIn(tester, id: PagesPage.id);

        expect(
          tester.widget<BackButtonGhost>(pageBarBack).label,
          'Back to Pages',
        );
      });

      testWidgets(
        'when the decisions page opens with its threads away and Threads is clicked, '
        "then the page bar's back arrow says Back to Pages.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(tester, id: PagesPage.id);

          await tester.tap(threadsButton);
          await letPageSettle(tester);

          expect(
            tester.widget<BackButtonGhost>(pageBarBack).label,
            'Back to Pages',
          );
        },
      );

      testWidgets(
        "when the decisions page opens with its threads away, Threads is clicked and then the page bar's back arrow, "
        "then the panel lists Design pages' pages in the page's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(tester, id: PagesPage.id);
          await tester.tap(threadsButton);
          await letPageSettle(tester);

          await tester.tap(pageBarBack);
          await letPageSettle(tester);

          expect(find.byType(ChatPagesList), findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets(
        "when P9 opens in the margin beside its page given the window, as wide as a full-HD screen's, and the page bar's back arrow is clicked, "
        'then the panel is back to its width, the page still showing.',
        (tester) async {
          await startWithPage(
            tester,
            backend,
            FakePageWeb(),
            frame: FakeFrame(
              sideWidths: const SideWidths(panel: 700, margin: 400),
            ),
            size: const Size(1920, 1080),
          );
          await openPageExpanded(
            tester,
            id: PagesPage.id,
            shows: PageQuestionShows(PagesPage.p9.id),
          );

          await tester.tap(pageBarBack);
          await letPageSettle(tester);

          expect(find.byType(PagePane), findsOneWidget);
          expect(find.byType(ChatPagesList), findsNothing);
          expect(
            find.descendant(
              of: sidePanel,
              matching: find.bySemanticsLabel('Expand'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Where things stand opens as its card would, its threads away, and Escape is pressed, '
        "then the panel lists Design pages' pages in the page's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPageIn(tester, id: HerdrPages.state.id);

          await pressEscape(tester);

          expect(find.byType(ChatPagesList), findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets(
        "when P9 opens from Decisions, in the margin beside its page, and Escape is pressed, "
        "then the margin shows the page's cards in P9's place, the page staying.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await goThrough(tester, PanelKind.decisions);
          await tester.tap(
            find.descendant(of: decisionsList, matching: find.text('P9')),
          );
          await letPageSettle(tester);

          await pressEscape(tester);

          expect(
            inPage(find.bySemanticsLabel('Back to Threads')),
            findsNothing,
          );
          expect(inPage(find.bySemanticsLabel(RegExp(r'^P9\b'))), findsOne);
          expect(theMargin, findsOneWidget);
        },
      );

      testWidgets(
        "when P9 opens from Decisions, in the margin beside its page, and Escape is pressed three times, "
        "then the panel lists Design pages' pages in the page's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await goThrough(tester, PanelKind.decisions);
          await tester.tap(
            find.descendant(of: decisionsList, matching: find.text('P9')),
          );
          await letPageSettle(tester);

          await pressEscape(tester);
          await pressEscape(tester);
          await pressEscape(tester);

          expect(find.byType(ChatPagesList), findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );
    },
  );

  group(
    'Given the decisions page docked beside Design pages, a new note on its rule being written in the margin, Make the label clearer,',
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      Future<void> writeTheNote(WidgetTester tester) async {
        await startWithPage(tester, PagesPage.backend(), web);
        await openPageIn(tester, id: PagesPage.id);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
        await tester.enterText(pageWords, 'Make the label clearer');
        await letPageSettle(tester);
      }

      testWidgets("when the page bar's back arrow is clicked, "
          "then the panel lists Design pages' pages in the page's place.", (
        tester,
      ) async {
        await writeTheNote(tester);

        await tester.tap(pageBarBack);
        await letPageSettle(tester);

        expect(find.byType(ChatPagesList), findsOneWidget);
        expect(find.byType(PagePane), findsNothing);
      });

      testWidgets(
        "when the page bar's back arrow is clicked, the page opens again and its rule is clicked, "
        'then the new note still holds Make the label clearer.',
        (tester) async {
          await writeTheNote(tester);
          await tester.tap(pageBarBack);
          await letPageSettle(tester);

          await openPageIn(tester, id: PagesPage.id);
          web.shown.tell(ruleClicked());
          await letPageSettle(tester);

          expect(
            tester.widget<EditableText>(pageWords).controller.text,
            'Make the label clearer',
          );
        },
      );

      testWidgets(
        "when the page bar's v1 is clicked, out of the note's box, and Escape is pressed, "
        "then the margin goes, the page staying, as the bar's back arrow said.",
        (tester) async {
          await writeTheNote(tester);
          await tester.tap(
            inPage(find.text('v1')),
            kind: PointerDeviceKind.mouse,
          );
          await letPageSettle(tester);

          await pressEscape(tester);

          expect(theMargin, findsNothing);
          expect(find.byType(PagePane), findsOneWidget);
        },
      );

      testWidgets(
        "when the page bar's v1 is clicked, out of the note's box, Escape is pressed and Threads clicked, "
        'then the new note still holds Make the label clearer.',
        (tester) async {
          await writeTheNote(tester);
          await tester.tap(
            inPage(find.text('v1')),
            kind: PointerDeviceKind.mouse,
          );
          await letPageSettle(tester);
          await pressEscape(tester);

          await tester.tap(threadsButton);
          await letPageSettle(tester);

          expect(
            tester.widget<EditableText>(pageWords).controller.text,
            'Make the label clearer',
          );
        },
      );
    },
  );

  group(
    'Given the decisions page docked beside Design pages, as wide as a full-HD screen, P9 among its threads, and a new note on its rule being written in the margin, Make the label clearer,',
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      Future<void> writeTheNote(WidgetTester tester) async {
        await startWithPage(
          tester,
          PagesPage.backend(questions: [PagesPage.p9]),
          web,
          frame: FakeFrame(
            sideWidths: const SideWidths(panel: 700, margin: 400),
          ),
          size: const Size(1920, 1080),
        );
        await openPageIn(tester, id: PagesPage.id);
        web.shown.tell(ruleClicked());
        await letPageSettle(tester);
        await tester.enterText(pageWords, 'Make the label clearer');
        await letPageSettle(tester);
      }

      testWidgets(
        "when P9's card is clicked, its question covering the note, and Escape is pressed, "
        "then the margin shows the page's cards in P9's place.",
        (tester) async {
          await writeTheNote(tester);
          await tester.tap(p9Card);
          await letPageSettle(tester);

          await pressEscape(tester);

          expect(
            inPage(find.bySemanticsLabel('Back to Threads')),
            findsNothing,
          );
          expect(p9Card, findsOneWidget);
        },
      );

      testWidgets(
        "when P9's card is clicked, its question covering the note, and Escape is pressed, "
        'then the new note shows again among the cards, holding Make the label clearer.',
        (tester) async {
          await writeTheNote(tester);
          await tester.tap(p9Card);
          await letPageSettle(tester);

          await pressEscape(tester);

          expect(
            tester.widget<EditableText>(pageWords).controller.text,
            'Make the label clearer',
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' decisions listed in the panel, and the Machine panel open over the status bar, "
    'when Escape is pressed, '
    "then the Machine panel closes, and the panel still lists Design pages' decisions.",
    (tester) async {
      final backend = HerdrPages.backend()..machine = MachinePage.drawn;
      await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
      await goThrough(tester, PanelKind.decisions);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      await pressEscape(tester);

      expect(machinePanel, findsNothing);
      expect(decisionsList, findsOneWidget);
    },
  );

  group(
    "Given Design pages' state at rest, P8 opened in the side panel and then the state under the chat's header,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HerdrPages.backend(
          states: {PagesPage.chat.id: QuietPage.atRest},
        );
      });

      Future<void> openP8AndThenTheState(WidgetTester tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        openDecision(tester, DecisionsPage.p8.id);
        await letPageSettle(tester);
        await openState(tester);
      }

      Future<void> givePanelTheWindow(WidgetTester tester) async {
        await tester.tap(
          find.descendant(
            of: sidePanel,
            matching: find.bySemanticsLabel('Expand'),
          ),
        );
        await letPageSettle(tester);
      }

      testWidgets('when Escape is pressed, '
          'then the state closes, P8 staying.', (tester) async {
        await openP8AndThenTheState(tester);

        await pressEscape(tester);

        expect(find.byType(StatePanel), findsNothing);
        expect(find.byType(DecisionPane), findsOneWidget);
      });

      testWidgets(
        'when the panel is given the window, over the state, and Escape is pressed, '
        'then the panel is back to its width, P8 still showing.',
        (tester) async {
          await openP8AndThenTheState(tester);
          await givePanelTheWindow(tester);

          await pressEscape(tester);

          expect(find.byType(DecisionPane), findsOneWidget);
          expect(decisionsList, findsNothing);
          expect(
            find.descendant(
              of: sidePanel,
              matching: find.bySemanticsLabel('Expand'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the panel is given the window, over the state, and Escape is pressed, '
        'then the state stays open under the panel.',
        (tester) async {
          await openP8AndThenTheState(tester);
          await givePanelTheWindow(tester);

          await pressEscape(tester);

          expect(
            ProviderScope.containerOf(
              tester.element(find.byType(RuddrApp)),
            ).read(openStateProvider),
            PagesPage.chat.id,
          );
        },
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen with its keys taken and the keyboard's focus, and its pages listed in the panel, "
    'when Escape is pressed, '
    'then Esc goes to its agent, and the panel stays.',
    (tester) async {
      final backend = FakeBackend(chats: [FailedState.blocked])
        ..screens[ChatState.retryFix.id] = FailedState.screen;
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showScreenWithKeys(tester, ChatState.retryFix.id);
      ProviderScope.containerOf(
        tester.element(find.byType(RuddrApp)),
      ).read(sidePanelProvider.notifier).listPages(ChatState.retryFix.id);
      await letPageSettle(tester);
      await clickIntoScreen(tester);

      await pressEscape(tester);

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.esc);
      expect(sidePanel, findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' decisions listed in the panel and reduced motion, "
    "when P8 opens from the list and Escape is pressed, "
    "then one frame shows the list in P8's place.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, HerdrPages.backend(), FakePageWeb());
      await goThrough(tester, PanelKind.decisions);
      await tester.tap(
        find.descendant(of: decisionsList, matching: find.text('P8')),
      );
      await letPageSettle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();

      expect(opacityOf(tester, decisionsList), 1);
      expect(find.byType(DecisionPane), findsNothing);
    },
  );

  group(
    'Given Triage showing, and P8 waiting on you in Design pages, its one decision,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = DecisionsPage.backend(
          decisions: [DecisionsPage.p8],
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
          },
        );
      });

      Future<void> show(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await readDecisions(tester);
        await showChat(tester, ChatState.triage.id);
      }

      testWidgets(
        "when P8 is clicked in the card beside Design pages' row and then P8's back arrow, "
        "then the panel closes, Design pages' chat showing.",
        (tester) async {
          await show(tester);
          await restOnRow(tester, 'Design pages');
          await tester.tap(inRowsCard(find.text(DecisionsPage.p8Question)));
          await letPageSettle(tester);

          await tester.tap(decisionBack);
          await letPageSettle(tester);

          expect(sidePanel, findsNothing);
          expect(openChatOf(tester), DecisionsPage.designPages.id);
        },
      );
    },
  );

  testWidgets("Given P8 in the side panel of herdr's Decisions, in Projects, "
      'when Escape is pressed, '
      "then the panel closes, herdr's Decisions showing.", (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);
    await showProject(tester, Projects.herdr.id, page: ProjectPage.decisions);
    openDecision(tester, DecisionsPage.p8.id);
    await letPageSettle(tester);

    await pressEscape(tester);

    expect(sidePanel, findsNothing);
    expect(find.byType(ProjectDecisions), findsOneWidget);
  });
}
