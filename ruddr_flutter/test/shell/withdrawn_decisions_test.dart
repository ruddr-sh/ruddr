import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/focus.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import 'decisions_rail_test.dart' show rowsUnder;

// A decision its agent withdrew, opened by mistake (S83's app half, A72):
// it reads Withdrawn, with its reason and its time, in the side panel, its
// thread, its card in the chat, the Decisions view and on the phone, and
// leaves Needs you and Not blocking.

/// The reason P8's agent gives as it withdraws it.
const p8Reason = 'Opened twice: P7 asks where the window goes.';

/// When P8's agent withdraws it.
final at1433 = DateTime(2026, 11, 6, 14, 33);

/// The pill of the panel's decision that reads [words].
Finder panelPill(String words) =>
    inPanel(find.widgetWithText(DecisionPill, words));

/// The line of the panel's decision's thread that says [what].
Finder threadLine(String what) =>
    inThread(find.widgetWithText(InfoLineRow, what));

/// The first of [words] that reads [first], and the one after it.
List<String> wordsAfter(List<String> words, String first) =>
    words.skipWhile((each) => each != first).take(2).toList();

/// What [finder] finds in Design pages' card of P8.
Finder inCard(Finder finder) =>
    find.descendant(of: find.byType(DecisionCardView), matching: finder);

void main() {
  readsSemantics();

  group('Given P8 waiting on you, open in the side panel,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    Future<void> withdrawP8(
      WidgetTester tester, {
      required String? reason,
    }) async {
      agentWithdraws(
        backend,
        DecisionsPage.p8,
        view: DecisionsPage.p8View,
        reason: reason,
        at: at1433,
      );
      await deliver(tester);
      await settle(tester);
    }

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        'then the panel still shows it, its pill reading Withdrawn.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await withdrawP8(tester, reason: p8Reason);

      expect(
        (
          inPanel(find.text(DecisionsPage.p8Question)).evaluate().length,
          panelPill('Withdrawn').evaluate().length,
        ),
        (1, 1),
      );
    });

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        'then its band says Withdrawn at 14:33, with the reason under it.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await withdrawP8(tester, reason: p8Reason);

      expect(
        wordsAfter(
          wordsIn(tester, find.byType(DecisionPane)),
          'Withdrawn at 14:33',
        ),
        ['Withdrawn at 14:33', p8Reason],
      );
    });

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        'then its field stays, asking for a note that reopens it (A383).', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await withdrawP8(tester, reason: p8Reason);

      expect(inFoot(find.text('Write to reopen it')), findsOneWidget);
    });

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        'then its thread ends with Withdrawn and the reason.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await withdrawP8(tester, reason: p8Reason);

      expect(wordsIn(tester, threadLine('Withdrawn')), ['Withdrawn', p8Reason]);
    });

    testWidgets('when its page drops it at 14:33, giving no reason, '
        'then its thread ends with Withdrawn with its page.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await withdrawP8(tester, reason: null);

      expect(threadLine('Withdrawn with its page'), findsOneWidget);
    });

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        "then Design pages' row no longer counts it, gold 1 before.", (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      final before = countsOn(tester, 'Design pages');

      await withdrawP8(tester, reason: p8Reason);

      expect(
        (
          before: before,
          rows: chatRowOf('Design pages').evaluate().length,
          after: countsOn(tester, 'Design pages'),
        ),
        (before: 'gold 1', rows: 1, after: ''),
      );
    });
  });

  group("Given Design pages' thread with P8's card, P8 waiting on you,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
        },
      ),
    );

    Future<void> showCard(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);
    }

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        'then its card reads Withdrawn.', (tester) async {
      await showCard(tester);

      agentWithdraws(
        backend,
        DecisionsPage.p8,
        view: DecisionsPage.p8View,
        reason: p8Reason,
        at: at1433,
      );
      await deliver(tester);
      await settle(tester);

      expect(
        inCard(find.widgetWithText(DecisionPill, 'Withdrawn')),
        findsOneWidget,
      );
    });

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        'then its card has no Open decision.', (tester) async {
      await showCard(tester);

      agentWithdraws(
        backend,
        DecisionsPage.p8,
        view: DecisionsPage.p8View,
        reason: p8Reason,
        at: at1433,
      );
      await deliver(tester);
      await settle(tester);

      expect(
        inCard(find.widgetWithText(Button, 'Open decision')),
        findsNothing,
      );
    });

    testWidgets('when its agent withdraws it at 14:33 with its reason, '
        'then midway its options are folding away, as a settled one\'s do.', (
      tester,
    ) async {
      await showCard(tester);
      final options = inCard(find.text('Docked, with Pop out'));
      final open = foldShown(tester, options);

      agentWithdraws(
        backend,
        DecisionsPage.p8,
        view: DecisionsPage.p8View,
        reason: p8Reason,
        at: at1433,
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(foldShown(tester, options), inExclusiveRange(0, open));
    });
  });

  testWidgets(
    "Given Observações's question going on with A and its check, in Focus's Not blocking, "
    "when its agent withdraws the question at 14:33 with its reason, "
    "then Not blocking's row has the check alone.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = DecisionsPage.backend();
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await lookThrough(tester, 'Focus');

      agentWithdraws(
        backend,
        DecisionsPage.observacoesQuestion,
        view: DecisionsPage.observacoesQuestionView,
        reason: 'The screen check covers it.',
        at: at1433,
      );
      await deliver(tester);
      await settle(tester);

      expect(rowsUnder(tester, 'NOT BLOCKING'), [
        'Observações | 25 min | Waiting for your answer. | ring 1',
      ]);
    },
  );

  group(
    "Given Larch's Decisions view, its Home P1 withdrawn at 14:33 with its agent's reason,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsView.backend(
          decisions: [
            DecisionsView.field,
            DecisionsView.rows,
            DecisionsView.spacing.copyWith(
              state: DecisionState.withdrawn,
              withdrawnAt: at1433,
              withdrawnReason: 'Header spacing moves to the theme.\nSee P4.',
            ),
            DecisionsView.search,
          ],
        ),
      );

      testWidgets('when it shows, '
          'then its header counts it withdrawn.', (tester) async {
        await showDecisionsView(
          tester,
          backend,
          Projects.larch.id,
          clock: drawingClock(DecisionsPage.drawnAt),
        );

        expect(
          find.descendant(
            of: find.byType(ProjectPageView),
            matching: find.text(
              'Larch · 1 wait on you · 2 built · 1 withdrawn',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its Home topic is opened under Settled, '
        "then P1's row says it was withdrawn, with its reason's first line.",
        (tester) async {
          await showDecisionsView(
            tester,
            backend,
            Projects.larch.id,
            clock: drawingClock(DecisionsPage.drawnAt),
          );

          await clickRow(tester, 'Home');

          expect(
            inRow(
              'P1. Home: header spacing',
              find.text('withdrawn · Header spacing moves to the theme.'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group("Given P13's own screen on the phone, P13 waiting on you,", () {
    late FakeBackend backend;

    setUp(() => backend = PhoneDecisionPage.backend());

    testWidgets(
      'when its agent withdraws it at 14:33 with its reason, '
      'then its band, over its question, says Withdrawn at 14:33, with the reason under it.',
      (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        agentWithdraws(
          backend,
          PhoneDecisionPage.p13,
          view: PhoneDecisionPage.p13View,
          reason: 'Opened twice: P12 asks it.',
          at: at1433,
        );
        await deliver(tester);
        await settle(tester);

        expect(
          wordsIn(
            tester,
            find.byType(DecisionScreen),
          ).skipWhile((words) => words != 'Withdrawn at 14:33').take(3),
          [
            'Withdrawn at 14:33',
            'Opened twice: P12 asks it.',
            PhoneDecisionPage.p13Question,
          ],
        );
      },
    );
  });
}
