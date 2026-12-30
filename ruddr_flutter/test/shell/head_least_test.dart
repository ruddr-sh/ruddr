import 'package:flutter/rendering.dart' show RenderParagraph, TextSelection;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LiveHead;

import '../support/app.dart' show FakeFrame, FakeInstall, runningBuild;
import '../support/keys.dart' show findTip;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'head_beside_page_test.dart'
    show clickPageTitle, headButton, openBeside, pageTitle, widgetTests;
import 'new_page_test.dart' show drift, testing;
import 'page_bar_test.dart' show menuItems, openAtLeast;

// The panel's head at its least (page-bar/p1 A; web-nav/p2 D; L452): the
// sites fold to their icons, then + and Reload into ⋯, then the page's
// tools in live.md's order, Threads last; the page's title keeps its first
// letter and its ellipsis, and Expand and Close keep their
// targets. Wider, + goes into ⋯ first, then the tools' words fold to their
// icons, before the title's words are cut.

/// Whether the page's title, [title], draws its first letter in the head.
bool drawsFirstLetter(WidgetTester tester, String title) {
  final words = tester.renderObject<RenderParagraph>(
    find.descendant(of: pageTitle, matching: find.text(title)),
  );
  final letter = words.getBoxesForSelection(
    const TextSelection(baseOffset: 0, extentOffset: 1),
  );
  return letter.isNotEmpty && letter.first.right <= words.size.width;
}

/// Where a click reaches the head's [label] button whole inside the head.
({bool inside, int reached}) targetOf(WidgetTester tester, String label) {
  final head = tester.getRect(find.byType(LiveHead));
  final button = tester.getRect(headButton(label));
  return (
    inside: button.left >= head.left && button.right <= head.right,
    reached: headButton(label).hitTestable().evaluate().length,
  );
}

/// Starts on Design pages with its panel at its least, in a desktop window
/// with another build installed, drift, Flutter's testing docs and its
/// widget testing introduction open beside the decisions page.
Future<void> openBesideThreeSites(WidgetTester tester) => openBeside(
  tester,
  [drift, testing, widgetTests],
  expanded: false,
  frame: FakeFrame(sideWidths: const SideWidths(panel: SideWidths.panelLeast)),
  overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
);

void main() {
  group(
    'Given the decisions page at v2, changed since the v1 you saw, in Design pages, its panel at its least, in a desktop window with another build installed,',
    () {
      Future<void> openIt(WidgetTester tester) => openAtLeast(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
          view: PagesPage.v2,
        ),
        FakePageWeb(),
        update: true,
      );

      testWidgets('when it opens docked in the panel, '
          'then its title draws at least its first letter.', (tester) async {
        await openIt(tester);

        expect(drawsFirstLetter(tester, 'Decisions page'), isTrue);
      });

      testWidgets('when it opens docked in the panel and ⋯ is clicked, '
          'then ⋯ holds New page and Threads.', (tester) async {
        await openIt(tester);
        await tester.tap(headButton('More'));
        await letPageSettle(tester);

        expect(menuItems(tester), containsAll(['New page', 'Threads']));
      });

      testWidgets(
        'when it opens docked in the panel, '
        'then Expand and Close the panel stand inside the head, where a click reaches them.',
        (tester) async {
          await openIt(tester);

          expect(
            (
              expand: targetOf(tester, 'Expand'),
              close: targetOf(tester, 'Close the panel'),
            ),
            (
              expand: (inside: true, reached: 1),
              close: (inside: true, reached: 1),
            ),
          );
        },
      );
    },
  );

  group(
    "Given the decisions page docked beside Design pages, drift, Flutter's testing docs and its widget testing introduction open beside it, its panel at its least, in a desktop window with another build installed,",
    () {
      testWidgets("when the page's title is clicked, "
          'then its title draws at least its first letter.', (tester) async {
        await openBesideThreeSites(tester);

        await clickPageTitle(tester);

        expect(drawsFirstLetter(tester, 'Decisions page'), isTrue);
      });

      testWidgets("when the page's title is clicked and ⋯ is clicked, "
          'then ⋯ holds New page and Threads.', (tester) async {
        await openBesideThreeSites(tester);

        await clickPageTitle(tester);
        await tester.tap(headButton('More'));
        await letPageSettle(tester);

        expect(menuItems(tester), containsAll(['New page', 'Threads']));
      });

      testWidgets(
        "when the page's title is clicked, "
        'then Expand and Close the panel stand inside the head, where a click reaches them.',
        (tester) async {
          await openBesideThreeSites(tester);

          await clickPageTitle(tester);

          expect(
            (
              expand: targetOf(tester, 'Expand'),
              close: targetOf(tester, 'Close the panel'),
            ),
            (
              expand: (inside: true, reached: 1),
              close: (inside: true, reached: 1),
            ),
          );
        },
      );
    },
  );

  group(
    'Given the decisions page in Design pages, its title too long to stand whole beside its tools in a panel 40 points wider than it is drawn at the least, in a full-HD window,',
    () {
      Future<void> openDocked(WidgetTester tester) async {
        await startWithPage(
          tester,
          PagesPage.backend(),
          FakePageWeb(),
          frame: FakeFrame(
            sideWidths: const SideWidths(panel: SideWidths.drawnPanel + 40),
          ),
          size: wideWindow,
        );
        await openPageIn(tester);
      }

      testWidgets('when it opens docked in the panel and ⋯ is clicked, '
          'then New page is in ⋯ and not in the head.', (tester) async {
        await openDocked(tester);
        await tester.tap(headButton('More'));
        await letPageSettle(tester);

        expect(
          (
            inMore: menuItems(tester).contains('New page'),
            inHead: headButton('New page').evaluate().length,
          ),
          (inMore: true, inHead: 0),
        );
      });

      testWidgets(
        'when it opens docked in the panel, '
        "then Note stands in the head as its icon, with its tip, its word folded (web-nav/p2 D), and Threads beside it, where a click reaches each.",
        (tester) async {
          await openDocked(tester);

          expect(
            (
              note: inLiveHead(findTip('Note')).hitTestable().evaluate().length,
              threads: inLiveHead(
                threadsButton,
              ).hitTestable().evaluate().length,
            ),
            (note: 1, threads: 1),
          );
        },
      );
    },
  );
}
