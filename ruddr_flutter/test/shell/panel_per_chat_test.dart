import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/pages_state.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/side_lines.dart';
import 'page_docked_test.dart' show widthsOf;
import 'reopen_view_test.dart' show clickReopen;

// Each chat has its own side panel, and so does each of a project's views
// (shell.md, *One side panel*; A60): going to another shows that one's as
// you left it, or none, and coming back finds yours where it stood.

/// The decisions page as its card opens it beside Design pages, on [web],
/// in a window of [frame] when given, with any other [overrides].
Future<void> pageBesideDesignPages(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  WindowFrame? frame,
  List<Override> overrides = const [],
}) async {
  await startWithPage(tester, backend, web, frame: frame, overrides: overrides);
  await openPageIn(tester);
}

/// Search's decision as its card opens it beside Search, then the decisions
/// page as its card opens it beside Design pages, on [web], in a window of
/// [frame] when given, with any other [overrides]: Design pages open.
Future<void> decisionThenPage(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  WindowFrame? frame,
  List<Override> overrides = const [],
}) async {
  await startWithPage(tester, backend, web, frame: frame, overrides: overrides);
  await showChat(tester, ChatState.search.id);
  openDecision(tester, DecisionsPage.search.id);
  await letPageSettle(tester);
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
}

/// Search's decision's question, which its row names.
const searchQuestion = 'Search: empty state';

/// Decision [id] as the side panel shows it, its pane taking your
/// clicks, as a tab that shows does.
Finder decisionShownOf(DecisionId id) => find
    .byWidgetPredicate((widget) => widget is DecisionPane && widget.id == id)
    .hitTestable();

/// Where each side panel the window holds stands.
List<Rect> panelsOf(WidgetTester tester) => [
  for (var i = 0; i < find.byType(SidePanelView).evaluate().length; i++)
    tester.getRect(find.byType(SidePanelView).at(i)),
];

void main() {
  group(
    'Given the decisions page docked beside Design pages, gone on to its Try it state, 300 px down,',
    () {
      late FakePageWeb web;

      setUp(() {
        web = FakePageWeb();
      });

      Future<void> standAtTryIt(WidgetTester tester) async {
        await pageBesideDesignPages(tester, KestrelPages.backend(), web);
        web.shown
          ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
          ..scrollBy(300);
        await letPageSettle(tester);
      }

      testWidgets('when Search opens, '
          'then no side panel shows beside it.', (tester) async {
        await standAtTryIt(tester);

        await showChat(tester, ChatState.search.id);

        expect(find.byType(SidePanelView), findsNothing);
      });

      group('when Search opens and Design pages again,', () {
        Future<void> comeBack(WidgetTester tester) async {
          await standAtTryIt(tester);
          await showChat(tester, ChatState.search.id);
          await showChat(tester, PagesPage.chat.id);
          await letPageSettle(tester);
        }

        testWidgets(
          'then its page stands at its Try it state, in the view it was left in.',
          (tester) async {
            await comeBack(tester);

            expect(
              (
                views: web.surfaces.length,
                at: ProviderScope.containerOf(
                  tester.element(find.byType(RuddrApp)),
                ).read(pageSpotsProvider).here(PagesPage.id)?.address,
              ),
              (views: 1, at: '#d-tryit'),
            );
          },
        );

        testWidgets('then its page stands 300 px down, as it stood.', (
          tester,
        ) async {
          await comeBack(tester);

          expect(web.shown.drawnAt, 300);
        });
      });
    },
  );

  group(
    'Given the decisions page docked beside Design pages, Search waiting on its decision,',
    () {
      Future<void> openFromCard(WidgetTester tester) async {
        await pageBesideDesignPages(
          tester,
          KestrelPages.backend(),
          FakePageWeb(),
        );
        await restOnRow(tester, 'Search');
        await tester.tap(inRowsCard(find.text(searchQuestion)));
        await letPageSettle(tester);
      }

      testWidgets("when Search's question is clicked in its row's card, "
          'then Search opens, its decision alone in its panel.', (
        tester,
      ) async {
        await openFromCard(tester);

        expect(inChatArea(ChatState.search.name), findsOneWidget);
        expect(decisionShownOf(DecisionsPage.search.id), findsOneWidget);
        expect(find.byType(PagePane), findsNothing);
      });

      testWidgets(
        "when Search's question is clicked in its row's card and Design pages opens again, "
        'then its panel holds its page alone.',
        (tester) async {
          await openFromCard(tester);

          await showChat(tester, PagesPage.chat.id);
          await letPageSettle(tester);

          expect(find.byType(PagePane), findsOneWidget);
          expect(find.byType(DecisionPane), findsNothing);
        },
      );
    },
  );

  group('Given the decisions page docked beside Design pages,', () {
    testWidgets("when kestrel's Decisions view opens, "
        'then no side panel shows beside it.', (tester) async {
      await pageBesideDesignPages(
        tester,
        KestrelPages.backend(),
        FakePageWeb(),
      );

      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );

      expect(find.byType(SidePanelView), findsNothing);
    });

    testWidgets(
      "when P8 opens beside kestrel's Decisions view, then Design pages, then the view again, "
      'then P8 shows beside the view, alone.',
      (tester) async {
        await pageBesideDesignPages(
          tester,
          KestrelPages.backend(),
          FakePageWeb(),
        );

        await showProject(
          tester,
          Projects.kestrel.id,
          page: ProjectPage.decisions,
        );
        openDecision(tester, DecisionsPage.p8.id);
        await letPageSettle(tester);
        await showChat(tester, PagesPage.chat.id);
        await letPageSettle(tester);
        await showProject(
          tester,
          Projects.kestrel.id,
          page: ProjectPage.decisions,
        );
        await letPageSettle(tester);

        expect(decisionShownOf(DecisionsPage.p8.id), findsOneWidget);
        expect(find.byType(PagePane), findsNothing);
      },
    );

    testWidgets('when Search, with nothing beside it, opens, '
        'then midway the page stands where it stood, fading out.', (
      tester,
    ) async {
      await pageBesideDesignPages(
        tester,
        KestrelPages.backend(),
        FakePageWeb(),
      );
      final stood = tester.getRect(find.byType(PagePane));

      openChat(tester, ChatState.search.id);
      await tester.pump();
      await tester.pump(midMotion);

      expect(tester.getRect(find.byType(PagePane)), stood);
      expect(opacityOf(tester, find.byType(PagePane)), inExclusiveRange(0, 1));
    });
  });

  testWidgets(
    "Given Search's decision beside Search and the decisions page beside Design pages, Design pages open in a desktop window, "
    "when the line beside Design pages' panel is dragged 80 px wider, Search opens and Design pages again, "
    "then Search's decision stands as wide as a decision is drawn, and Design pages' page as wide as it was left (threads-lane/p1 A).",
    (tester) async {
      await decisionThenPage(
        tester,
        KestrelPages.backend(),
        FakePageWeb(),
        frame: FakeFrame(),
      );

      await dragMouse(tester, panelLineOf(tester), -80);
      await letPageSettle(tester);
      final wide = tester.getSize(find.byType(SidePanelView)).width;
      await showChat(tester, ChatState.search.id);
      await letPageSettle(tester);
      final decision = tester.getSize(find.byType(SidePanelView)).width;
      await showChat(tester, PagesPage.chat.id);
      await letPageSettle(tester);

      expect(
        [decision, tester.getSize(find.byType(SidePanelView)).width],
        [
          moreOrLessEquals(SideWidths.drawnPanel, epsilon: 1),
          moreOrLessEquals(wide),
        ],
      );
    },
  );

  group(
    "Given Search's decision beside Search and the decisions page beside Design pages, Design pages open in a desktop window with another build installed,",
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = KestrelPages.backend();
        install = FakeInstall(build: 'b2');
      });

      Future<void> reopenIt(WidgetTester tester) async {
        await decisionThenPage(
          tester,
          backend,
          FakePageWeb(),
          frame: FakeFrame(),
          overrides: runningBuild('b1', install: install),
        );
        final args = await clickReopen(tester, install);
        await startReopened(
          tester,
          args,
          backend: backend,
          frame: FakeFrame(),
          web: FakePageWeb(),
        );
      }

      testWidgets('when Reopen is clicked and the app it starts comes up, '
          'then the decisions page stands beside Design pages, alone.', (
        tester,
      ) async {
        await reopenIt(tester);

        expect(inChatArea(PagesPage.chat.name), findsOneWidget);
        expect(find.byType(PagePane), findsOneWidget);
        expect(find.byType(DecisionPane), findsNothing);
      });

      testWidgets(
        'when Reopen is clicked, the app it starts comes up and Search opens, '
        "then Search's decision stands beside it, alone.",
        (tester) async {
          await reopenIt(tester);

          await showChat(tester, ChatState.search.id);
          await letPageSettle(tester);

          expect(decisionShownOf(DecisionsPage.search.id), findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given Search's decision beside Search and the decisions page beside Design pages, Design pages open, "
    'when Search opens, '
    "then midway the page stands where it stood, fading out, as Search's decision fades in at the window's end, as wide as a decision is drawn (threads-lane/p1 A).",
    (tester) async {
      await decisionThenPage(tester, KestrelPages.backend(), FakePageWeb());
      final stood = tester.getRect(find.byType(SidePanelView));

      openChat(tester, ChatState.search.id);
      await tester.pump();
      await tester.pump(midMotion);

      final [page, decision] = panelsOf(tester);
      expect(page, stood);
      expect(
        (decision.width, decision.right),
        (SideWidths.drawnPanel, stood.right),
      );
      expect(opacityOf(tester, find.byType(PagePane)), inExclusiveRange(0, 1));
      expect(
        opacityOf(tester, find.byType(DecisionPane)),
        inExclusiveRange(0, 1),
      );
    },
  );

  group(
    "Given Retry fix's page docked beside Retry fix, and the decisions page beside Design pages, its threads open, Design pages open in a desktop window wide enough for a page's margin beside the chat,",
    () {
      Future<void> pagesBesideBoth(WidgetTester tester) async {
        await startWithPage(
          tester,
          KestrelPages.backend(),
          FakePageWeb(),
          frame: FakeFrame(),
          size: wideWindow,
        );
        await showChat(tester, ChatState.retryFix.id);
        await openPageIn(tester, id: KestrelPages.offline.id);
        await showChat(tester, PagesPage.chat.id);
        await openPageIn(tester);
        await openThreads(tester);
      }

      testWidgets(
        'when Retry fix opens, '
        'then its panel stands docked as wide, and the chat as wide, as Design pages had them.',
        (tester) async {
          await pagesBesideBoth(tester);
          final beside = widthsOf(tester);

          await showChat(tester, ChatState.retryFix.id);
          await letPageSettle(tester);

          final docked = widthsOf(tester);
          expect(docked.panel, moreOrLessEquals(beside.panel));
          expect(docked.chat, moreOrLessEquals(beside.chat));
        },
      );

      testWidgets('when Retry fix opens and Design pages again, '
          "then its panel stands as wide as Retry fix's.", (tester) async {
        await pagesBesideBoth(tester);

        await showChat(tester, ChatState.retryFix.id);
        await letPageSettle(tester);
        final docked = widthsOf(tester).panel;
        await showChat(tester, PagesPage.chat.id);
        await letPageSettle(tester);

        expect(widthsOf(tester).panel, moreOrLessEquals(docked));
      });

      testWidgets(
        'when Retry fix opens, the line beside its panel is dragged 80 px wider and Design pages opens again, '
        "then Design pages' panel stands as wide as Retry fix's was dragged.",
        (tester) async {
          await pagesBesideBoth(tester);

          await showChat(tester, ChatState.retryFix.id);
          await letPageSettle(tester);
          await dragMouse(tester, panelLineOf(tester), -80);
          await letPageSettle(tester);
          final dragged = widthsOf(tester).panel;
          await showChat(tester, PagesPage.chat.id);
          await letPageSettle(tester);

          expect(widthsOf(tester).panel, moreOrLessEquals(dragged));
        },
      );

      testWidgets(
        'when Retry fix opens, '
        "then midway Retry fix's panel stands alone, as wide as the one left, with no glide: "
        'its page kept as it was left, it shows with no fade (L194).',
        (tester) async {
          await pagesBesideBoth(tester);
          final beside = tester.getSize(find.byType(SidePanelView)).width;

          openChat(tester, ChatState.retryFix.id);
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            [
              for (final panel in find.byType(SidePanelView).evaluate())
                panel.size!.width,
            ],
            [moreOrLessEquals(beside)],
          );
        },
      );

      testWidgets(
        'when Search, with nothing beside it, opens, '
        "then midway the panel stands where it stood, the page's margin beside the page, fading out.",
        (tester) async {
          await pagesBesideBoth(tester);
          final stood = tester.getRect(find.byType(SidePanelView));

          openChat(tester, ChatState.search.id);
          await tester.pump();
          await tester.pump(midMotion);

          expect(tester.getRect(find.byType(SidePanelView)), stood);
          expect(
            opacityOf(tester, find.byType(PagePane)),
            inExclusiveRange(0, 1),
          );
        },
      );
    },
  );
}
