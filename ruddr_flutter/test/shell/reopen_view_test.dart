import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/bar_panel.dart' show PanelBack;
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart' show startViewOf;
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/trail.dart' show PlaceKind;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/semantics.dart';
import '../support/side_lines.dart' show drawnWideIn, sidePanel;
import 'page_margin_test.dart'
    show endsBeside, lineOf, n1Card, n1Rule, onScreen, twoNotesBackend, webWith;
import 'reopen_test.dart' show reopen;

// Reopen hands the window it starts the view as it stands (A54): the side
// panel and what it shows, the page in it at its state and as far down,
// its list over it or not, and the card focused in its margin, for the new
// window to open to, as near as it stands.

/// Clicks Reopen, and gives what it started the installed app with.
Future<List<String>> clickReopen(
  WidgetTester tester,
  FakeInstall install,
) async {
  await tester.tap(reopen);
  await tester.pump();
  return install.starts.single;
}

/// The pages the server lists but [page].
void closePage(FakeBackend backend, PageId page) => backend.agentPages = [
  for (final each in backend.agentPages)
    if (each.id != page) each,
];

void main() {
  readsSemantics();

  group(
    "Given the decisions page docked beside Design pages, P9's thread over it, the page gone on to its Try it state, 340 px down, in a desktop window with another build installed,",
    () {
      late FakeBackend backend;
      late FakeInstall install;
      late FakePageWeb web;

      setUp(() {
        backend = KestrelPages.backend();
        install = FakeInstall(build: 'b2');
        web = FakePageWeb();
      });

      /// Opens the decisions page docked, at P9, and has it go on to its Try
      /// it state, 340 px down.
      Future<void> standAtTryIt(WidgetTester tester) async {
        await startWithPage(
          tester,
          backend,
          web,
          frame: FakeFrame(),
          overrides: runningBuild('b1', install: install),
        );
        await openPageIn(tester, shows: PageQuestionShows(PagesPage.p9.id));
        web.shown
          ..y = 340
          ..tell(const PageAt(address: '#d-tryit', name: 'Try it'));
        await letPageSettle(tester);
      }

      group('when Reopen is clicked and the app it starts comes up,', () {
        late FakePageWeb reopened;

        setUp(() {
          reopened = FakePageWeb();
        });

        Future<void> reopenIt(WidgetTester tester) async {
          await standAtTryIt(tester);
          final args = await clickReopen(tester, install);
          await startReopened(
            tester,
            args,
            backend: backend,
            frame: FakeFrame(),
            web: reopened,
          );
        }

        testWidgets(
          "then its panel holds the decisions page, docked, P9's thread over it.",
          (tester) async {
            await reopenIt(tester);

            final pane = tester.widget<PagePane>(find.byType(PagePane));
            expect(
              (pane.page, pane.expanded, pane.shows),
              (PagesPage.id, false, PageQuestionShows(PagesPage.p9.id)),
            );
            expect(inPage(find.text(PagesPage.p9Question)), findsOneWidget);
          },
        );

        testWidgets('then its page loads at its Try it state.', (tester) async {
          await reopenIt(tester);

          expect(reopened.shown.loads, [
            Uri.parse('http://page.test/p1/v2/${PagesPage.file}#d-tryit'),
          ]);
        });

        testWidgets('then its page stands 340 px down, as it stood.', (
          tester,
        ) async {
          await reopenIt(tester);

          expect(reopened.shown.scrolledTo, [340]);
          expect(reopened.shown.wentTo, isEmpty);
        });
      });
    },
  );

  testWidgets(
    'Given the decisions page given the window, its threads beside it, in a desktop window with another build installed, '
    'when Reopen is clicked and the app it starts comes up, '
    'then its margin stands beside the page, given the window.',
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openPageExpanded(tester);
      await openThreads(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(tester.widget<PagePane>(find.byType(PagePane)).expanded, isTrue);
      expect(
        inMargin(find.bySemanticsLabel('Back to the page')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, its threads beside it in its margin, in a full-HD window, with another build installed, '
    'when Reopen is clicked and the app it starts comes up, '
    'then the panel stands docked, as wide as it was, the margin beside the page.',
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
        size: wideWindow,
      );
      await openPageIn(tester);
      await openThreads(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(tester.widget<PagePane>(find.byType(PagePane)).expanded, isFalse);
      // The docked width comes back as its share of the window, to a pixel.
      expect(
        tester.getSize(find.byType(SidePanelView)).width,
        moreOrLessEquals(
          drawnWideIn(wideWindow.width / Shell.zoom),
          epsilon: 1,
        ),
      );
      expect(
        inMargin(find.bySemanticsLabel('Back to the page')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the decisions page given the window, your two open notes on it, n4 the newer, n1's card focused in its margin, in a desktop window with another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    "then n1's card shows whole, its agent's reply in it, focused, a line going from it to its element.",
    (tester) async {
      final backend = twoNotesBackend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        webWith(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openPageExpanded(tester);
      await openThreads(tester);
      await tester.tap(n1Card);
      await letPageSettle(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: webWith(),
      );

      expect(
        find.descendant(
          of: n1Card,
          matching: find.text(PagesPage.reply.words!, findRichText: true),
        ),
        findsOneWidget,
      );
      expect(lineOf(tester)?.end, endsBeside(onScreen(tester, n1Rule)));
    },
  );

  testWidgets(
    'Given P8 given the window beside Design pages, in a desktop window with another build installed, '
    'when Reopen is clicked and the app it starts comes up, '
    'then its panel shows P8, given the window.',
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      openDecision(tester, DecisionsPage.p8.id, expanded: true);
      await letPageSettle(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      final pane = tester.widget<DecisionPane>(find.byType(DecisionPane));
      expect((pane.id, pane.expanded), (DecisionsPage.p8.id, true));
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, opened from its card, in a desktop window with another build installed, '
    'when Reopen is clicked, the page closes, and the app it starts comes up, '
    'then its panel is closed, back on the chat the page was opened from.',
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openPageIn(tester);

      final args = await clickReopen(tester, install);
      closePage(backend, PagesPage.id);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(find.byType(SidePanelView), findsNothing);
    },
  );

  testWidgets(
    "Given the decisions page picked from Design pages' Pages, docked beside it, in a desktop window with another build installed, "
    'when Reopen is clicked, the page closes, and the app it starts comes up, '
    "then its panel lists Design pages' pages in the page's place.",
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openPages(tester);
      await tester.tap(find.text('Decisions page · v2 · 1 question'));
      await letPageSettle(tester);

      final args = await clickReopen(tester, install);
      closePage(backend, PagesPage.id);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(pagesList, findsOneWidget);
      expect(find.byType(PagePane), findsNothing);
    },
  );

  testWidgets(
    "Given the artifact docked beside Design pages, its own link gone on to its share page, in a desktop window with another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    "then its panel loads the share page, docked, as Design pages' page.",
    (tester) async {
      final backend = artifactBackend();
      final install = FakeInstall(build: 'b2');
      final web = siteWeb();
      await startWithPage(
        tester,
        backend,
        web,
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await tester.tap(artifactLine);
      await letPageSettle(tester);
      web.shownSite.go(ClaudeArtifact.shared);
      await letPageSettle(tester);

      final args = await clickReopen(tester, install);
      final reopened = FakePageWeb();
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: reopened,
      );

      expect(reopened.shownSite.loads, [ClaudeArtifact.shared]);
      final panel = tester.widget<SidePanelView>(sidePanel);
      final pane = tester.widget<WebPagePane>(find.byType(WebPagePane));
      expect((panel.shown.expanded, pane.chat), (false, PagesPage.chat.id));
    },
  );

  testWidgets(
    "Given Design pages' decisions listed in its panel, from its Decisions, in a desktop window with another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    "then its panel lists Design pages' decisions again, under Decisions.",
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await goThrough(tester, PanelKind.decisions);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(find.byType(ChatDecisions), findsOneWidget);
      expect(panelNamed('Decisions'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the app started by a build before the doors, which handed it the decisions page in its Artifacts tab, '
    'when it comes up, '
    "then its panel shows the page, under Pages, its bar the panel's head.",
    (tester) async {
      await startWithPage(
        tester,
        KestrelPages.backend(),
        FakePageWeb(),
        overrides: startedWith([
          '--chat=${PagesPage.chat.id.value}',
          '--panel=artifacts',
          '--page=${PagesPage.id.value}',
        ]),
      );
      await letPageSettle(tester);

      expect(tester.widget<PagePane>(find.byType(PagePane)).page, PagesPage.id);
      expect(
        {
          'kind': ProviderScope.containerOf(
            tester.element(find.byType(SidePanelView)),
          ).read(sidePanelProvider).shows,
          'head': find
              .descendant(
                of: find.byType(LiveHead),
                matching: find.byType(PageHeadTitle),
              )
              .evaluate()
              .length,
        },
        {'kind': PanelKind.pages, 'head': 1},
      );
    },
  );

  testWidgets(
    "Given Where things stand picked from Design pages' Pages, docked beside it, in a desktop window with another build installed, "
    "when Reopen is clicked, the app it starts comes up and the page's ‹ is clicked, "
    "then Design pages' Pages show, where it was picked.",
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openPages(tester);
      await tester.tap(
        find.descendant(
          of: pagesList,
          matching: find.textContaining('Where things stand · '),
        ),
      );
      await letPageSettle(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );
      await tester.tap(find.byType(PanelBack));
      await letPageSettle(tester);

      expect(pagesList, findsOneWidget);
      expect(find.byType(PagePane), findsNothing);
    },
  );

  testWidgets(
    'Given the decisions page docked beside Design pages, opened from its card, in a desktop window with another build installed, '
    "when Reopen is clicked, the app it starts comes up and the page's ‹ is clicked, "
    'then the panel closes, back on the chat.',
    (tester) async {
      final backend = KestrelPages.backend();
      final install = FakeInstall(build: 'b2');
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openPageIn(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );
      await tester.tap(find.byType(PanelBack));
      await letPageSettle(tester);

      expect(find.byType(SidePanelView), findsNothing);
    },
  );

  test(
    "Given the flags a window kept before A522, the decisions page picked from Design pages' Pages, "
    'when Ruddr starts with them, '
    'then the page goes back to that list.',
    () {
      final flags = [
        '--chat=${PagesPage.chat.id.value}',
        '--panel=pages',
        '--page=${PagesPage.id.value}',
        '--pages-of=${PagesPage.chat.id.value}',
      ];

      final Object? chat = PagesPage.chat.id;
      final trail = startViewOf(flags).trail[chat];

      expect(trail?[(PlaceKind.page, PagesPage.id)]?.from, (
        PlaceKind.pages,
        PagesPage.chat.id,
      ));
    },
  );

  test(
    "Given the flags a window kept before A522, a review picked in Design pages' Code, "
    'when Ruddr starts with them, '
    "then the review goes back to the chat's Code.",
    () {
      final flags = [
        '--chat=${ReviewPage.chat.id.value}',
        '--panel=code',
        '--review=${ReviewPage.id.value}',
        '--code-of=${ReviewPage.chat.id.value}',
      ];

      final Object? chat = ReviewPage.chat.id;
      final trail = startViewOf(flags).trail[chat];

      expect(trail?[(PlaceKind.page, ReviewPage.id)]?.from, (
        PlaceKind.code,
        ReviewPage.chat.id,
      ));
    },
  );

  test(
    "Given the flags a phone's window kept before A521, P8's history on its own screen over Design pages' chat, "
    'when Ruddr starts with them, '
    "then the chat's panel holds P8, at its history.",
    () {
      final flags = [
        '--chat=${DecisionsPage.designPages.id.value}',
        '--decision-screen=${DecisionsPage.p8.id.value}',
        '--decision-screen-history',
      ];

      final Object? chat = DecisionsPage.designPages.id;
      final panel = startViewOf(flags).panels[chat];

      expect(
        (decision: panel?.decisionShown, page: panel?.page),
        (decision: DecisionsPage.p8.id, page: PanelPage.history),
      );
    },
  );
}
