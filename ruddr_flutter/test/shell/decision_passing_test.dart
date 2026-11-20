import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show decisionsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/decisions_view.dart' show showDecisionsView;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';

// How the side panel passes on as you answer, in round 2 of design page 2
// (round2.html, p2), with a band for what you answered: to the next one on
// you where you opened it, Not blocking ones included (navigation.md,
// *Your answer passes on where you opened it*; A80): a page's next question
// on the page, the next one the chat opened after it in the chat, older
// ones too in the project; with none left there, it stays.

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

/// Starts the desktop on [backend], shows [decision]'s chat, with its card
/// where the chat's thread holds one, and opens [decision] in the chat's
/// side panel.
Future<void> showInChatAndPanel(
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

/// Starts the desktop on [backend], opens [decision]'s project's Decisions
/// view, and opens [decision] in its side panel beside the view.
Future<void> showInDecisionsView(
  WidgetTester tester,
  FakeBackend backend,
  Decision decision,
) async {
  await showDecisionsView(tester, backend, decision.project);
  openDecision(tester, decision.id);
  await tester.pump();
  await settle(tester);
}

const p8A = 'Docked, with Pop out';
const p10A = "Windows' CPU and RAM, C:'s free space";
const p17A = "What's new and needs your move";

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
          'then the panel stays on P10, answered.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerWith(tester, title: p8A, option: 'A');

        await answerWith(tester, title: p10A, option: 'A');

        expect(
          find.descendant(
            of: paneOf(DecisionsPage.p10.id),
            matching: find.text('Answered · waits on Design pages'),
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

    testWidgets(
      'when you pick A, write As drawn. in its field and click Answer A, '
      'then its field still takes your keys.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await tester.tap(inPanel(find.text(p8A)));
        await settle(tester);
        await tester.showKeyboard(decisionWords);
        await tester.enterText(decisionWords, 'As drawn.');
        await tester.pump();

        await clickFoot(tester, 'Answer A');
        await settle(tester);

        expect(
          tester.widget<EditableText>(decisionWords).focusNode.hasFocus,
          isTrue,
        );
      },
    );

    testWidgets('when you write Keep the bar. in its field and click Send, '
        'then its field still takes your keys.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await tester.showKeyboard(decisionWords);
      await tester.enterText(decisionWords, 'Keep the bar.');
      await tester.pump();

      await clickFoot(tester, 'Send');
      await settle(tester);

      expect(
        tester.widget<EditableText>(decisionWords).focusNode.hasFocus,
        isTrue,
      );
    });
  });

  group(
    "Given Observações's list check shown on its card in the chat and in the side panel, its sort order, Not blocking, on you too, and P8 waiting on you in Design pages,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: [
            DecisionsPage.listCheck,
            DecisionsPage.sortOrder,
            DecisionsPage.p8,
          ],
          threads: {
            ChatState.observacoes.id: [DecisionsPage.listCheckCard],
          },
        ),
      );

      testWidgets('when Done is clicked on its card, '
          'then the panel shows the sort order.', (tester) async {
        await showInChatAndPanel(tester, backend, DecisionsPage.listCheck);

        await tester.tap(
          find.descendant(
            of: find.byType(DecisionCardView),
            matching: find.text('Done'),
          ),
        );
        await settle(tester);

        expect(paneOf(DecisionsPage.sortOrder.id), findsOneWidget);
      });
    },
  );

  group(
    'Given P8 and P10 waiting on you in Design pages, and P17, Not blocking, on you there too, P8 in its side panel,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWaiting([
          DecisionsPage.p8,
          DecisionsPage.p10,
          DecisionsPage.p17,
        ]),
      );

      testWidgets(
        'when you answer A, '
        'then a band over P10 says what you answered and that it is the oldest of the 2 left here.',
        (tester) async {
          await showInChatAndPanel(tester, backend, DecisionsPage.p8);

          await answerWith(tester, title: p8A, option: 'A');

          expect(
            inPanel(
              find.text(
                'P8 answered with A, and it waits on Design pages. Next, the '
                'oldest of the 2 left here.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets("when you answer A, and then P10's A, "
          'then the panel shows P17.', (tester) async {
        await showInChatAndPanel(tester, backend, DecisionsPage.p8);
        await answerWith(tester, title: p8A, option: 'A');

        await answerWith(tester, title: p10A, option: 'A');

        expect(paneOf(DecisionsPage.p17.id), findsOneWidget);
      });
    },
  );

  group(
    'Given P8 and P10 waiting on you in Design pages, and P17, Not blocking, on you there too, opened in that order, P10 opened from the chat in its side panel,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWaiting([
          DecisionsPage.p8,
          DecisionsPage.p10,
          DecisionsPage.p17,
        ]),
      );

      testWidgets('when you answer A, '
          'then the panel shows P17.', (tester) async {
        await showInChatAndPanel(tester, backend, DecisionsPage.p10);

        await answerWith(tester, title: p10A, option: 'A');

        expect(paneOf(DecisionsPage.p17.id), findsOneWidget);
      });

      testWidgets(
        'when you answer A, '
        'then a band over P17 says what you answered and that it is the one left here.',
        (tester) async {
          await showInChatAndPanel(tester, backend, DecisionsPage.p10);

          await answerWith(tester, title: p10A, option: 'A');

          expect(
            inPanel(
              find.text(
                'P10 answered with A, and it waits on Design pages. Next, the '
                'one left here.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you answer A, and then P17's A, "
        'then the panel stays on P17, answered, with P8 still waiting on you.',
        (tester) async {
          await showInChatAndPanel(tester, backend, DecisionsPage.p10);
          await answerWith(tester, title: p10A, option: 'A');

          await answerWith(tester, title: p17A, option: 'A');

          expect(
            (
              p17: find
                  .descendant(
                    of: paneOf(DecisionsPage.p17.id),
                    matching: find.text('Answered · waits on Design pages'),
                  )
                  .evaluate()
                  .length,
              p8: containerOf(tester)
                  .read(decisionsProvider)
                  .value
                  ?.firstWhere((each) => each.id == DecisionsPage.p8.id)
                  .onYou,
            ),
            (p17: 1, p8: true),
          );
        },
      );
    },
  );

  group(
    "Given P8 and P10 waiting on you in herdr's Decisions view, opened in that order, P10 in its side panel,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWaiting([DecisionsPage.p8, DecisionsPage.p10]),
      );

      testWidgets('when you answer A, '
          "then P8 shows beside herdr's Decisions view.", (tester) async {
        await showInDecisionsView(tester, backend, DecisionsPage.p10);

        await answerWith(tester, title: p10A, option: 'A');

        expect(find.byType(ProjectDecisions), findsOneWidget);
        expect(paneOf(DecisionsPage.p8.id), findsOneWidget);
      });
    },
  );

  group(
    'Given P8 the one decision on you in Design pages, and P3 waiting on you in Brief, P8 in Design pages\' side panel,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWaiting([DecisionsPage.p3, DecisionsPage.p8]),
      );

      testWidgets('when you answer A, '
          'then the panel stays on P8, answered.', (tester) async {
        await showInChatAndPanel(tester, backend, DecisionsPage.p8);

        await answerWith(tester, title: p8A, option: 'A');

        expect(
          find.descendant(
            of: paneOf(DecisionsPage.p8.id),
            matching: find.text('Answered · waits on Design pages'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you answer A, '
          'then Design pages stays open.', (tester) async {
        await showInChatAndPanel(tester, backend, DecisionsPage.p8);

        await answerWith(tester, title: p8A, option: 'A');

        expect(openChatOf(tester), DecisionsPage.designPages.id);
      });
    },
  );

  group(
    "Given P8 in herdr's Decisions view's side panel, P3 waiting on you in herdr's Brief, and Search's waiting on you in Larch,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWaiting([
          DecisionsPage.p3,
          DecisionsPage.search,
          DecisionsPage.p8,
        ]),
      );

      testWidgets('when you answer A, '
          "then P3 shows beside herdr's Decisions view.", (tester) async {
        await showInDecisionsView(tester, backend, DecisionsPage.p8);

        await answerWith(tester, title: p8A, option: 'A');

        expect(find.byType(ProjectDecisions), findsOneWidget);
        expect(paneOf(DecisionsPage.p3.id), findsOneWidget);
      });

      testWidgets('when you answer A, and then click Open P8, '
          "then P8 shows beside herdr's Decisions view.", (tester) async {
        await showInDecisionsView(tester, backend, DecisionsPage.p8);
        await answerWith(tester, title: p8A, option: 'A');

        await tester.tap(inPanel(find.text('Open P8')));
        await settle(tester);

        expect(find.byType(ProjectDecisions), findsOneWidget);
        expect(paneOf(DecisionsPage.p8.id), findsOneWidget);
      });
    },
  );

  group(
    "Given P8 the one decision on you in herdr, in its Decisions view's side panel, and Search's waiting on you in Larch,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = backendWaiting([DecisionsPage.search, DecisionsPage.p8]),
      );

      testWidgets('when you answer A, '
          'then the panel stays on P8, answered.', (tester) async {
        await showInDecisionsView(tester, backend, DecisionsPage.p8);

        await answerWith(tester, title: p8A, option: 'A');

        expect(
          find.descendant(
            of: paneOf(DecisionsPage.p8.id),
            matching: find.text('Answered · waits on Design pages'),
          ),
          findsOneWidget,
        );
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

  group(
    'Given P9 and P10 waiting on you on the decisions page, opened in that order, open at P10,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p10, PagesPage.p9],
        ),
      );

      testWidgets('when you answer A, '
          'then the page shows P9 beside it.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        openDecision(tester, PagesPage.p10.id);
        await letPageSettle(tester);

        await answerWith(tester, title: 'Every built decision', option: 'A');

        expect(
          containerOf(tester).read(sidePanelProvider).pageShows,
          PageQuestionShows(PagesPage.p9.id),
        );
      });
    },
  );

  group(
    'Given P9 waiting on you and P10, Not blocking, on you on the decisions page, open at P9,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [
            PagesPage.p10.copyWith(state: DecisionState.notBlocking),
            PagesPage.p9,
          ],
        ),
      );

      testWidgets('when you answer A, '
          'then the page shows P10 beside it.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        openDecision(tester, PagesPage.p9.id);
        await letPageSettle(tester);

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
    },
  );
}
