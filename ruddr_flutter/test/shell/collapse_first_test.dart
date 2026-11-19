import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart' show FakeFrame;
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'up_one_level_test.dart'
    show decisionBack, decisionsList, openP8FromItsCard, pressEscape, sidePanel;

// A panel given the window comes back to its width first (shell.md,
// *Expand the panel*; L167; the owner, 2026-11-19: "When on expanded mode
// (like expanding a page), the back button should first return to
// non-expanded mode"): expanded, a ‹ or Esc that would take away what it
// shows first collapses it, keeping what it shows, as Collapse does; the
// next goes up a level. A step inside what it shows stays expanded.

/// The panel's Expand, or its Collapse once it has the window.
Finder panelButton(String label) =>
    find.descendant(of: sidePanel, matching: find.bySemanticsLabel(label));

/// Clicks the panel's [label], Expand or Collapse, and waits out what it
/// moves.
Future<void> clickPanelButton(WidgetTester tester, String label) async {
  await tester.tap(panelButton(label));
  await letPageSettle(tester);
}

/// Whether the panel has the window: it offers Collapse, not Expand.
({int collapse, int expand}) panelButtons() => (
  collapse: panelButton('Collapse').evaluate().length,
  expand: panelButton('Expand').evaluate().length,
);

/// At its width, as it offers Expand.
const atItsWidth = (collapse: 0, expand: 1);

/// How wide the panel is midway through what [act] starts.
Future<double> widthMidway(
  WidgetTester tester,
  Future<void> Function() act,
) async {
  await act();
  await tester.pump();
  await tester.pump(midMotion);
  final width = tester.getSize(sidePanel).width;
  await letPageSettle(tester);
  return width;
}

void main() {
  group(
    'Given Design pages holding the decisions page, the page open in the side panel, given the window,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HerdrPages.backend();
      });

      Future<void> openThePageExpanded(WidgetTester tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPageIn(tester);
        await clickPanelButton(tester, 'Expand');
      }

      testWidgets("when the page bar's ‹ is clicked, "
          'then the panel is back to its width, the page still showing.', (
        tester,
      ) async {
        await openThePageExpanded(tester);

        await tester.tap(pageBarBack);
        await letPageSettle(tester);

        expect(
          (
            panel: panelButtons(),
            page: find.byType(PagePane).evaluate().length,
            pages: find.byType(ChatPagesList).evaluate().length,
          ),
          (panel: atItsWidth, page: 1, pages: 0),
        );
      });

      testWidgets("when the page bar's ‹ is clicked twice, "
          "then the panel lists Design pages' pages, at its width.", (
        tester,
      ) async {
        await openThePageExpanded(tester);

        await tester.tap(pageBarBack);
        await letPageSettle(tester);
        await tester.tap(pageBarBack);
        await letPageSettle(tester);

        expect(
          (
            panel: panelButtons(),
            page: find.byType(PagePane).evaluate().length,
            pages: find.byType(ChatPagesList).evaluate().length,
          ),
          (panel: atItsWidth, page: 0, pages: 1),
        );
      });

      testWidgets('when Escape is pressed, '
          'then the panel is back to its width, the page still showing.', (
        tester,
      ) async {
        await openThePageExpanded(tester);

        await pressEscape(tester);

        expect(
          (
            panel: panelButtons(),
            page: find.byType(PagePane).evaluate().length,
            pages: find.byType(ChatPagesList).evaluate().length,
          ),
          (panel: atItsWidth, page: 1, pages: 0),
        );
      });

      testWidgets('when Escape is pressed twice, '
          "then the panel lists Design pages' pages, at its width.", (
        tester,
      ) async {
        await openThePageExpanded(tester);

        await pressEscape(tester);
        await pressEscape(tester);

        expect(
          (
            panel: panelButtons(),
            page: find.byType(PagePane).evaluate().length,
            pages: find.byType(ChatPagesList).evaluate().length,
          ),
          (panel: atItsWidth, page: 0, pages: 1),
        );
      });

      testWidgets("when the page bar's ‹ is clicked, "
          'then the panel narrows as Collapse narrows it.', (tester) async {
        await openThePageExpanded(tester);
        final byCollapse = await widthMidway(
          tester,
          () => tester.tap(panelButton('Collapse')),
        );
        await clickPanelButton(tester, 'Expand');

        final byBack = await widthMidway(tester, () => tester.tap(pageBarBack));

        expect(
          (
            moving: byBack > tester.getSize(sidePanel).width,
            asCollapse: (byBack - byCollapse).abs() < 1,
          ),
          (moving: true, asCollapse: true),
        );
      });
    },
  );

  group(
    "Given Design pages with P8's card in its thread, P8 open in the side panel from it, given the window,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HerdrPages.backend(lines: [DecisionsPage.p8Card]);
      });

      Future<void> openP8Expanded(WidgetTester tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openP8FromItsCard(tester);
        await clickPanelButton(tester, 'Expand');
      }

      testWidgets("when P8's ‹ is clicked, "
          'then the panel is back to its width, P8 still showing.', (
        tester,
      ) async {
        await openP8Expanded(tester);

        await tester.tap(decisionBack);
        await letPageSettle(tester);

        expect(
          (
            panel: panelButtons(),
            decision: find.byType(DecisionPane).evaluate().length,
            decisions: decisionsList.evaluate().length,
          ),
          (panel: atItsWidth, decision: 1, decisions: 0),
        );
      });

      testWidgets("when P8's ‹ is clicked twice, "
          "then the panel lists Design pages' decisions, at its width.", (
        tester,
      ) async {
        await openP8Expanded(tester);

        await tester.tap(decisionBack);
        await letPageSettle(tester);
        await tester.tap(decisionBack);
        await letPageSettle(tester);

        expect(
          (
            panel: panelButtons(),
            decision: find.byType(DecisionPane).evaluate().length,
            decisions: decisionsList.evaluate().length,
          ),
          (panel: atItsWidth, decision: 0, decisions: 1),
        );
      });

      testWidgets('when Escape is pressed, '
          'then the panel is back to its width, P8 still showing.', (
        tester,
      ) async {
        await openP8Expanded(tester);

        await pressEscape(tester);

        expect(
          (
            panel: panelButtons(),
            decision: find.byType(DecisionPane).evaluate().length,
            decisions: decisionsList.evaluate().length,
          ),
          (panel: atItsWidth, decision: 1, decisions: 0),
        );
      });
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, given the window as wide as a full-HD screen, P9 open in the margin beside it, '
    'when Escape is pressed, '
    'then P9 goes back among the margin\'s cards, the panel still given the window.',
    (tester) async {
      await startWithPage(
        tester,
        HerdrPages.backend(),
        FakePageWeb(),
        frame: FakeFrame(sideWidths: const SideWidths(panel: 700, margin: 400)),
        size: const Size(1920, 1080),
      );
      await openPageExpanded(
        tester,
        id: PagesPage.id,
        shows: PageQuestionShows(PagesPage.p9.id),
      );

      await pressEscape(tester);

      expect(
        (
          panel: panelButtons(),
          page: find.byType(PagePane).evaluate().length,
          shows: ProviderScope.containerOf(
            tester.element(find.byType(RuddrApp)),
          ).read(sidePanelProvider).pageShows,
        ),
        (panel: (collapse: 1, expand: 0), page: 1, shows: const PageList()),
      );
    },
  );
}
