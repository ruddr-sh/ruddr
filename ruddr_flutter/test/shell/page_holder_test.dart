import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageHeadTitle;
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'dropped_pages_test.dart' show at1422, lineSaying;
import '../support/keys.dart' show findTip;

// A page names the chat that holds it (navigation/p6 A: "the page says
// so"): its title's tip names that chat, its bar naming the page once
// (page-bar/p1 A), its note's field the agent its notes go to; and a page
// another chat's agent opens moves there,
// with a line in both chats, each naming the other, its card leaving the
// chat it left as the line comes (S114).

/// The words naming the page in its bar, the panel's head, in their order.
List<String> barWords(WidgetTester tester) =>
    wordsIn(tester, inPageBar(find.byType(PageHeadTitle)));

/// The tips in the page's bar's title that say [words].
Finder titleTips(String words) => find.descendant(
  of: inPageBar(find.byType(PageHeadTitle)),
  matching: findTip(words),
);

/// The page telling the window a click with Note on noted its third rule,
/// at the card's state, the rule 200 points down the page's window.
PageNoteClick ruleClicked(Size viewport) => PageNoteClick(
  path: PagesPage.rulePath,
  tag: 'li',
  text: PagesPage.ruleText,
  rect: const Rect.fromLTWH(98, 200, 592, 22),
  viewport: viewport,
  address: '#d-card',
  name: 'From the card',
);

/// When Design pages took the decisions page, its card's time there.
final at1358 = PagesPage.card.at;

/// The words of the line Design pages shows once Brief took its page.
const movedToBrief = 'Decisions page moved to Brief';

/// How tall what [finder] finds is drawn, as far as the folds around it
/// leave it.
double shownHeightOf(WidgetTester tester, Finder finder) =>
    tester.getRect(finder).intersect(uncutOf(tester, finder)).height;

/// How far the piece of the thread that holds [text] has opened, as it
/// opens in or folds away: how much of its own height it shows, from none,
/// 0, to whole, 1. Its own height counts the gap over it, which it loses
/// once nothing stands above it.
double openedOf(WidgetTester tester, String text) {
  final fold = find
      .ancestor(
        of: find.descendant(
          of: find.byType(ThreadView),
          matching: find.text(text),
        ),
        matching: find.descendant(
          of: find.byType(ThreadView),
          matching: find.bySubtype<SizeTransition>(),
        ),
      )
      .last;
  final piece = tester.widget<SizeTransition>(fold).child!;
  return tester.getSize(fold).height /
      tester.getSize(find.byWidget(piece)).height;
}

void main() {
  group('Given Design pages holding the decisions page, on the desktop,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = KestrelPages.backend();
      web = FakePageWeb();
    });

    testWidgets(
      'when it opens in the side panel, '
      "then its bar names its title, its file and its version, no chat, and its title's tip names Design pages, then its file.",
      (tester) async {
        await startWithPage(tester, backend, web);

        await openPageIn(tester);

        expect(barWords(tester), [
          'Decisions page',
          'index.html',
          // Cut where the docked head has no room for it whole.
          isNot('design/decisions'),
          'v2',
        ]);
        expect(
          titleTips('In Design pages · design/decisions/index.html'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when it opens given the window, '
      'then its bar names its title, then its file, index.html in design/decisions, then its version, and no chat.',
      (tester) async {
        await startWithPage(tester, backend, web);

        await openPageExpanded(tester);

        expect(barWords(tester), [
          'Decisions page',
          'index.html',
          'design/decisions',
          'v2',
        ]);
      },
    );

    testWidgets(
      'when it opens in the side panel and a click with Note on notes its rule, '
      "then the new note's field says it is for Design pages' agent.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);

        web.shown.tell(ruleClicked(web.shown.sizes.last));
        await letPageSettle(tester);

        expect(
          inPage(find.text('Write a note for Design pages')),
          findsOneWidget,
        );
      },
    );
  });

  group(
    "Given Design pages holding the decisions page, its card in Design pages' thread since 13:58, and Brief among kestrel's chats, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = KestrelPages.backend());

      /// Has Brief's agent open the decisions page at 14:22, which moves it
      /// there, and lets that reach the window, where it starts to show.
      Future<void> briefOpensIt(WidgetTester tester) async {
        anotherAgentOpens(
          backend,
          KestrelPages.decisions,
          to: DecisionsPage.brief.id,
          at: at1422,
          held: at1358,
        );
        await deliver(tester);
      }

      testWidgets(
        "when Brief's agent opens it at 14:22, "
        "then Design pages' thread says it moved to Brief, in place of its card, which is gone.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await briefOpensIt(tester);
          await settle(tester);

          expect(lineSaying(movedToBrief), findsOneWidget);
          expect(find.byType(PageCardView), findsNothing);
        },
      );

      testWidgets(
        "when Brief's agent opens it at 14:22, "
        'then its card folds away through part of its height, gone within the motion limit.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final card = find.byType(PageCardView);
          final whole = shownHeightOf(tester, card);

          await briefOpensIt(tester);
          await tester.pump(midMotion);
          final midway = shownHeightOf(tester, card);
          await tester.pump(motionLimit - midMotion);
          await tester.pump();

          expect(midway, inExclusiveRange(0, whole));
          expect(card, findsNothing);
        },
      );

      testWidgets(
        "when Brief's agent opens it at 14:22, "
        'then the line saying it moved to Brief opens through part of its height, whole within the motion limit.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await briefOpensIt(tester);
          await tester.pump(midMotion);
          final midway = openedOf(tester, movedToBrief);
          await tester.pump(motionLimit - midMotion);
          await tester.pump();
          final limit = openedOf(tester, movedToBrief);
          final moves = moving(tester);

          expect(midway, inExclusiveRange(0, 1));
          expect(limit, 1);
          expect(moves, isFalse);
        },
      );

      testWidgets(
        "when Brief's agent opens it at 14:22 and Brief is shown, "
        "then Brief's thread has its card, and the line saying it moved here from Design pages.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await briefOpensIt(tester);
          await settle(tester);

          await showChat(tester, DecisionsPage.brief.id);

          expect(
            lineSaying('Decisions page moved here from Design pages'),
            findsOneWidget,
          );
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is PageCardView && widget.card.page == PagesPage.id,
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Brief's agent opens it at 14:22 and its line in Design pages is clicked, "
        "then the page opens in the side panel, its title's tip naming Brief, which holds it.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await briefOpensIt(tester);
          await settle(tester);

          await tester.tap(lineSaying(movedToBrief));
          await letPageSettle(tester);

          expect(
            titleTips('In Brief · design/decisions/index.html'),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion, and Design pages holding the decisions page, its card in Design pages' thread since 13:58, on the desktop, "
    "when Brief's agent opens it at 14:22, "
    'then the line saying it moved to Brief stands whole in its card\'s place in the next frame.',
    (tester) async {
      setReducedMotion(tester);
      final backend = KestrelPages.backend();
      await startWithPage(tester, backend, FakePageWeb());

      anotherAgentOpens(
        backend,
        KestrelPages.decisions,
        to: DecisionsPage.brief.id,
        at: at1422,
        held: at1358,
      );
      await deliver(tester);
      final card = shownHeightOf(tester, find.byType(PageCardView));
      final line = openedOf(tester, movedToBrief);
      final moves = moving(tester);

      expect(card, 0);
      expect(line, 1);
      expect(moves, isFalse);
    },
  );
}
