import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/pages_state.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/corners.dart' show cornerIn;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show foldShown, wordsIn;
import 'page_question_options_test.dart' show drawnBackend;
import '../support/decisions_view.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A page's questions come as the page (round 2 of design page 2,
// round2.html, rnext 4 and rview 3): no card in the chat for a question on
// a page, one opened from the page's note alone too; the page's card says
// how many wait on you, and Open page opens the page at the first; and the
// Decisions view lists them under their page.

/// P9's card in Design pages' chat, as its agent opened it.
final p9Card = DecisionCard(
  id: 'decision-card:9',
  at: PagesPage.p9.openedAt!,
  decision: PagesPage.p9.id,
);

/// P9's card in the chat, while it shows.
Finder get p9CardShown => find.byWidgetPredicate(
  (widget) =>
      widget is DecisionCardView && widget.card.decision == p9Card.decision,
);

/// What [finder] finds on the page's card in the chat.
Finder onPageCard(Finder finder) =>
    find.descendant(of: find.byType(PageCardView), matching: finder);

/// [question] waiting on its agent with your answer A.
Decision answeredA(Decision question) => question.copyWith(
  waitsOn: () => WaitsOn.agent,
  answered: () => const [TitledOption('A', 'An overlay with its own instance')],
);

/// Has the decisions page say where its questions stand on it, as it
/// does once read: P10 first, then P9, although P9 opened first.
void placeP10BeforeP9(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)))
        .read(pageReadingProvider(PagesPage.id).notifier)
        .placed(
          notes: const {},
          questions: {PagesPage.p10.id: 1, PagesPage.p9.id: 2},
        );

/// Each question line on the page's card, in its order, as it reads: its
/// code and question, then its options' letters (asks/p1 A).
List<String> cardQuestionsOf(WidgetTester tester) {
  final lines = onPageCard(find.byType(PageCardQuestion));
  return [
    for (var at = 0; at < lines.evaluate().length; at++)
      wordsIn(tester, lines.at(at)).join(' '),
  ];
}

/// The panel the window shows.
SidePanel panelOf(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(sidePanelProvider);

void main() {
  readsSemantics();

  group(
    "Given Design pages holding the decisions page, P9 and P10 waiting on you on it, P9's card and P8's in its chat,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          questions: [PagesPage.p9, PagesPage.p10],
          lines: [p9Card, DecisionsPage.p8Card],
        ),
      );

      testWidgets('when Design pages shows, '
          'then P9 has no card in its chat.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(p9CardShown, findsNothing);
      });

      testWidgets('when Design pages shows, '
          'then P8, on no page, keeps its card.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is DecisionCardView &&
                widget.card.decision == DecisionsPage.p8.id,
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Design pages shows, '
          "then the page's card says 2 questions wait on you.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(
          onPageCard(find.text('2 questions wait on you')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when Design pages shows, '
        "then the page's card names P9 and then P10, each with its options' letters.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          expect(cardQuestionsOf(tester), [
            'P9 · Where does Try it open? A B',
            'P10 · What does the built list show? A B',
          ]);
        },
      );

      testWidgets('when Design pages shows, '
          "then P9's line stands under the card's pill.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        final pill = tester.getRect(
          onPageCard(find.text('2 questions wait on you')),
        );
        final line = tester.getRect(
          onPageCard(find.byType(PageCardQuestion)).first,
        );
        expect(line.top, greaterThanOrEqualTo(pill.bottom));
      });

      testWidgets('when P9 is settled, and what that moves ends, '
          "then the page's card names P10 alone.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        backend.decisions = [
          ...DecisionsPage.decisions,
          PagesPage.p9.copyWith(state: DecisionState.settled),
          PagesPage.p10,
        ];
        await deliver(tester);
        await settle(tester);

        expect(cardQuestionsOf(tester), [
          'P10 · What does the built list show? A B',
        ]);
      });

      testWidgets('when P9 is settled, '
          "then midway P9's line is folding away.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        final p9Line = onPageCard(
          find.ancestor(
            of: find.textContaining(
              'Where does Try it open?',
              findRichText: true,
            ),
            matching: find.byType(PageCardQuestion),
          ),
        );
        final whole = tester.getSize(p9Line).height;

        backend.decisions = [
          ...DecisionsPage.decisions,
          PagesPage.p9.copyWith(state: DecisionState.settled),
          PagesPage.p10,
        ];
        await deliver(tester);
        await tester.pump(midMotion);

        expect(foldShown(tester, p9Line), inExclusiveRange(0, whole));
      });

      testWidgets('when the page reads P10 standing before P9 on it, '
          "then the page's card names P10 first, in page order.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        placeP10BeforeP9(tester);
        await tester.pump();

        expect(cardQuestionsOf(tester), [
          'P10 · What does the built list show? A B',
          'P9 · Where does Try it open? A B',
        ]);
      });

      testWidgets('when P9 comes to wait on its agent with your answer A, '
          "then the page's card says 1 question waits on you.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        backend.decisions = [
          ...DecisionsPage.decisions,
          answeredA(PagesPage.p9),
          PagesPage.p10,
        ];
        await deliver(tester);

        expect(
          onPageCard(find.text('1 question waits on you')),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    'Given a phone 360 points wide, Design pages holding the decisions page, P9 of several choices waiting on you on it, with twelve options, '
    "when Design pages' chat opens, "
    "then the page's card holds P9's line whole, its twelfth letter in sight.",
    (tester) async {
      final backend = drawnBackend(
        PagesPage.p9Several,
        DecisionView(
          version: PagesPage.p9View.version,
          blocks: [
            const DecisionBlock(id: 'q', text: 'Which items go in?'),
            for (var number = 1; number <= 12; number++)
              DecisionBlock(id: '$number', title: 'Item $number'),
          ],
        ),
      );
      await startPhoneWithPage(
        tester,
        backend,
        FakePageWeb(),
        size: const Size(360, 800),
      );

      await showChat(tester, PagesPage.chat.id);

      final card = tester.getRect(find.byType(PageCardView));
      final twelfth = tester.getRect(onPageCard(find.text('12')));
      expect(
        (
          overflow: tester.takeException(),
          inside: card.contains(twelfth.center),
        ),
        (overflow: null, inside: true),
      );
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, P9 and P10 waiting on you on it, P10 standing before P9 on the page although P9 opened first, '
    "when the page's card's Open page is clicked, "
    'then the page opens with P10, its first question in page order, beside it.',
    (tester) async {
      final backend = PagesPage.backend(
        questions: [PagesPage.p9, PagesPage.p10],
      );
      await startWithPage(tester, backend, FakePageWeb());
      placeP10BeforeP9(tester);
      await tester.pump();

      await tester.tap(onPageCard(find.widgetWithText(Button, 'Open page')));
      await letPageSettle(tester);

      final panel = panelOf(tester);
      expect(
        (panel.agentPage, panel.pageShows),
        (PagesPage.id, PageQuestionShows(PagesPage.p10.id)),
      );
    },
  );

  testWidgets(
    "Given Design pages holding the decisions page, P9 and P10 waiting on their agent with your answers, "
    "when the page's card's Open page is clicked, "
    "then the page opens with its list beside it.",
    (tester) async {
      final backend = PagesPage.backend(
        questions: [answeredA(PagesPage.p9), answeredA(PagesPage.p10)],
      );
      await startWithPage(tester, backend, FakePageWeb());

      await tester.tap(onPageCard(find.widgetWithText(Button, 'Open page')));
      await letPageSettle(tester);

      final panel = panelOf(tester);
      expect(
        (panel.agentPage, panel.pageShows),
        (PagesPage.id, const PageList()),
      );
    },
  );

  group(
    'Given Design pages holding the decisions page, P9 the one question waiting on you on it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = PagesPage.backend(questions: [PagesPage.p9]));

      Future<void> answerP9(WidgetTester tester) async {
        backend.decisions = [
          ...DecisionsPage.decisions,
          answeredA(PagesPage.p9),
        ];
        await tester.idle();
        await tester.pump();
      }

      testWidgets('when P9 comes to wait on its agent with your answer A, '
          "then midway the page's card's count is fading out.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await answerP9(tester);
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, onPageCard(find.text('1 question waits on you'))),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets('when P9 comes to wait on its agent with your answer A, '
          "then within motion.md's limit the page's card's count is gone.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await answerP9(tester);
        await tester.pump(motionLimit);

        expect(onPageCard(find.text('1 question waits on you')), findsNothing);
      });

      testWidgets(
        'when P9 comes to wait on its agent with your answer A, with reduced motion, '
        "then the page's card's count is gone in the next frame.",
        (tester) async {
          setReducedMotion(tester);
          await startWithPage(tester, backend, FakePageWeb());

          await answerP9(tester);
          await tester.pump();

          expect(
            onPageCard(find.text('1 question waits on you')),
            findsNothing,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, P9 waiting on its agent with your answer A, '
    "when its agent's reply puts P9 back on you, "
    "then midway the page's card's count is fading in.",
    (tester) async {
      final backend = PagesPage.backend(questions: [answeredA(PagesPage.p9)]);
      await startWithPage(tester, backend, FakePageWeb());

      backend.decisions = [...DecisionsPage.decisions, PagesPage.p9];
      await tester.idle();
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, onPageCard(find.text('1 question waits on you'))),
        inExclusiveRange(0, 1),
      );
    },
  );

  group(
    "Given Design pages holding the decisions page, P9 opened from your note n1 on it alone, with no state or element, waiting on you, its card in the chat,",
    () {
      late FakeBackend backend;

      setUp(() {
        final p9 = PagesPage.p9;
        backend = PagesPage.backend(
          questions: [
            Decision(
              id: p9.id,
              project: p9.project,
              topic: p9.topic,
              code: p9.code,
              chat: p9.chat,
              state: DecisionState.waiting,
              kind: p9.kind,
              latestVersion: 1,
              openedAt: p9.openedAt,
              fromNote: 'n1',
            ),
          ],
          lines: [p9Card],
        );
      });

      testWidgets('when Design pages shows, '
          'then P9 has no card in its chat.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(p9CardShown, findsNothing);
      });

      testWidgets('when Design pages shows, '
          "then the page's card says 1 question waits on you.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(
          onPageCard(find.text('1 question waits on you')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given kestrel's Decisions view, P3 waiting on you in Brief from 10:24, the decisions page's P9 from 14:20 and P10 from 14:21, P10 standing before P9 on the page, and P8 in Design pages from 14:31,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          questions: [PagesPage.p9, PagesPage.p10],
        ),
      );

      Future<void> showView(WidgetTester tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        placeP10BeforeP9(tester);
        await showProject(
          tester,
          Projects.kestrel.id,
          page: ProjectPage.decisions,
        );
      }

      /// The view's row of the decision asking [question], as the server
      /// sends its row (S527).
      Finder rowOf(String question) => inView(find.text(question));

      testWidgets(
        'when it shows, '
        "then the decisions page's row says its file and that 2 wait on you.",
        (tester) async {
          await showView(tester);

          expect(
            inView(find.text('${PagesPage.file} · 2 wait on you')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then Waiting on you lists P8, the decisions page's row, P10 and P9 under it in page order, and then P3.",
        (tester) async {
          await showView(tester);

          final tops = [
            for (final row in [
              rowOf(DecisionsPage.p8Question),
              inView(find.text('${PagesPage.file} · 2 wait on you')),
              rowOf(PagesPage.p10Question),
              rowOf(PagesPage.p9Question),
              rowOf(DecisionsPage.p3Question),
            ])
              tester.getTopLeft(row).dy,
          ];
          expect(tops, [...tops]..sort());
        },
      );

      testWidgets(
        "when the decisions page's row is clicked, "
        'then the page opens with P10, its first question in page order, beside it.',
        (tester) async {
          await showView(tester);

          await tester.tap(
            inView(find.text('${PagesPage.file} · 2 wait on you')),
          );
          await letPageSettle(tester);

          final panel = panelOf(tester);
          expect(
            (panel.agentPage, panel.pageShows),
            (PagesPage.id, PageQuestionShows(PagesPage.p10.id)),
          );
        },
      );

      testWidgets('when P9 comes to wait on its agent with your answer A, '
          "then the decisions page's row says 1 waits on you.", (tester) async {
        await showView(tester);

        backend.decisions = [
          ...DecisionsPage.decisions,
          answeredA(PagesPage.p9),
          PagesPage.p10,
        ];
        await deliver(tester);
        await settle(tester);

        expect(
          inView(find.text('${PagesPage.file} · 1 waits on you')),
          findsOneWidget,
        );
      });

      testWidgets('when it shows, '
          "then P10 and P9 stand set in under the decisions page's row.", (
        tester,
      ) async {
        await showView(tester);

        double leftOf(Pattern label) =>
            tester.getTopLeft(inView(find.bySemanticsLabel(label))).dx;
        expect([
          leftOf(RegExp(r'^P10\. ')),
          leftOf(RegExp(r'^P9\. ')),
        ], everyElement(greaterThan(leftOf('Decisions page'))));
      });

      testWidgets(
        'when P9 comes to wait on its agent with your answer A, '
        "then Answered holds the decisions page's row again, over P9, saying 1 waits on Design pages.",
        (tester) async {
          await showView(tester);

          backend.decisions = [
            ...DecisionsPage.decisions,
            answeredA(PagesPage.p9),
            PagesPage.p10,
          ];
          await deliver(tester);
          await settle(tester);

          final tops = [
            for (final row in [
              inView(find.text('ANSWERED')),
              inView(find.text('${PagesPage.file} · 1 waits on Design pages')),
              rowOf(PagesPage.p9Question),
            ])
              tester.getTopLeft(row).dy,
          ];
          expect(tops, [...tops]..sort());
        },
      );

      testWidgets(
        'when P9 comes to wait on its agent with your answer A, '
        "then its row glides down into Answered, on its way midway and there by motion.md's limit.",
        (tester) async {
          await showView(tester);
          final from = tester.getTopLeft(rowOf(PagesPage.p9Question)).dy;

          backend.decisions = [
            ...DecisionsPage.decisions,
            answeredA(PagesPage.p9),
            PagesPage.p10,
          ];
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(rowOf(PagesPage.p9Question)).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(rowOf(PagesPage.p9Question)).dy;
          await settle(tester);

          expect(midway, inExclusiveRange(from, atLimit));
          expect(atLimit, tester.getTopLeft(rowOf(PagesPage.p9Question)).dy);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's Decisions view, the decisions page's P9 and P10 waiting on you under its row, and reduced motion, "
    'when P9 comes to wait on its agent with your answer A, '
    'then one frame takes its row under Answered, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = PagesPage.backend(
        questions: [PagesPage.p9, PagesPage.p10],
      );
      await startWithPage(tester, backend, FakePageWeb());
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );

      backend.decisions = [
        ...DecisionsPage.decisions,
        answeredA(PagesPage.p9),
        PagesPage.p10,
      ];
      await deliver(tester);
      await tester.pump();

      expect(
        tester.getTopLeft(inView(find.text(PagesPage.p9Question))).dy,
        greaterThan(tester.getTopLeft(inView(find.text('ANSWERED'))).dy),
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  group(
    "Given kestrel's Decisions view, the decisions page's P9 waiting on you under its row and its P10 settled, the decisions page's topic open under Settled,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          questions: [
            PagesPage.p9,
            PagesPage.p10.copyWith(state: DecisionState.settled),
          ],
        ),
      );

      /// P9's row in the view, each while it shows.
      final p9 = inView(find.text(PagesPage.p9Question));

      Future<void> showView(WidgetTester tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await showProject(
          tester,
          Projects.kestrel.id,
          page: ProjectPage.decisions,
        );
        // The decisions page's topic under Settled, below its page's row.
        await tester.tap(inView(find.bySemanticsLabel('Decisions page')).last);
        await tester.pump();
        await settle(tester);
      }

      Future<void> settleP9(WidgetTester tester) async {
        backend.decisions = [
          ...DecisionsPage.decisions,
          PagesPage.p9.copyWith(state: DecisionState.settled),
          PagesPage.p10.copyWith(state: DecisionState.settled),
        ];
        await deliver(tester);
      }

      testWidgets('when P9 is settled, '
          'then midway one P9 shows, whole, neither folding nor opening.', (
        tester,
      ) async {
        await showView(tester);
        final whole = foldShown(tester, p9);

        await settleP9(tester);
        await tester.pump(midMotion);
        final shown = [
          for (var copy = 0; copy < p9.evaluate().length; copy++)
            foldShown(tester, p9.at(copy)),
        ];

        expect(shown, [whole]);
      });

      testWidgets(
        'when P9 is settled, '
        "then its row glides down into Settled, on its way midway and there by motion.md's limit.",
        (tester) async {
          await showView(tester);
          final from = tester.getTopLeft(p9).dy;

          await settleP9(tester);
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(p9).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(p9).dy;
          await settle(tester);

          expect(midway, inExclusiveRange(from, atLimit));
          expect(atLimit, tester.getTopLeft(p9).dy);
        },
      );

      testWidgets(
        'when P9 is settled, '
        "then its row glides out from under its page's row to Settled's edge, on its way midway and there by motion.md's limit.",
        (tester) async {
          await showView(tester);
          final from = tester.getTopLeft(p9).dx;

          await settleP9(tester);
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(p9).dx;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(p9).dx;
          await settle(tester);

          expect(midway, inExclusiveRange(atLimit, from));
          expect(atLimit, tester.getTopLeft(p9).dx);
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's Decisions view, the decisions page's P9 waiting on you under its row and its P10 settled, the decisions page's topic open under Settled, and reduced motion, "
    'when P9 is settled, '
    "then one frame shows it once, at Settled's edge, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      final p10 = PagesPage.p10.copyWith(state: DecisionState.settled);
      final backend = PagesPage.backend(questions: [PagesPage.p9, p10]);
      await startWithPage(tester, backend, FakePageWeb());
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );
      await tester.tap(inView(find.bySemanticsLabel('Decisions page')).last);
      await tester.pump();
      await settle(tester);

      backend.decisions = [
        ...DecisionsPage.decisions,
        PagesPage.p9.copyWith(state: DecisionState.settled),
        p10,
      ];
      await deliver(tester);
      await tester.pump();

      final p9 = inView(find.text(PagesPage.p9Question));
      expect(p9, findsOneWidget);
      expect(
        tester.getTopLeft(p9).dx,
        tester.getTopLeft(inView(find.text(PagesPage.p10Question))).dx,
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, P9 the one question waiting on you on it, '
    "when the chat shows the page's card, "
    "then P9's line takes the card's corners less how far in from the card's edge it stands.",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(questions: [PagesPage.p9]),
        FakePageWeb(),
      );

      final (:corner, :inset) = cornerIn(
        tester,
        find
            .descendant(
              of: onPageCard(find.byType(PageCardQuestion)),
              matching: find.byType(DecoratedBox),
            )
            .first,
        find.descendant(
          of: find.byType(PageCardView),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).borderRadius ==
                    BorderRadius.circular(Radii.card),
          ),
        ),
      );
      expect(corner, Radii.inside(Radii.card, inset));
    },
  );
}
