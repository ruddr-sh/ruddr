import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show decisionsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'decision_origin_test.dart'
    show p8ThenP10, pickP8FromDecisions, showDesignPages;
import 'decision_passing_test.dart'
    show answerWith, containerOf, p10A, p8A, paneOf;
import 'up_one_level_test.dart'
    show decisionsList, openChatOf, openP8FromItsCard, sidePanel;

// Your answer, with nothing else on you where you opened the decision, a
// lone one too, takes you back where you opened it, as its ‹ does, as soon
// as the server takes it, not once its agent replies (the owner,
// 2026-11-20: "Answering the last decision of a chain keeps it opened
// instead of returning to the chat", and "whenever I answer a decision,
// the panel keeps opened in front of me until the agent acknowledges";
// L180): to the chat, the panel closing, from the chat; to the chat's
// Decisions, picked from them; to the page's threads, for a page's
// question. A note alone, and an answer the server refuses, stay.

/// The card state's backend with P8's card in Design pages' thread, P8 the
/// one decision on you there, and Observações's two its agent goes on
/// without.
FakeBackend p8Alone() => DecisionsPage.backend(
  decisions: [
    DecisionsPage.observacoesQuestion,
    DecisionsPage.screenCheck,
    DecisionsPage.p8,
  ],
  threads: {DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread},
);

/// P8 as the window has it.
Decision? p8Of(WidgetTester tester) => containerOf(tester)
    .read(decisionsProvider)
    .value
    ?.where((each) => each.id == DecisionsPage.p8.id)
    .firstOrNull;

void main() {
  group(
    "Given P8's card in Design pages' thread, P8 the one decision on you there,",
    () {
      late FakeBackend backend;

      setUp(() => backend = p8Alone());

      testWidgets(
        "when its Open decision is clicked and A answered, "
        'then the panel closes, the chat showing, while P8 still waits on Design pages.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openP8FromItsCard(tester);

          await answerWith(tester, title: p8A, option: 'A');

          expect(sidePanel, findsNothing);
          expect(openChatOf(tester), DecisionsPage.designPages.id);
          expect(p8Of(tester)?.onAgent, isTrue);
        },
      );

      testWidgets('when P8 is picked from Decisions and A answered, '
          "then the panel lists Design pages' decisions in P8's place.", (
        tester,
      ) async {
        await showDesignPages(tester, backend);
        await pickP8FromDecisions(tester);

        await answerWith(tester, title: p8A, option: 'A');

        expect(decisionsList, findsOneWidget);
        expect(find.byType(DecisionPane), findsNothing);
      });

      testWidgets("when its Open decision is clicked and a note sent alone, "
          'then the panel still shows P8.', (tester) async {
        await showDesignPages(tester, backend);
        await openP8FromItsCard(tester);

        await writeInDecision(tester, 'Which preset?');
        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(paneOf(DecisionsPage.p8.id), findsOneWidget);
      });
    },
  );

  group(
    "Given P8's card in Design pages' thread, P8 the one decision on you there, and the server refusing answers to it, as P8 settled meanwhile,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = p8Alone()
          ..refusals[DecisionsPage.p8.id] =
              'shell/p8 is settled: it takes only notes, replies and links',
      );

      testWidgets("when its Open decision is clicked and A answered, "
          'then the panel still shows P8, saying why it was not sent.', (
        tester,
      ) async {
        await showDesignPages(tester, backend);
        await openP8FromItsCard(tester);

        await answerWith(tester, title: p8A, option: 'A');

        expect(paneOf(DecisionsPage.p8.id), findsOneWidget);
        expect(
          inFoot(
            find.text(
              'Not sent · shell/p8 is settled: it takes only notes, replies '
              'and links',
            ),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given P8's card in Design pages' thread, and P8 and P10 waiting on you there, P10 opened after P8,",
    () {
      late FakeBackend backend;

      setUp(() => backend = p8ThenP10());

      testWidgets(
        "when P8's Open decision is clicked, A answered, and then P10's A, "
        'then the panel closes, the chat showing.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openP8FromItsCard(tester);
          await answerWith(tester, title: p8A, option: 'A');

          await answerWith(tester, title: p10A, option: 'A');

          expect(sidePanel, findsNothing);
          expect(openChatOf(tester), DecisionsPage.designPages.id);
        },
      );

      testWidgets(
        "when P8 is picked from Decisions, A answered, and then P10's A, "
        "then the panel lists Design pages' decisions in P10's place.",
        (tester) async {
          await showDesignPages(tester, backend);
          await pickP8FromDecisions(tester);
          await answerWith(tester, title: p8A, option: 'A');

          await answerWith(tester, title: p10A, option: 'A');

          expect(decisionsList, findsOneWidget);
          expect(find.byType(DecisionPane), findsNothing);
        },
      );
    },
  );

  group(
    "Given Observações's screen check on its card in the chat, nothing else on you there,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: [DecisionsPage.screenCheck],
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        ),
      );

      Future<void> openTheCheck(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await readDecisions(tester);
        await showChat(tester, ChatState.observacoes.id);
        openDecision(tester, DecisionsPage.screenCheck.id);
        await letPageSettle(tester);
      }

      testWidgets(
        "when it is opened from the chat and the panel's Done clicked, "
        "then the panel closes, Observações's chat showing.",
        (tester) async {
          await openTheCheck(tester);

          await clickFoot(tester, 'Done');
          await settle(tester);

          expect(sidePanel, findsNothing);
          expect(openChatOf(tester), ChatState.observacoes.id);
        },
      );

      testWidgets(
        "when it is opened from the chat and its card's Done clicked, "
        "then the panel closes, Observações's chat showing.",
        (tester) async {
          await openTheCheck(tester);

          await tester.tap(
            find.descendant(
              of: find.byType(DecisionCardView),
              matching: find.text('Done'),
            ),
          );
          await settle(tester);

          expect(sidePanel, findsNothing);
          expect(openChatOf(tester), ChatState.observacoes.id);
        },
      );
    },
  );

  group(
    'Given P9 the one question waiting on you on the decisions page, open at P9 beside it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        ),
      );

      testWidgets('when you answer A, '
          "then the page's threads show beside it, P9 no longer open.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        openDecision(tester, PagesPage.p9.id);
        await letPageSettle(tester);

        await answerWith(
          tester,
          title: 'An overlay with its own instance',
          option: 'A',
        );

        final panel = containerOf(tester).read(sidePanelProvider);
        expect(panel.agentPage, PagesPage.page.id);
        expect(panel.pageThreads, isTrue);
        expect(panel.pageShows, const PageList());
      });
    },
  );
}
