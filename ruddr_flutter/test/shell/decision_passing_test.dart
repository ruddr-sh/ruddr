import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';

// How the side panel passes on as you answer, in round 2 of design page 2
// (round2.html, p2): to the next decision waiting on you, this chat's
// oldest, then another chat's, with a band for what you answered; on a
// page, to its next open question; with none left, it stays.

/// The card state's backend with Observações's two decisions its agent goes
/// on without and [waiting], the decisions that wait on you, telling the
/// time of what it takes as 14:41.
FakeBackend backendWaiting(List<Decision> waiting) => DecisionsPage.backend(
  decisions: [DecisionsPage.sortOrder, DecisionsPage.listCheck, ...waiting],
  clock: Clock.fixed(DateTime(2026, 11, 6, 14, 41)),
);

/// The side panel's decision whose id is [id].
Finder paneOf(DecisionId id) => find.byWidgetPredicate(
  (widget) => widget is DecisionPane && widget.id == id,
);

/// What the window holds, as its providers have it.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));

/// The chat the chat area shows.
ChatId? openChatOf(WidgetTester tester) =>
    containerOf(tester).read(openChatIdProvider);

/// Clicks the panel's option titled [title], then Answer [option], and lets
/// the server take it and what it moves end.
Future<void> answerWith(
  WidgetTester tester, {
  required String title,
  required String option,
}) async {
  await tester.tap(inPanel(find.text(title)));
  await settle(tester);
  await clickFoot(tester, 'Answer $option');
  await settle(tester);
}

/// Clicks the panel's option titled [title], then Answer [option], and
/// pumps frames, with no time passing, until decision [to] shows in the
/// panel: the first frame of its coming.
Future<void> answerUntil(
  WidgetTester tester,
  DecisionId to, {
  required String title,
  required String option,
}) async {
  await tester.tap(inPanel(find.text(title)));
  await settle(tester);
  await tester.tap(footButton('Answer $option'));
  for (var frame = 0; frame < 10 && paneOf(to).evaluate().isEmpty; frame++) {
    await tester.pump();
  }
}

/// The slide [id]'s pane comes in with, as a share of its height.
double riseOf(WidgetTester tester, DecisionId id) => tester
    .widget<SlideTransition>(
      find
          .ancestor(of: paneOf(id), matching: find.byType(SlideTransition))
          .first,
    )
    .position
    .value
    .dy;

/// Starts the desktop on [backend], shows [decision]'s chat, its card in
/// the thread, and opens [decision] in the side panel beside it.
Future<void> showOnCardAndPanel(
  WidgetTester tester,
  FakeBackend backend,
  Decision decision,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
  await showChat(tester, decision.chat);
  openDecision(tester, decision.id);
  await tester.pump();
  await settle(tester);
}

const p8A = 'Docked, with Pop out';
const p10A = "Windows' CPU and RAM, C:'s free space";

void main() {
  group(
    'Given P8 and P10 waiting on you in Design pages, and P3 in Brief, P8 in the side panel,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWaiting([
          DecisionsPage.p3,
          DecisionsPage.p8,
          DecisionsPage.p10,
        ]),
      );

      testWidgets('when you answer A, '
          'then the panel shows P10.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await answerWith(tester, title: p8A, option: 'A');

        expect(paneOf(DecisionsPage.p10.id), findsOneWidget);
      });

      testWidgets(
        'when you answer A, '
        'then a band over P10 says what you answered and that it is the one left here.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          await answerWith(tester, title: p8A, option: 'A');

          expect(
            inPanel(
              find.text(
                'P8 answered with A, and it waits on Design pages. Next, the '
                'one left here.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you answer A, and then click Open P8, '
          'then the panel shows P8, answered.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerWith(tester, title: p8A, option: 'A');

        await tester.tap(inPanel(find.text('Open P8')));
        await settle(tester);

        expect(
          find.descendant(
            of: paneOf(DecisionsPage.p8.id),
            matching: find.text('Answered · waits on Design pages'),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when you answer A, and then P10's A, "
          'then Brief opens.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerWith(tester, title: p8A, option: 'A');

        await answerWith(tester, title: p10A, option: 'A');

        expect(openChatOf(tester), DecisionsPage.brief.id);
      });

      testWidgets("when you answer A, and then P10's A, "
          'then the panel shows P3.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerWith(tester, title: p8A, option: 'A');

        await answerWith(tester, title: p10A, option: 'A');

        expect(paneOf(DecisionsPage.p3.id), findsOneWidget);
      });

      testWidgets("when you answer A, and then P10's A, "
          'then a band over P3 says it is the one left in Brief.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerWith(tester, title: p8A, option: 'A');

        await answerWith(tester, title: p10A, option: 'A');

        expect(
          inPanel(
            find.text(
              'P10 answered with A, and it waits on Design pages. Next, the '
              'one left in Brief.',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you answer A, and then open P10 again, '
          'then no band says what you answered.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerWith(tester, title: p8A, option: 'A');
        await tester.tap(inPanel(find.text('Open P8')));
        await settle(tester);

        openDecision(tester, DecisionsPage.p10.id);
        await tester.pump();
        await settle(tester);

        expect(
          inPanel(find.textContaining('P8 answered with A')),
          findsNothing,
        );
      });

      testWidgets('when you answer A, '
          'then P10 starts faded out, below its place.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await answerUntil(
          tester,
          DecisionsPage.p10.id,
          title: p8A,
          option: 'A',
        );

        expect(riseOf(tester, DecisionsPage.p10.id), greaterThan(0));
        expect(opacityOf(tester, paneOf(DecisionsPage.p10.id)), lessThan(1));
      });

      testWidgets('when you answer A, '
          'then midway P10 is rising into its place as it fades in.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerUntil(
          tester,
          DecisionsPage.p10.id,
          title: p8A,
          option: 'A',
        );
        final start = riseOf(tester, DecisionsPage.p10.id);

        await tester.pump(midMotion);

        expect(
          riseOf(tester, DecisionsPage.p10.id),
          inExclusiveRange(0, start),
        );
        expect(
          opacityOf(tester, paneOf(DecisionsPage.p10.id)),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets('when you answer A, '
          "then within motion.md's limit P10 is in place.", (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerUntil(
          tester,
          DecisionsPage.p10.id,
          title: p8A,
          option: 'A',
        );

        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(riseOf(tester, DecisionsPage.p10.id), 0);
        expect(opacityOf(tester, paneOf(DecisionsPage.p10.id)), 1);
      });

      testWidgets('when you answer A with reduced motion, '
          'then P10 is in place in the next frame.', (tester) async {
        setReducedMotion(tester);
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerUntil(
          tester,
          DecisionsPage.p10.id,
          title: p8A,
          option: 'A',
        );

        await tester.pump();

        expect(riseOf(tester, DecisionsPage.p10.id), 0);
        expect(opacityOf(tester, paneOf(DecisionsPage.p10.id)), 1);
      });
    },
  );

  group('Given P8 the one decision waiting on you, in the side panel,', () {
    late FakeBackend backend;

    setUp(() => backend = backendWaiting([DecisionsPage.p8]));

    testWidgets('when you answer A, '
        'then the panel stays on P8, answered.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await answerWith(tester, title: p8A, option: 'A');

      expect(
        find.descendant(
          of: paneOf(DecisionsPage.p8.id),
          matching: find.text('Answered · waits on Design pages'),
        ),
        findsOneWidget,
      );
    });
  });

  group(
    "Given Observações's list check shown on its card in the chat and in the side panel, and P8 waiting on you in Design pages,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: [DecisionsPage.listCheck, DecisionsPage.p8],
          threads: {
            ChatState.observacoes.id: [DecisionsPage.listCheckCard],
          },
        ),
      );

      testWidgets('when Done is clicked on its card, '
          'then the panel shows P8.', (tester) async {
        await showOnCardAndPanel(tester, backend, DecisionsPage.listCheck);

        await tester.tap(
          find.descendant(
            of: find.byType(DecisionCardView),
            matching: find.text('Done'),
          ),
        );
        await settle(tester);

        expect(paneOf(DecisionsPage.p8.id), findsOneWidget);
      });
    },
  );

  group('Given P9 and P10 waiting on you on the decisions page, open at P9,', () {
    late FakeBackend backend;

    setUp(
      () => backend = PagesPage.backend(
        row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
        view: PagesPage.v2,
        questions: [PagesPage.p10, PagesPage.p9],
      ),
    );

    // Design pages' row in Needs you opens its oldest, the page, at P9.
    Future<void> showPageAtP9(WidgetTester tester) async {
      await startWithPage(tester, backend, FakePageWeb());
      await tester.tap(
        find.ancestor(
          of: find.text('Design pages · herdr'),
          matching: find.byType(NeedRow),
        ),
      );
      await letPageSettle(tester);
    }

    testWidgets('when you answer A, '
        'then the page shows P10 beside it.', (tester) async {
      await showPageAtP9(tester);

      await answerWith(
        tester,
        title: 'An overlay with its own instance',
        option: 'A',
      );

      expect(
        containerOf(tester).read(sidePanelProvider).pageShows,
        PageQuestionShows(PagesPage.p10.id),
      );
    });

    testWidgets(
      'when you answer A, '
      'then a band over P10 says what you answered and that it is the one left here.',
      (tester) async {
        await showPageAtP9(tester);

        await answerWith(
          tester,
          title: 'An overlay with its own instance',
          option: 'A',
        );

        expect(
          inPanel(find.text('P9 answered with A. Next here, the one left.')),
          findsOneWidget,
        );
      },
    );
  });
}
