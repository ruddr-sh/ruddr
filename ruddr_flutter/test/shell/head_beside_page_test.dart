import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:hooks_riverpod/hooks_riverpod.dart' show ProviderScope;
import 'package:ruddr_flutter/src/shell/bar_panel.dart' show PanelBack;
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show ChatPagesList;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/app.dart' show FakeFrame, FakeInstall, runningBuild;
import '../support/buttons.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'new_page_test.dart'
    show drift, googleDrift, livePagesOf, newPageField, pressCtrlT, testing;
import 'reopen_view_test.dart' show clickReopen;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

// The panel's head beside the page (live.md, *Round 2: the head beside the
// page*; design page 50 v8, web-nav/p1 A and p2 D): the page of Ruddr's
// keeps its bar, its title whole at the head's left, and its chat's sites
// stand beside it as tabs, the globe + after the last. What's on screen
// brings its tools to the head's end, ⤢ and ✕ always. The panel's ‹ starts
// the head (L370): with the page on screen, ‹ Pages; with a site on screen,
// the site's, which walks its history alone. While a site is open, the
// page's title carries its own ×, shown while the pointer rests on it,
// which closes the page and leaves the sites. With no site open, the head
// is the page's bar: ‹ Pages, its title, and no line. A new site
// opens a tab right after the one on screen, its field widening over the
// sites as they fold to their icons, its ring ink and its caret at its
// start. In a narrow panel, the sites fold to their icons first.

/// drift's page on transactions, where drift's own links go.
final driftTransactions = Uri.parse(
  'https://drift.simonbinder.eu/docs/transactions/',
);

/// Flutter's widget testing cookbook, a third site.
final widgetTests = Uri.parse(
  'https://docs.flutter.dev/cookbook/testing/widget/introduction',
);

/// Eight pages of example.com's, `/site-0` to `/site-7`, more than a docked
/// head's strip holds.
final eightSites = [
  for (var at = 0; at < 8; at++) Uri.parse('https://example.com/site-$at'),
];

/// Clicks "N more" at the head's strip's end, and waits out what it opens.
Future<void> openMoreTabs(WidgetTester tester) async {
  await tester.tap(inLiveHead(find.textContaining(RegExp(r'^\d+ more$'))));
  await letPageSettle(tester);
}

/// Starts on Design pages, in [frame] when given, with any [overrides],
/// opens the decisions page beside it, given the window when [expanded],
/// then [sites] from its chat's links, titled as the sites tell their
/// titles, or as [titles] has them, the last on screen.
Future<FakePageWeb> openBeside(
  WidgetTester tester,
  List<Uri> sites, {
  bool expanded = true,
  WindowFrame? frame,
  Map<Uri, String> titles = const {},
  List<Override> overrides = const [],
}) async {
  final web = siteWeb()
    ..siteTitles.addAll({
      drift: 'drift',
      testing: 'Testing Flutter apps',
      widgetTests: 'An introduction to widget testing',
      ...titles,
    });
  await startWithPage(
    tester,
    PagesPage.backend(),
    web,
    frame: frame,
    overrides: overrides,
  );
  if (expanded) {
    await openPageExpanded(tester);
  } else {
    await openPageIn(tester);
  }
  for (final site in sites) {
    await openLink(tester, site);
  }
  return web;
}

/// The head's icon button that says [label].
Finder headButton(String label) => inLiveHead(
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// The page's title in the head.
Finder get pageTitle => inLiveHead(find.byType(PageHeadTitle));

/// The tab of the site titled [title].
Finder siteTab(String title) => inLiveHead(find.bySemanticsLabel(title));

/// What stands in the panel's head, left to right, by what each is: the
/// page's ‹, wherever it goes, the site's ←, the page's title, the line,
/// each site's tab by its title, +, the page's Threads and Note, the site's
/// Reload and ⋯, then Collapse or Expand and ✕.
List<String> headParts(WidgetTester tester) {
  final parts = {
    '‹': inLiveHead(
      find.byWidgetPredicate(
        (widget) => widget is PanelBack && widget.label.startsWith('Back to '),
      ),
    ),
    '←': headButton('Back'),
    'page': pageTitle,
    '|': inLiveHead(find.byType(PageSitesLine)),
    'drift': siteTab('drift'),
    'testing': siteTab('Testing Flutter apps'),
    'widgets': siteTab('An introduction to widget testing'),
    '+': headButton('New page'),
    'Threads': inLiveHead(
      find.byWidgetPredicate(
        (widget) =>
            (widget is Tip && widget.tip == 'Threads') ||
            (widget is Text && widget.data == 'Threads'),
      ),
    ),
    'Note': inLiveHead(find.text('Note')),
    'Reload': headButton('Reload'),
    '⋯': headButton('More'),
    'Collapse': headButton('Collapse'),
    'Expand': headButton('Expand'),
    '✕': headButton('Close the panel'),
  };
  // Each that stands, as often as it does.
  final standing = [
    for (final MapEntry(key: name, value: finder) in parts.entries)
      for (var at = 0; at < finder.evaluate().length; at++)
        (name: name, left: tester.getRect(finder.at(at)).left),
  ]..sort((a, b) => a.left.compareTo(b.left));
  return [for (final part in standing) part.name];
}

/// The panel's back arrow ([PanelBack]) in the head that says [label].
Finder headButtonPiece(String label) => inLiveHead(
  find.byWidgetPredicate(
    (widget) => widget is PanelBack && widget.label == label,
  ),
);

/// Whether the head's ← has somewhere to go.
bool backIsOn(WidgetTester tester) =>
    tester.widget<IconButtonGhost>(headButton('Back')).onPressed != null;

/// The site on screen in the panel, by its address; null for none.
Uri? siteOnScreen(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(SidePanelView)),
).read(sidePanelProvider).webShown;

/// Clicks the page's title, which shows the page while a site does.
Future<void> clickPageTitle(WidgetTester tester) async {
  await tester.tap(pageTitle);
  await letPageSettle(tester);
}

/// Rests the pointer on the page's title.
Future<void> restOnPageTitle(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: tester.getCenter(pageTitle));
  await tester.pump();
}

/// The × of the page's title.
Finder get pageClose => find.descendant(
  of: pageTitle,
  matching: find.bySemanticsLabel(PageHeadTitle.closeLabel),
);

/// Whether the page's title shows its ×.
bool pageCloseShows(WidgetTester tester) => tester
    .widget<Visibility>(
      find.ancestor(of: pageClose, matching: find.byType(Visibility)).first,
    )
    .visible;

/// Rests the pointer on the page's title, clicks its ×, and waits out what
/// that moves.
Future<void> closeThePage(WidgetTester tester) async {
  await restOnPageTitle(tester);
  await tester.tap(pageClose);
  await letPageSettle(tester);
}

/// The button in [part] that closes a page: the ✕ of a site's tab, or the
/// × of the page's title.
Finder closeIn(Finder part) => find.descendant(
  of: part,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost && widget.label == PageHeadTitle.closeLabel,
  ),
);

/// The ✕ of the tab of the site titled [title].
Finder tabClose(String title) => closeIn(siteTab(title));

/// Rests the mouse on [from], then moves it onto [onto], and gives how far
/// [onto]'s hover ground has come in halfway through the motion's time, and
/// once it has ended.
Future<({double half, double whole})> moveOntoGhost(
  WidgetTester tester,
  Finder from,
  Finder onto,
) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: tester.getCenter(from));
  await tester.pump();
  await tester.pump(motionLimit);
  await mouse.moveTo(tester.getCenter(onto));
  await tester.pump();
  await tester.pump(midMotion);
  final half = ghostGroundOf(tester, onto);
  await tester.pump(motionLimit);
  return (half: half, whole: ghostGroundOf(tester, onto));
}

/// Types [typed] in the new site's field and presses Enter.
Future<void> typeAndGo(WidgetTester tester, String typed) async {
  await tester.enterText(newPageField, typed);
  await tester.pump();
  await tester.testTextInput.receiveAction(TextInputAction.go);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group('Given the decisions page given the window beside Design pages,', () {
    testWidgets(
      'when no site is open, '
      "then the head is the page's bar: ‹ Pages, its title, + after it, Threads, Note, Collapse and ✕, with no line (L370).",
      (tester) async {
        await openBeside(tester, const []);

        expect(headParts(tester), [
          '‹',
          'page',
          '+',
          'Threads',
          'Note',
          'Collapse',
          '✕',
        ]);
      },
    );

    testWidgets(
      "when drift and Flutter's testing docs open from its chat's links, "
      "then the head reads the site's ←, the page's title, the line, both sites, +, Reload, ⋯, Collapse and ✕.",
      (tester) async {
        await openBeside(tester, [drift, testing]);

        expect(headParts(tester), [
          '←',
          'page',
          '|',
          'drift',
          'testing',
          '+',
          'Reload',
          '⋯',
          'Collapse',
          '✕',
        ]);
      },
    );

    testWidgets(
      "when drift and Flutter's testing docs open from its chat's links, "
      "then the site's ← is the panel's ‹, the one the page's Back to Design pages is (L370).",
      (tester) async {
        await openBeside(tester, [drift, testing]);

        expect(headButtonPiece('Back'), findsOneWidget);
      },
    );

    testWidgets(
      "when drift and Flutter's testing docs open from its chat's links, "
      "then the testing docs show, the page's title staying at the head's left.",
      (tester) async {
        await openBeside(tester, [drift, testing]);

        expect(
          (site: siteOnScreen(tester), page: pageTitle.evaluate().length),
          (site: testing, page: 1),
        );
      },
    );
  });

  group(
    "Given the decisions page given the window, drift and Flutter's testing docs open beside it,",
    () {
      testWidgets(
        "when the page's title is clicked, "
        "then the head reads ‹ Pages, the page's title, the line, both sites, +, Threads, Note, Collapse and ✕ (L370).",
        (tester) async {
          await openBeside(tester, [drift, testing]);

          await clickPageTitle(tester);

          expect(headParts(tester), [
            '‹',
            'page',
            '|',
            'drift',
            'testing',
            '+',
            'Threads',
            'Note',
            'Collapse',
            '✕',
          ]);
        },
      );

      testWidgets(
        "when the page's title is clicked, "
        "then the head's one ‹ goes back to the chat, the site's ← gone from it, and the page shows in the site's place (L370).",
        (tester) async {
          await openBeside(tester, [drift, testing]);

          await clickPageTitle(tester);

          expect(
            (
              toChat:
                  tester
                      .widget<PanelBack>(
                        headButtonPiece('Back to Design pages'),
                      )
                      .onPressed !=
                  null,
              site: headButton('Back').evaluate().length,
              shown: siteOnScreen(tester),
            ),
            (toChat: true, site: 0, shown: null),
          );
        },
      );

      testWidgets('when nothing rests on the page\'s title, '
          'then its × is hidden.', (tester) async {
        await openBeside(tester, [drift, testing]);

        expect(pageCloseShows(tester), isFalse);
      });

      testWidgets("when the pointer rests on the page's title, "
          'then its × shows.', (tester) async {
        await openBeside(tester, [drift, testing]);

        await restOnPageTitle(tester);

        expect(pageCloseShows(tester), isTrue);
      });

      testWidgets(
        "when the page's × is clicked, "
        "then the head reads the site's ←, both sites, +, Reload, ⋯, Collapse and ✕, with no title and no line.",
        (tester) async {
          await openBeside(tester, [drift, testing]);

          await closeThePage(tester);

          expect(headParts(tester), [
            '←',
            'drift',
            'testing',
            '+',
            'Reload',
            '⋯',
            'Collapse',
            '✕',
          ]);
        },
      );

      testWidgets("when the page's × is clicked, "
          'then both sites stay open, the testing docs on screen.', (
        tester,
      ) async {
        await openBeside(tester, [drift, testing]);

        await closeThePage(tester);

        expect(
          {'sites': livePagesOf(tester), 'site': siteOnScreen(tester)},
          {
            'sites': [drift, testing],
            'site': testing,
          },
        );
      });

      testWidgets(
        "when the pointer rests on the page's title and moves onto its ×, "
        "then the ×'s ground fades in.",
        (tester) async {
          await openBeside(tester, [drift, testing]);

          final ground = await moveOntoGhost(
            tester,
            pageTitle,
            closeIn(pageTitle),
          );

          expect(
            (fading: ground.half > 0 && ground.half < 1, whole: ground.whole),
            (fading: true, whole: 1.0),
          );
        },
      );

      testWidgets(
        "when the pointer rests on the testing docs' tab and moves onto its ✕, "
        "then the ✕'s ground fades in.",
        (tester) async {
          await openBeside(tester, [drift, testing]);

          final ground = await moveOntoGhost(
            tester,
            siteTab('Testing Flutter apps'),
            tabClose('Testing Flutter apps'),
          );

          expect(
            (fading: ground.half > 0 && ground.half < 1, whole: ground.whole),
            (fading: true, whole: 1.0),
          );
        },
      );

      testWidgets(
        "when the pointer rests on the testing docs' tab and its ✕ is clicked, "
        'then the testing docs close, drift staying open.',
        (tester) async {
          await openBeside(tester, [drift, testing]);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(
            location: tester.getCenter(siteTab('Testing Flutter apps')),
          );
          await tester.pump();

          await tester.tap(tabClose('Testing Flutter apps'));
          await letPageSettle(tester);

          expect(livePagesOf(tester), [drift]);
        },
      );

      testWidgets("when the page's title is clicked, and then its ×, "
          'then the testing docs show in its place, both sites staying open.', (
        tester,
      ) async {
        await openBeside(tester, [drift, testing]);
        await clickPageTitle(tester);

        await closeThePage(tester);

        expect(
          {
            'sites': livePagesOf(tester),
            'site': siteOnScreen(tester),
            'page': pageTitle.evaluate().length,
          },
          {
            'sites': [drift, testing],
            'site': testing,
            'page': 0,
          },
        );
      });

      testWidgets(
        "when the page's title is clicked, Ctrl+T pressed, drift typed and Enter pressed, "
        "then drift's search opens right after the page, the first of the sites, the page staying at the head's left.",
        (tester) async {
          await openBeside(tester, [drift, testing]);
          await clickPageTitle(tester);

          await pressCtrlT(tester);
          await tester.pump();
          await typeAndGo(tester, 'drift');

          expect(
            {'sites': livePagesOf(tester), 'page': pageTitle.evaluate().length},
            {
              'sites': [googleDrift, drift, testing],
              'page': 1,
            },
          );
        },
      );

      testWidgets('when Ctrl+T is pressed and then Escape, '
          "then both sites' tabs stand with their words again.", (
        tester,
      ) async {
        await openBeside(tester, [drift, testing]);
        await pressCtrlT(tester);
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          [
            inLiveHead(find.text('drift')).evaluate().length,
            inLiveHead(find.text('Testing Flutter apps')).evaluate().length,
          ],
          [1, 1],
        );
      });

      testWidgets(
        "when drift's tab is clicked, Ctrl+T pressed, drift typed and Enter pressed, "
        "then drift's search opens right after drift, on screen.",
        (tester) async {
          await openBeside(tester, [drift, testing]);
          await tester.tap(siteTab('drift'));
          await letPageSettle(tester);

          await pressCtrlT(tester);
          await tester.pump();
          await typeAndGo(tester, 'drift');

          expect(
            {'sites': livePagesOf(tester), 'site': siteOnScreen(tester)},
            {
              'sites': [drift, googleDrift, testing],
              'site': googleDrift,
            },
          );
        },
      );
    },
  );

  group(
    "Given the decisions page given the window, drift open beside it, drift's own link gone on to its page on transactions,",
    () {
      late FakePageWeb web;

      Future<void> goOnInDrift(WidgetTester tester) async {
        web = await openBeside(tester, [drift]);
        web.shownSite.go(driftTransactions);
        await letPageSettle(tester);
      }

      testWidgets("when the site's ← is clicked, "
          "then drift shows again, the page's title staying beside it.", (
        tester,
      ) async {
        await goOnInDrift(tester);

        await tester.tap(headButton('Back'));
        await letPageSettle(tester);

        expect(
          (site: siteOnScreen(tester), page: pageTitle.evaluate().length),
          (site: drift, page: 1),
        );
      });

      testWidgets(
        "when the site's ← is clicked twice, "
        "then the ← is dimmed at drift, which stays on screen beside the page's title, Pages not showing.",
        (tester) async {
          await goOnInDrift(tester);

          await tester.tap(headButton('Back'));
          await letPageSettle(tester);
          await tester.tap(headButton('Back'));
          await letPageSettle(tester);

          expect(
            (
              back: backIsOn(tester),
              site: siteOnScreen(tester),
              page: pageTitle.evaluate().length,
              pages: find.byType(ChatPagesList).evaluate().length,
            ),
            (back: false, site: drift, page: 1, pages: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, its panel as wide as it opens, '
    "when drift, Flutter's testing docs and its widget testing cookbook open from its chat's links, "
    "then the sites stand as their icons alone, + gone into ⋯, the page's title whole.",
    (tester) async {
      await openBeside(tester, [drift, testing, widgetTests], expanded: false);

      // Its title's own words: its file after them gives way first
      // (page-bar/p1 A).
      final title = find.descendant(
        of: pageTitle,
        matching: find.text('Decisions page'),
      );
      expect(
        {
          'words': [
            for (final words in [
              'drift',
              'Testing Flutter apps',
              'An introduction to widget testing',
            ])
              inLiveHead(find.text(words)).evaluate().length,
          ],
          'tabs': [
            siteTab('drift'),
            siteTab('Testing Flutter apps'),
            siteTab('An introduction to widget testing'),
          ].map((tab) => tab.evaluate().length).toList(),
          'adds': headButton('New page').evaluate().length,
          'titleCut': tester
              .renderObjectList<RenderParagraph>(title)
              .any((paragraph) => paragraph.didExceedMaxLines),
        },
        {
          'words': [0, 0, 0],
          'tabs': [1, 1, 1],
          'adds': 0,
          'titleCut': false,
        },
      );
    },
  );

  group(
    "Given the decisions page given the window, drift and Flutter's testing docs open beside it, in the dark theme,",
    () {
      Future<void> askForASite(WidgetTester tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openBeside(tester, [drift, testing]);
        await pressCtrlT(tester);
        await letPageSettle(tester);
      }

      testWidgets(
        'when Ctrl+T is pressed, '
        "then the new site's field is ringed in ink, white on dark, not the accent.",
        (tester) async {
          await askForASite(tester);

          final ring = tester
              .widgetList<Container>(
                find.ancestor(
                  of: newPageField,
                  matching: find.byType(Container),
                ),
              )
              .firstWhere((each) => each.foregroundDecoration != null);
          final palette = paletteOf(tester, newPageField);
          expect(
            ((ring.foregroundDecoration! as BoxDecoration).border! as Border)
                .top
                .color,
            palette.ink,
          );
        },
      );

      testWidgets('when Ctrl+T is pressed, '
          "then the caret stands at the field's start.", (tester) async {
        await askForASite(tester);

        final field = tester.widget<EditableText>(newPageField);
        final editable = tester
            .state<EditableTextState>(newPageField)
            .renderEditable;
        // Where the caret stands, by the selection the field has.
        final caret = editable.localToGlobal(
          editable.getLocalRectForCaret(field.controller.selection.base).center,
        );
        expect(
          (
            focused: field.focusNode.hasFocus,
            at: field.controller.selection,
            inItsStartHalf: caret.dx < tester.getRect(newPageField).center.dx,
          ),
          (
            focused: true,
            at: const TextSelection.collapsed(offset: 0),
            inItsStartHalf: true,
          ),
        );
      });
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, its panel as wide as it opens, '
    "when drift, Flutter's testing docs and its widget testing cookbook open from its chat's links and the head's ⋯ is clicked, "
    'then its menu holds New page, which + gave it.',
    (tester) async {
      await openBeside(tester, [drift, testing, widgetTests], expanded: false);

      await tester.tap(headButton('More'));
      await letPageSettle(tester);

      expect(
        find.byWidgetPredicate(
          (widget) => widget is MenuItem && widget.label == 'New page',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages, drift, Flutter's testing docs and its widget testing cookbook open beside it, "
    "when the page's title is clicked, "
    "then + goes into the ⋯ that stands to take it, before the page's title is cut (page-bar/p1 A; L452).",
    (tester) async {
      await openBeside(tester, [drift, testing, widgetTests], expanded: false);

      await clickPageTitle(tester);

      expect(
        {
          'adds': headButton('New page').evaluate().length,
          'more': headButton('More').evaluate().length,
        },
        {'adds': 0, 'more': 1},
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, its panel at its least, in a desktop window with another build installed, '
    "when drift opens from its chat's links, "
    "then the page's title keeps its × whole inside it, nothing in the head overflowing.",
    (tester) async {
      await openBeside(
        tester,
        const [],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      await openLink(tester, drift);
      final error = tester.takeException()?.toString();

      final title = tester.getRect(pageTitle);
      final close = tester.getRect(pageClose);
      expect(
        (
          error: error,
          inside: close.left >= title.left && close.right <= title.right,
        ),
        (error: null, inside: true),
      );
    },
  );

  testWidgets(
    'Given Design pages, its panel at its least, in a desktop window with another build installed, '
    'when the decisions page opens in its panel, no site open, '
    "then Expand stands whole inside the panel's head.",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(),
        siteWeb(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      await openPageIn(tester);

      final head = tester.getRect(find.byType(LiveHead));
      final expand = tester.getRect(headButton('Expand'));
      expect(
        (left: expand.left >= head.left, right: expand.right <= head.right),
        (left: true, right: true),
      );
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages, drift and Flutter's testing docs open beside it, "
    "when the page's × is clicked, the chat's Pages door clicked and the page's row in its Pages, "
    "then the page's title stands at the head's left again, before both sites, the page on screen.",
    (tester) async {
      await openBeside(tester, [drift, testing], expanded: false);
      await closeThePage(tester);
      await openPages(tester);

      await tester.tap(
        find.descendant(
          of: pagesList,
          matching: find.textContaining('Decisions page'),
        ),
      );
      await letPageSettle(tester);

      expect(
        {
          'head': headParts(tester).take(5).toList(),
          'site': siteOnScreen(tester),
        },
        {
          'head': ['‹', 'page', '|', 'drift', 'testing'],
          'site': null,
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' Pages docked beside it, "
    'when the decisions page is picked from it, '
    "then the page's title fades into the panel's head within the motion limit, in part halfway.",
    (tester) async {
      await startWithPage(tester, PagesPage.backend(), siteWeb());
      await openPages(tester);

      await tester.tap(
        find.descendant(
          of: pagesList,
          matching: find.textContaining('Decisions page'),
        ),
      );
      await tester.pump();
      await tester.pump(midMotion);
      final midway = opacityOf(tester, pageTitle);
      await tester.pump(motionLimit - midMotion);

      expect(
        (midway: midway > 0 && midway < 1, whole: opacityOf(tester, pageTitle)),
        (midway: true, whole: 1.0),
      );
    },
  );

  testWidgets(
    "Given the decisions page given the window, drift and Flutter's testing docs open beside it, the page on screen, "
    'when Ctrl+T is pressed, '
    "then the sites' tabs narrow to their icons over the motion, and stand so within its limit.",
    (tester) async {
      await openBeside(tester, [drift, testing]);
      await clickPageTitle(tester);
      final before = tester.getSize(siteTab('drift')).width;

      await pressCtrlT(tester);
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getSize(siteTab('drift')).width;
      await tester.pump(motionLimit - midMotion);
      final atLimit = tester.getSize(siteTab('drift')).width;
      await letPageSettle(tester);
      final folded = tester.getSize(siteTab('drift')).width;

      expect(
        (
          narrowing: midway < before && midway > folded,
          atLimit: atLimit == folded,
          icon: inLiveHead(find.text('drift')).evaluate().length,
        ),
        (narrowing: true, atLimit: true, icon: 0),
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, drift on screen beside it, in a desktop window with another build installed, '
    'when Reopen is clicked and the app it starts comes up, '
    "then drift is on screen beside the page's title, from its address.",
    (tester) async {
      final install = FakeInstall(build: 'b2');
      final kept = KeptLivePages();
      await openBeside(
        tester,
        [drift],
        expanded: false,
        frame: FakeFrame(),
        overrides: [
          ...runningBuild('b1', install: install),
          ...kept.keeps,
        ],
      );
      final reopened = siteWeb();

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: PagesPage.backend(),
        frame: FakeFrame(),
        web: reopened,
        overrides: kept.startsWith,
      );

      expect(
        {
          'title': pageTitle.evaluate().length,
          'site': siteOnScreen(tester),
          'loads': reopened.sites.map((site) => site.loads).toList(),
        },
        {
          'title': 1,
          'site': drift,
          'loads': [
            [drift],
          ],
        },
      );
    },
  );

  group(
    'Given the decisions page docked beside Design pages, example.com/site-0 to site-7 open beside it, titled by their paths, the page on screen,',
    () {
      testWidgets('when "N more" is clicked and its last row, /site-7, picked, '
          "then /site-7 is on screen beside the page's title.", (tester) async {
        await openBeside(
          tester,
          eightSites,
          expanded: false,
          titles: {for (final site in eightSites) site: site.path},
        );
        await clickPageTitle(tester);

        await openMoreTabs(tester);
        await tester.tap(find.widgetWithText(LivePageRow, '/site-7'));
        await letPageSettle(tester);

        expect(
          {'title': pageTitle.evaluate().length, 'site': siteOnScreen(tester)},
          {'title': 1, 'site': eightSites.last},
        );
      });

      testWidgets(
        "when the chat's Pages door is clicked, the page opened again, "
        'and /site-7 closed from its row under "N more", '
        'then no tab of /site-7 stands in the head.',
        (tester) async {
          await openBeside(
            tester,
            eightSites,
            expanded: false,
            titles: {for (final site in eightSites) site: site.path},
          );
          await clickPageTitle(tester);
          await tester.tap(pagesButton);
          await letPageSettle(tester);
          await openPageIn(tester);

          await openMoreTabs(tester);
          final row = find.widgetWithText(LivePageRow, '/site-7');
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          // The pointer moves onto the row, as a row's rest begins only
          // with a move over it (L431).
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(tester.getCenter(row));
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: row,
              matching: find.bySemanticsLabel('Close the page'),
            ),
          );
          await letPageSettle(tester);

          expect(siteTab('/site-7'), findsNothing);
        },
      );
    },
  );
}
