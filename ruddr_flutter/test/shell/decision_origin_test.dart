import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_history.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'call_notifications_test.dart'
    show callIn, screenCheck, readSearchBehind;
import 'decision_passing_test.dart' show answerWith, p8A, paneOf;
import 'up_one_level_test.dart'
    show
        decisionBack,
        decisionsList,
        openChatOf,
        openP8FromItsCard,
        pressEscape,
        sidePanel;

// A decision goes back where it was opened from, by its ‹ and Escape (the
// owner, 2026-11-19: "going back from a decision opened from the chat or a
// notification should go back to the chat, not the decisions panel. The
// decision panel should be the destination when the decision was opened
// from there"; L175): picked from the chat's Decisions, to that list; from
// the chat, its card or Needs you, or a notification, to the chat, the
// panel closing; from a project's Decisions, to it. The one an answer
// passes on to goes back the same way, and ‹'s tip says where.

/// Clicks Decisions in the chat's header, then P8's row in its list, and
/// waits out what it moves.
Future<void> pickP8FromDecisions(WidgetTester tester) async {
  await goThrough(tester, PanelKind.decisions);
  await tester.tap(
    find.descendant(of: decisionsList, matching: find.text('P8')),
  );
  await letPageSettle(tester);
}

/// The card state's backend with P8's card in Design pages' thread, and
/// P8 and P10 waiting on you there, P10 opened after P8, telling the time
/// of what it takes as 14:41.
FakeBackend p8ThenP10() => DecisionsPage.backend(
  decisions: [
    DecisionsPage.observacoesQuestion,
    DecisionsPage.screenCheck,
    DecisionsPage.p8,
    DecisionsPage.p10.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
  ],
  threads: {DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread},
  clock: Clock.fixed(DateTime(2026, 11, 6, 14, 41)),
);

/// Starts the desktop on [backend] and shows Design pages' chat.
Future<void> showDesignPages(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
  await showChat(tester, DecisionsPage.designPages.id);
}

void main() {
  group(
    "Given Design pages holding the decisions page, with P9 waiting on you on it, and P8's card in its thread, P8 waiting on you,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend(lines: [DecisionsPage.p8Card]);
      });

      testWidgets(
        'when P8 is picked from Decisions and then its back arrow is clicked, '
        "then the panel lists Design pages' decisions in P8's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8FromDecisions(tester);

          await tester.tap(decisionBack);
          await letPageSettle(tester);

          expect(decisionsList, findsOneWidget);
          expect(find.byType(DecisionPane), findsNothing);
        },
      );

      testWidgets('when P8 is picked from Decisions, '
          'then its back arrow says Back to Decisions.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await pickP8FromDecisions(tester);

        expect(
          tester.widget<BackButtonGhost>(decisionBack).label,
          'Back to Decisions',
        );
      });

      testWidgets(
        'when P8 is picked from Decisions, its history opens and Escape is pressed twice, '
        "then the panel lists Design pages' decisions in P8's place.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await pickP8FromDecisions(tester);
          await clickHistory(tester);

          await pressEscape(tester);
          await pressEscape(tester);

          expect(decisionsList, findsOneWidget);
          expect(find.byType(DecisionHistory), findsNothing);
        },
      );

      testWidgets(
        "when P8's Open decision is clicked, its history opens and Escape is pressed twice, "
        'then the panel closes, the chat showing.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openP8FromItsCard(tester);
          await clickHistory(tester);

          await pressEscape(tester);
          await pressEscape(tester);

          expect(sidePanel, findsNothing);
          expect(openChatOf(tester), DecisionsPage.designPages.id);
        },
      );

      testWidgets(
        'when Decisions is clicked, and then P8\'s Open decision on its card and P8\'s back arrow, '
        'then the panel closes, the chat showing.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await goThrough(tester, PanelKind.decisions);
          await openP8FromItsCard(tester);

          await tester.tap(decisionBack);
          await letPageSettle(tester);

          expect(sidePanel, findsNothing);
        },
      );
    },
  );

  group(
    "Given P8's card in Design pages' thread, and P8 and P10 waiting on you there, P10 opened after P8,",
    () {
      late FakeBackend backend;

      setUp(() => backend = p8ThenP10());

      testWidgets(
        "when P8's Open decision is clicked, A answered and P10's back arrow clicked, "
        'then the panel closes, the chat showing.',
        (tester) async {
          await showDesignPages(tester, backend);
          await openP8FromItsCard(tester);
          await answerWith(tester, title: p8A, option: 'A');

          await tester.tap(inPanel(find.byType(BackButtonGhost)));
          await letPageSettle(tester);

          expect(sidePanel, findsNothing);
          expect(openChatOf(tester), DecisionsPage.designPages.id);
        },
      );

      testWidgets("when P8's Open decision is clicked and A answered, "
          "then P10 shows, its back arrow saying Back to Design pages.", (
        tester,
      ) async {
        await showDesignPages(tester, backend);
        await openP8FromItsCard(tester);

        await answerWith(tester, title: p8A, option: 'A');

        expect(paneOf(DecisionsPage.p10.id), findsOneWidget);
        expect(
          tester.widget<BackButtonGhost>(decisionBack).label,
          'Back to Design pages',
        );
      });

      testWidgets(
        "when P8 is picked from Decisions, A answered and P10's back arrow clicked, "
        "then the panel lists Design pages' decisions in P10's place.",
        (tester) async {
          await showDesignPages(tester, backend);
          await pickP8FromDecisions(tester);
          await answerWith(tester, title: p8A, option: 'A');

          await tester.tap(decisionBack);
          await letPageSettle(tester);

          expect(decisionsList, findsOneWidget);
          expect(find.byType(DecisionPane), findsNothing);
        },
      );

      testWidgets(
        "when P8 is picked from Decisions, A answered, Open P8 clicked on P10's band and P8's back arrow, "
        "then the panel lists Design pages' decisions in P8's place.",
        (tester) async {
          await showDesignPages(tester, backend);
          await pickP8FromDecisions(tester);
          await answerWith(tester, title: p8A, option: 'A');
          await tester.tap(inPanel(find.text('Open P8')));
          await letPageSettle(tester);

          await tester.tap(decisionBack);
          await letPageSettle(tester);

          expect(decisionsList, findsOneWidget);
          expect(find.byType(DecisionPane), findsNothing);
        },
      );
    },
  );

  group("Given Observações's check in a Windows notification,", () {
    late FakeBackend backend;
    late FakeNotifications notifications;

    setUp(() {
      backend = callsBackend();
      notifications = FakeNotifications();
    });

    Future<void> openTheNotification(WidgetTester tester) async {
      await readSearchBehind(
        tester,
        backend,
        frame: FakeFrame(focused: false),
        notifications: notifications,
      );
      await callIn(tester, backend, screenCheck);
      notifications.open(screenCheck);
      await letPageSettle(tester);
    }

    testWidgets("when you open it and then the check's back arrow, "
        "then the panel closes, Observações's chat showing.", (tester) async {
      await openTheNotification(tester);

      await tester.tap(decisionBack);
      await letPageSettle(tester);

      expect(sidePanel, findsNothing);
      expect(openChatOf(tester), ChatState.observacoes.id);
    });

    testWidgets('when you open it and press Escape, '
        "then the panel closes, Observações's chat showing.", (tester) async {
      await openTheNotification(tester);

      await pressEscape(tester);

      expect(sidePanel, findsNothing);
      expect(openChatOf(tester), ChatState.observacoes.id);
    });

    testWidgets('when you open it, '
        "then the check's back arrow says Back to Observações.", (
      tester,
    ) async {
      await openTheNotification(tester);

      expect(
        tester.widget<BackButtonGhost>(decisionBack).label,
        'Back to Observações',
      );
    });
  });

  group("Given kestrel's Decisions in Projects,", () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    Future<void> pickP8(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await showProject(
        tester,
        Projects.kestrel.id,
        page: ProjectPage.decisions,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ProjectDecisions),
          matching: find.text('P8'),
        ),
      );
      await letPageSettle(tester);
    }

    testWidgets("when P8's row is clicked and then P8's back arrow, "
        "then the panel closes, kestrel's Decisions showing.", (tester) async {
      await pickP8(tester);

      await tester.tap(decisionBack);
      await letPageSettle(tester);

      expect(sidePanel, findsNothing);
      expect(find.byType(ProjectDecisions), findsOneWidget);
    });

    testWidgets("when P8's row is clicked, "
        "then P8's back arrow says Back to Decisions.", (tester) async {
      await pickP8(tester);

      expect(
        tester.widget<BackButtonGhost>(decisionBack).label,
        'Back to Decisions',
      );
    });
  });
}
