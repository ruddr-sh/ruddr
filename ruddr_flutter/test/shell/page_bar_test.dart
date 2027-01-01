import 'dart:ui' show Rect;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show Text;
import 'package:ruddr_flutter/src/model/page.dart'
    show AgentPage, AgentPageView, PageNotes;
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneAppBar;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show AskAgentButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show PageBar, PageEditsBar, PageHeadButtons, PageHeadTitle, PageModeTabs;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart'
    show LiveHead, LivePageRow;
import 'package:ruddr_flutter/src/widgets/buttons.dart'
    show Button, IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/head_link.dart' show HeadLink;
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show MenuItem, MenuPanel;

import '../support/app.dart'
    show FakeFrame, FakeInstall, pumpApp, readDecisions, runningBuild;
import '../support/buttons.dart' show groundUnder, paletteOf;
import '../support/decision_panel.dart' show wordsIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart'
    show openReviewExpanded, startWithReview, theReview;
import '../support/semantics.dart';
import '../support/pull_asks.dart' show HarborAsk, askSheet;
import '../support/state_strip.dart' show restMouseOn;
import 'icon_tips_test.dart' show keyBeside;
import 'head_beside_page_test.dart'
    show
        clickPageTitle,
        headButton,
        openBeside,
        pageClose,
        pageTitle,
        siteOnScreen,
        siteTab,
        widgetTests;
import 'new_page_test.dart' show drift, testing;
import 'page_holder_test.dart' show barWords;
import 'page_title_test.dart' show markdownBackend, openOnPhone, phoneBarWords;
import '../support/keys.dart' show findTip, pressKey;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

// A page's bar names it once (pages.md, *A page's bar names it once*;
// page-bar/p1 A, design page 61): its title and its version, the chat that
// holds it and its file in its title's tip. A file of the project, HTML or
// Markdown, keeps its path after its title; one in Ruddr's own
// `.ruddr/pages/` shows no file. A narrow panel cuts the title at its end,
// and the version always shows, at the panel's least too. The phone's bar
// names no chat, and no file of Ruddr's own, its path giving way before its
// version; a desktop's window in the phone's layout still shows the title's
// tip. At the panel's least, the page's tools stand as their icons, then
// its actions fold into ⋯, Note first, then Send notes, then Seen, then
// Threads, ‹ Pages, the version and Expand whole (live.md, the narrow
// panel; L370). A review's bar
// gives its name, then its head and commits given the
// window, its chat in its title's tip (review.md, *Its head*).

/// Starts on Design pages on [backend], its pages on [web], its panel at
/// its least, in a window with build b2 installed over b1 while [update],
/// and opens the decisions page docked in it.
Future<void> openAtLeast(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  required bool update,
}) async {
  await startWithPage(
    tester,
    backend,
    web,
    frame: FakeFrame(
      sideWidths: const SideWidths(panel: SideWidths.panelLeast),
    ),
    overrides: update
        ? runningBuild('b1', install: FakeInstall(build: 'b2'))
        : const [],
  );
  await openPageIn(tester);
}

/// The page's tools the head shows, as their icons say them by their tips,
/// in their order: those a click reaches.
List<String> toolsShown(WidgetTester tester) {
  final tools = find.descendant(
    of: find.byType(LiveHead),
    matching: find.byType(PageHeadButtons),
  );
  final tips = find
      .descendant(of: tools, matching: find.byType(Tip))
      .hitTestable();
  final shown = [
    for (final element in tips.evaluate())
      (
        at: tester.getCenter(find.byWidget(element.widget)).dx,
        tip: (element.widget as Tip).tip ?? '',
      ),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return [
    for (final each in shown)
      each.tip.startsWith('Notes go together') ? 'Notes go together' : each.tip,
  ];
}

/// The items of the open ⋯ menu, by their names, in their order.
List<String> menuItems(WidgetTester tester) => [
  for (final item in tester.widgetList<MenuItem>(
    find.descendant(
      of: find.byType(MenuPanel),
      matching: find.byType(MenuItem),
    ),
  ))
    item.label,
];

/// The item of the head's ⋯ menu saying [label].
Finder inMenu(String label) =>
    find.descendant(of: find.byType(MenuPanel), matching: find.text(label));

/// What the panel's head holds that a click can't reach whole, by what
/// each says: the page's title, each site's tab of drift's, Flutter's
/// testing page's and its widget testing introduction's, "N more", a Markdown
/// page's switch, what it says of your changes, each button and each
/// icon button, past the head's edges, under another, or where a click at
/// its middle reaches something else. One inside another, as the title's
/// ×, is the other's.
List<String> cutInHead(WidgetTester tester) {
  final head = tester.getRect(find.byType(LiveHead));
  Iterable<({String name, Finder finder})> each(String name, Finder finder) => [
    for (var at = 0; at < finder.evaluate().length; at++)
      (name: name, finder: finder.at(at)),
  ];
  final standing = [
    ...each('title', pageTitle),
    ...each('drift', siteTab('drift')),
    ...each('testing', siteTab('Testing Flutter apps')),
    ...each('widgets', siteTab('An introduction to widget testing')),
    ...each('N more', inLiveHead(find.textContaining(RegExp(r'^\d+ more$')))),
    ...each('switch', inLiveHead(find.byType(PageModeTabs))),
    ...each(
      'changes',
      find.descendant(
        of: inLiveHead(find.byType(PageEditsBar)),
        matching: find.byType(HeadLink),
      ),
    ),
    for (final button in tester.widgetList<Button>(
      inLiveHead(find.byType(Button)),
    ))
      ...each(button.label, inLiveHead(find.byWidget(button))),
    for (final button in tester.widgetList<IconButtonGhost>(
      inLiveHead(find.byType(IconButtonGhost)),
    ))
      ...each(button.label, inLiveHead(find.byWidget(button))),
  ];
  final rects = [for (final part in standing) tester.getRect(part.finder)];
  bool holds(Rect outer, Rect inner) =>
      outer != inner &&
      outer.inflate(0.01).contains(inner.topLeft) &&
      outer.inflate(0.01).contains(inner.bottomRight);
  return [
    for (var at = 0; at < standing.length; at++)
      if (!rects.any((other) => holds(other, rects[at])))
        if (!holds(head.inflate(0.02), rects[at]) ||
            standing[at].finder.hitTestable().evaluate().isEmpty ||
            [
              for (var other = 0; other < standing.length; other++)
                if (other != at && !holds(rects[at], rects[other]))
                  rects[at].intersect(rects[other]),
            ].any((both) => both.width > 0.01 && both.height > 0.01))
          standing[at].name,
  ];
}

/// The sites the open ⋯ lists, one row each, by their addresses, in order.
List<Uri> siteRowsInMenu(WidgetTester tester) => [
  for (final row in tester.widgetList<LivePageRow>(
    find.descendant(
      of: find.byType(MenuPanel),
      matching: find.byType(LivePageRow),
    ),
  ))
    row.page.url,
];

/// The notes' switch, by its tip, whichever way your notes go.
final notesSwitch = find.byWidgetPredicate(
  (widget) => widget is Tip && (widget.tip ?? '').startsWith('Notes go'),
);

void main() {
  readsSemantics();

  group(
    "Given the page .ruddr/pages/how-a-decision-opens.md, a Markdown page in Ruddr's own folder headed How a decision opens, in Design pages on the desktop,",
    () {
      const file = '.ruddr/pages/how-a-decision-opens.md';
      const heading = 'How a decision opens';

      testWidgets(
        'when it opens given the window, '
        'then its bar names it How a decision opens, then v1, and nothing else.',
        (tester) async {
          await startWithPage(
            tester,
            markdownBackend(file: file, drawn: '$file.html', heading: heading),
            FakePageWeb(),
          );

          await openPageExpanded(tester);

          expect(barWords(tester), [heading, 'v1']);
        },
      );

      testWidgets(
        'when it opens given the window and the mouse rests on its title, '
        'then its tip says In Design pages · .ruddr/pages/how-a-decision-opens.md.',
        (tester) async {
          await startWithPage(
            tester,
            markdownBackend(file: file, drawn: '$file.html', heading: heading),
            FakePageWeb(),
          );

          await openPageExpanded(tester);
          await restMouseOn(tester, inPageBar(find.text(heading)));

          expect(find.text('In Design pages · $file'), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given the page .ruddr/scratch/notes.md, a Markdown page headed Notes outside .ruddr/pages/, in Design pages on the desktop, '
    'when it opens given the window, '
    'then its bar names it Notes, then notes.md in .ruddr/scratch, then v1.',
    (tester) async {
      const file = '.ruddr/scratch/notes.md';
      await startWithPage(
        tester,
        markdownBackend(file: file, drawn: '$file.html', heading: 'Notes'),
        FakePageWeb(),
      );

      await openPageExpanded(tester);

      expect(barWords(tester), ['Notes', 'notes.md', '.ruddr/scratch', 'v1']);
    },
  );

  testWidgets(
    'Given the page design/state/round3.html, an HTML file of the project titled Round 3, in Design pages on the desktop, '
    'when it opens docked in the panel, '
    'then its bar names it Round 3, then round3.html, its folder gone first, then v1 (A767).',
    (tester) async {
      const file = 'design/state/round3.html';
      await startWithPage(
        tester,
        PagesPage.backend(
          row: AgentPage(
            id: PagesPage.id,
            project: PagesPage.page.project,
            topic: 'round3',
            chat: PagesPage.chat.id,
            file: file,
            title: 'Round 3',
            latestVersion: 1,
          ),
          view: const AgentPageView(page: PagesPage.id, version: 1, file: file),
        ),
        FakePageWeb(),
      );

      await openPageIn(tester);

      expect(barWords(tester), ['Round 3', 'round3.html', 'v1']);
    },
  );

  testWidgets(
    'Given the page .ruddr/pages/how-a-decision-opens.md, headed How a decision opens, what its card says in the thread, and where its questions go, in Design pages, its panel as wide as it opens, on the desktop, '
    'when it opens docked in the panel, '
    'then its title is cut at its end, and v1 stands whole after it, inside its bar.',
    (tester) async {
      const file = '.ruddr/pages/how-a-decision-opens.md';
      const heading =
          'How a decision opens, what its card says in the thread, and where its questions go';
      await startWithPage(
        tester,
        markdownBackend(file: file, drawn: '$file.html', heading: heading),
        FakePageWeb(),
      );

      await openPageIn(tester);

      final title = inPageBar(find.text(heading));
      final version = tester.getRect(inPageBar(find.text('v1')));
      expect(
        (
          cut: tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
          after: version.left >= tester.getRect(title).right,
          inside:
              version.right <=
              tester.getRect(inPageBar(find.byType(PageHeadTitle))).right,
        ),
        (cut: true, after: true, inside: true),
      );
    },
  );

  group(
    'Given the decisions page at v2, changed since the v1 you saw, in Design pages, its panel at its least, in a desktop window with another build installed,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
          view: PagesPage.v2,
        );
        web = FakePageWeb();
      });

      testWidgets(
        'when it opens docked in the panel, '
        "then v2 stands whole inside the title's part of the head, and Expand whole inside the head.",
        (tester) async {
          await openAtLeast(tester, backend, web, update: true);

          final title = tester.getRect(inPageBar(find.byType(PageHeadTitle)));
          final version = inPageBar(find.text('v2'));
          final head = tester.getRect(find.byType(LiveHead));
          final expand = tester.getRect(headButton('Expand'));
          expect(
            (
              inside: tester.getRect(version).right <= title.right,
              cut: tester
                  .renderObject<RenderParagraph>(version)
                  .didExceedMaxLines,
              expand: expand.left >= head.left && expand.right <= head.right,
            ),
            (inside: true, cut: false, expand: true),
          );
        },
      );

      testWidgets(
        'when it opens docked in the panel, '
        "then ‹ stands whole at the head's start, before the page's title (L370).",
        (tester) async {
          await openAtLeast(tester, backend, web, update: true);

          final head = tester.getRect(find.byType(LiveHead));
          final back = tester.getRect(headButton('Back to Design pages'));
          expect(
            (
              inside: back.left >= head.left,
              before:
                  back.right <=
                  tester.getRect(inPageBar(find.byType(PageHeadTitle))).left,
            ),
            (inside: true, before: true),
          );
        },
      );

      testWidgets(
        'when it opens docked in the panel and ⋯ is clicked, '
        "then the tools are ⋯ alone inside the head, which holds New page, Seen, the notes' switch, Threads and Note, + going into it before the page's title is cut (page-bar/p1 A; L452).",
        (tester) async {
          await openAtLeast(tester, backend, web, update: true);

          await tester.tap(headButton('More'));
          await letPageSettle(tester);

          final head = tester.getRect(find.byType(LiveHead));
          expect(
            (
              tools: toolsShown(tester).join(' / '),
              inside: tester.getRect(headButton('More')).right <= head.right,
              menu: menuItems(tester).join(' / '),
            ),
            (
              tools: 'More',
              inside: true,
              menu: 'New page / Seen / Notes go together / Threads / Note',
            ),
          );
        },
      );

      testWidgets(
        'when it opens docked in the panel and Note is picked from ⋯, '
        'then the page turns to note mode.',
        (tester) async {
          await openAtLeast(tester, backend, web, update: true);

          await tester.tap(headButton('More'));
          await letPageSettle(tester);
          await tester.tap(inMenu('Note'));
          await letPageSettle(tester);

          expect(web.shown.notings.last, isTrue);
        },
      );

      testWidgets(
        'when it opens docked in the panel and Seen is picked from ⋯, '
        'then the server is told you saw v2.',
        (tester) async {
          await openAtLeast(tester, backend, web, update: true);

          await tester.tap(headButton('More'));
          await letPageSettle(tester);
          await tester.tap(inMenu('Seen'));
          await letPageSettle(tester);

          expect(backend.pagesSeen, contains((PagesPage.id, 2)));
        },
      );

      testWidgets(
        'when it opens docked in the panel and Seen is picked from ⋯, '
        'then the server is told it had drawn up to n3 (S830).',
        (tester) async {
          await openAtLeast(tester, backend, web, update: true);
          backend.readsUpTo.clear();

          await tester.tap(headButton('More'));
          await letPageSettle(tester);
          await tester.tap(inMenu('Seen'));
          await letPageSettle(tester);

          expect(backend.readsUpTo, contains((PagesPage.id, 3)));
        },
      );

      testWidgets(
        "when it opens docked in the panel and the notes' switch is picked from ⋯, "
        "then the server is told the page's notes go together.",
        (tester) async {
          await openAtLeast(tester, backend, web, update: true);

          await tester.tap(headButton('More'));
          await letPageSettle(tester);
          await tester.tap(inMenu('Notes go together'));
          await letPageSettle(tester);

          expect(
            backend.pageNotesSet,
            contains((PagesPage.id, PageNotes.together)),
          );
        },
      );
    },
  );

  group(
    'Given the decisions page at v12, changed since the v11 you saw, P9 waiting on you, and your note on it waiting to go with the others, in Design pages, its panel at its least, in a desktop window with another build installed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(
            latestVersion: 12,
            seenVersion: 11,
            notes: PageNotes.together,
          ),
          view: AgentPageView(
            page: PagesPage.id,
            version: 12,
            file: PagesPage.file,
            thread: [PagesPage.note],
          ),
          questions: [PagesPage.p9],
        ),
      );

      testWidgets(
        'when it opens docked in the panel and ⋯ is clicked, '
        "then ⋯ stands alone among the tools, holding New page, Seen, the notes' switch, Send notes, Threads and Note (page-bar/p1 A; L452).",
        (tester) async {
          await openAtLeast(tester, backend, FakePageWeb(), update: true);

          await tester.tap(headButton('More'));
          await letPageSettle(tester);

          expect(
            (
              tools: toolsShown(tester).join(' / '),
              menu: menuItems(tester).join(' / '),
            ),
            (
              tools: 'More',
              menu:
                  'New page / Seen / Notes go together / Send notes / Threads / Note',
            ),
          );
        },
      );

      testWidgets('when it opens docked in the panel and ⋯ is clicked, '
          'then Ctrl+Enter stands beside its Send notes.', (tester) async {
        await openAtLeast(tester, backend, FakePageWeb(), update: true);

        await tester.tap(headButton('More'));
        await letPageSettle(tester);

        expect(keyBeside(tester, 'Send notes'), 'Ctrl+Enter');
      });

      testWidgets(
        'when it opens docked in the panel and ⋯ is clicked, '
        "then its Send notes stands on the accent's gold, its words in the ink drawn on it.",
        (tester) async {
          await openAtLeast(tester, backend, FakePageWeb(), update: true);

          await tester.tap(headButton('More'));
          await letPageSettle(tester);

          final palette = paletteOf(tester, inMenu('Send notes'));
          expect(
            (
              ground: groundUnder(tester, inMenu('Send notes')),
              words: tester.widget<Text>(inMenu('Send notes')).style?.color,
            ),
            (ground: palette.accent, words: palette.onAccent),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page at v2, changed since the v1 you saw, no notes of yours waiting to go, docked in Design pages with drift open beside it, its panel 78 points wider than its least, in a desktop window with another build installed, '
    "when the page's title is clicked, "
    "then the tools are Threads, as its icon, and ⋯, + going into ⋯ before the page's title is cut (page-bar/p1 A; L452).",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
          view: PagesPage.v2,
        ),
        siteWeb(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast + 78),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await openPageIn(tester);
      await openLink(tester, drift);

      await clickPageTitle(tester);

      expect(toolsShown(tester).join(' / '), 'Threads / More');
    },
  );

  testWidgets(
    'Given the decisions page at v123, changed since the v122 you saw, P9 waiting on you, docked in Design pages with drift open beside it, its panel at its least, in a desktop window with another build installed, '
    "when the page's title is clicked, "
    'then ⋯ stands inside the head, where a click reaches it.',
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 123, seenVersion: 122),
          view: AgentPageView(
            page: PagesPage.id,
            version: 123,
            file: PagesPage.file,
            thread: const [],
          ),
          questions: [PagesPage.p9],
        ),
        siteWeb(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );
      await openPageIn(tester);
      await openLink(tester, drift);

      await clickPageTitle(tester);

      final head = tester.getRect(find.byType(LiveHead));
      final more = inLiveHead(
        find.descendant(
          of: find.byType(PageHeadButtons),
          matching: findTip('More'),
        ),
      );
      expect(
        (
          inside: tester.getRect(more).right <= head.right,
          reached: more.hitTestable().evaluate().length,
        ),
        (inside: true, reached: 1),
      );
    },
  );

  testWidgets(
    'Given the decisions page at v2, changed since the v1 you saw, in Design pages, its panel 90 points wider than its least, '
    'when it opens docked in the panel, '
    "then the tools are Seen, the notes' switch and Threads, as their icons with their tips, then ⋯, + going into ⋯ before them (page-bar/p1 A; L452).",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 1),
          view: PagesPage.v2,
        ),
        FakePageWeb(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast + 90),
        ),
      );

      await openPageIn(tester);

      expect(toolsShown(tester), [
        'Seen',
        'Notes go at once',
        'Threads',
        'More',
      ]);
    },
  );

  testWidgets(
    'Given the decisions page at v1 docked beside Design pages, its panel at its least, in a desktop window with another build installed, '
    "when drift opens from its chat's links, "
    "then v1 stands whole inside the title's part of the head, before its ×.",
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

      final version = find.descendant(of: pageTitle, matching: find.text('v1'));
      expect(
        (
          before:
              tester.getRect(version).right <= tester.getRect(pageClose).left,
          cut: tester.renderObject<RenderParagraph>(version).didExceedMaxLines,
        ),
        (before: true, cut: false),
      );
    },
  );

  testWidgets(
    "Given the page .ruddr/pages/how-a-decision-opens.md, a Markdown page in Ruddr's own folder headed How a decision opens, its card in Design pages on the phone, "
    'when it opens from its card, '
    'then its app bar names it How a decision opens, over v1, and nothing else.',
    (tester) async {
      const file = '.ruddr/pages/how-a-decision-opens.md';
      const heading = 'How a decision opens';
      await startPhoneWithPage(
        tester,
        markdownBackend(file: file, drawn: '$file.html', heading: heading),
        FakePageWeb(),
      );

      await openOnPhone(tester);

      expect(phoneBarWords(tester), [heading, 'v1']);
    },
  );

  testWidgets(
    'Given the threads page, docs/features/a-page-about-how-the-new-decisions-open-in-a-thread/threads.md, a Markdown file of the project headed Threads, its card in Design pages on the phone, '
    'when it opens from its card, '
    'then v1 stands whole under its title, after its path, which is cut.',
    (tester) async {
      const file =
          'docs/features/a-page-about-how-the-new-decisions-open-in-a-thread/threads.md';
      await startPhoneWithPage(
        tester,
        markdownBackend(file: file, drawn: '$file.html', heading: 'Threads'),
        FakePageWeb(),
      );

      await openOnPhone(tester);

      final bar = inPage(find.byType(PhoneAppBar));
      final path = find.descendant(of: bar, matching: find.text(file));
      final version = find.descendant(of: bar, matching: find.text('v1'));
      expect(
        (
          pathCut: tester.renderObject<RenderParagraph>(path).didExceedMaxLines,
          after: tester.getRect(version).left >= tester.getRect(path).right,
          cut: tester.renderObject<RenderParagraph>(version).didExceedMaxLines,
          inside: tester.getRect(version).right <= tester.getRect(bar).right,
        ),
        (pathCut: true, after: true, cut: false, inside: true),
      );
    },
  );

  testWidgets(
    "Given the page .ruddr/pages/how-a-decision-opens.md, a Markdown page in Ruddr's own folder headed How a decision opens, its card in Design pages, in a desktop window as small as a phone, "
    'when it opens from its card and the mouse rests on its title, '
    'then its tip says In Design pages · .ruddr/pages/how-a-decision-opens.md.',
    (tester) async {
      const file = '.ruddr/pages/how-a-decision-opens.md';
      const heading = 'How a decision opens';
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: markdownBackend(
          file: file,
          drawn: '$file.html',
          heading: heading,
        ),
        onPhone: false,
        overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
      );
      await readDecisions(tester);

      await openOnPhone(tester);
      await restMouseOn(tester, inPage(find.text(heading)));

      expect(find.text('In Design pages · $file'), findsOneWidget);
    },
  );

  group(
    "Given the review titled Model picker, of Design pages' work, at c2c2c2c after its 2 commits, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(chat: PagesPage.chat.id),
          review: ReviewPage.reviewOf(
            title: 'Model picker',
            commits: [ReviewPage.firstCommit, ReviewPage.secondCommit],
          ),
        ),
      );

      testWidgets(
        'when it opens given the window, '
        'then its bar names it Model picker, then c2c2c2c · 2 commits, and no chat.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          final words = wordsIn(tester, find.byType(PageBar));
          expect(
            (
              named: words.take(2).join(' / '),
              chat: words.any((each) => each.contains('Design pages')),
            ),
            (named: 'Model picker / c2c2c2c · 2 commits', chat: false),
          );
        },
      );

      testWidgets(
        'when it opens given the window and the mouse rests on its title, '
        'then its tip says In Design pages.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);
          await restMouseOn(
            tester,
            find.descendant(
              of: find.byType(PageBar),
              matching: find.text('Model picker'),
            ),
          );

          expect(find.text('In Design pages'), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page in Design pages, no site open, its panel at its least, '
    'when it opens docked in the panel, '
    "then + goes into ⋯, out of the head, before the page's title is cut, nothing in the head cut (L361; page-bar/p1 A; L452).",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(),
        siteWeb(),
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );

      await openPageIn(tester);

      expect([
        for (final _ in headButton('New page').hitTestable().evaluate()) '+',
        ...cutInHead(tester),
      ], <String>[]);
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages with drift open from its links, its panel at its least, '
    "when the page's title is clicked, "
    "then + goes into ⋯, out of the head, before the page's title is cut, nothing in the head cut (L361; page-bar/p1 A; L452).",
    (tester) async {
      await openBeside(
        tester,
        [drift],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );

      await clickPageTitle(tester);

      expect([
        for (final _ in headButton('New page').hitTestable().evaluate()) '+',
        ...cutInHead(tester),
      ], <String>[]);
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift, Flutter's testing page and its widget testing introduction open from its links, its panel at its least, "
    "when the page's title is clicked, "
    'then nothing in the head is cut (L361).',
    (tester) async {
      await openBeside(
        tester,
        [drift, testing, widgetTests],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
      );

      await clickPageTitle(tester);

      expect(cutInHead(tester), isEmpty);
    },
  );

  testWidgets(
    "Given the decisions page docked beside Design pages with drift, Flutter's testing page and its widget testing introduction open from its links, its panel at its least, in a desktop window with another build installed, "
    "when the page's title is clicked and then ⋯, "
    'then ⋯ holds New page first, then a row for each site, in their order (L361).',
    (tester) async {
      await openBeside(
        tester,
        [drift, testing, widgetTests],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      await clickPageTitle(tester);
      await tester.tap(headButton('More'));
      await letPageSettle(tester);

      expect(
        [menuItems(tester).first, ...siteRowsInMenu(tester)],
        ['New page', drift, testing, widgetTests],
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages with drift open from its links, its panel at its least, in a desktop window with another build installed, '
    "when the page's title is clicked, "
    'then nothing in the head is cut (L361).',
    (tester) async {
      await openBeside(
        tester,
        [drift],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      await clickPageTitle(tester);

      expect(cutInHead(tester), isEmpty);
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages with drift open from its links, its panel at its least, in a desktop window with another build installed, '
    "when the page's title is clicked, "
    "then the title's part stands where a click reaches it, v1 whole in it, its words cut to their least (page-bar/p1 A; L361).",
    (tester) async {
      await openBeside(
        tester,
        [drift],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      await clickPageTitle(tester);

      final version = find.descendant(of: pageTitle, matching: find.text('v1'));
      expect(
        (
          reached: pageTitle.hitTestable().evaluate().length,
          inside:
              tester.getRect(version).right <= tester.getRect(pageTitle).right,
          cut: tester.renderObject<RenderParagraph>(version).didExceedMaxLines,
        ),
        (reached: 1, inside: true, cut: false),
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages with drift open from its links, its panel at its least, in a desktop window with another build installed, '
    "when the page's title is clicked, then ⋯, then drift's row in it, "
    'then drift is on screen (L361).',
    (tester) async {
      await openBeside(
        tester,
        [drift],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      await clickPageTitle(tester);
      await tester.tap(headButton('More'));
      await letPageSettle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(MenuPanel),
          matching: find.byType(LivePageRow),
        ),
      );
      await letPageSettle(tester);

      expect(siteOnScreen(tester), drift);
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, its panel at its least, in a desktop window with another build installed, '
    "when drift opens from the page's links, "
    'then nothing in the head is cut (L361).',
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

      expect(cutInHead(tester), isEmpty);
    },
  );

  testWidgets(
    "Given drift open from the decisions page's links beside Design pages and on screen, its panel at its least, in a desktop window with another build installed, "
    'when ⋯ is clicked, '
    "then it holds drift's row (L361).",
    (tester) async {
      await openBeside(
        tester,
        [drift],
        expanded: false,
        frame: FakeFrame(
          sideWidths: const SideWidths(panel: SideWidths.panelLeast),
        ),
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      await tester.tap(headButton('More'));
      await letPageSettle(tester);

      expect(siteRowsInMenu(tester), [drift]);
    },
  );
  testWidgets(
    "Given PR #5602's review no chat holds, with none of GitHub's threads on its lines, your note on them waiting to go, docked in Design pages, "
    'when Ctrl+Enter is pressed, '
    "then Ask an agent's sheet opens under Ask an agent in Send notes' place, as a click on it does (A392's answer).",
    (tester) async {
      final backend = HarborAsk.backend(
        thread: [HarborAsk.note],
        review: HarborAsk.reviewWithNoThreads,
      )..agentPages = [HarborAsk.row];
      await startWithReview(tester, backend);
      await openPageIn(tester, id: HarborAsk.page);

      await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);
      await letPageSettle(tester);

      final button = find.descendant(
        of: theReview,
        matching: find.byType(AskAgentButton),
      );
      expect(
        (
          sheet: askSheet.evaluate().length,
          under:
              tester.getTopLeft(askSheet).dy >= tester.getBottomLeft(button).dy,
        ),
        (sheet: 1, under: true),
      );
    },
  );
}
