import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart' show DecisionsScreen;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import 'decision_passing_test.dart' show openFromNotification;

// On the phone, a decision's ← and Back go back to the screen it was
// opened from (the owner, 2026-11-19: "going back from a decision opened
// from the chat or a notification should go back to the chat, not the
// decisions panel"; L175): its chat's decisions when picked from them, the
// chat from its card or a notification, a project's Decisions from it; and
// the one an answer passes on to, the same way.

/// Presses Android's Back, and waits out what it moves.
Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

void main() {
  testWidgets(
    "Given P13 waiting on you in Design pages, and its call in a notification on the phone, "
    "when the notification is tapped and then Android's Back, "
    "then Design pages' chat shows, with no decisions over it.",
    (tester) async {
      await openFromNotification(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );

      await pressBack(tester);

      expect(find.byType(DecisionScreen), findsNothing);
      expect(find.byType(DecisionsScreen), findsNothing);
      expect(
        tester.widget<ChatScreen>(find.byType(ChatScreen)).chat.id,
        DecisionsPage.designPages.id,
      );
    },
  );

  group('Given Design pages open on the phone, P8 waiting on you,', () {
    late FakeBackend backend;

    setUp(() => backend = KestrelPages.backend());

    Future<void> pickP8(WidgetTester tester) async {
      await startPhoneWithPage(tester, backend, FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await goThrough(tester, PanelKind.decisions);
      await tapAndSettle(
        tester,
        find.descendant(
          of: find.byType(DecisionsScreen),
          matching: find.text('P8'),
        ),
      );
    }

    testWidgets(
      "when its Decisions is tapped, P8's row and then Android's Back, "
      "then Design pages' decisions show in P8's place.",
      (tester) async {
        await pickP8(tester);

        await pressBack(tester);

        expect(find.byType(DecisionScreen), findsNothing);
        expect(
          tester.widget<DecisionsScreen>(find.byType(DecisionsScreen)).chat,
          PagesPage.chat.id,
        );
      },
    );

    testWidgets("when its Decisions is tapped, P8's row and then P8's ←, "
        "then Design pages' decisions show in P8's place.", (tester) async {
      await pickP8(tester);

      await tapAndSettle(tester, onDecision(findGlyph(Glyphs.back)));

      expect(find.byType(DecisionScreen), findsNothing);
      expect(
        tester.widget<DecisionsScreen>(find.byType(DecisionsScreen)).chat,
        PagesPage.chat.id,
      );
    });
  });

  testWidgets("Given kestrel's Decisions open on the phone, "
      "when P8's row is tapped and then Android's Back, "
      "then kestrel's Decisions shows in P8's place.", (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);
    await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);
    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(ProjectDecisions),
        matching: find.text('P8'),
      ),
    );

    await pressBack(tester);

    expect(find.byType(DecisionScreen), findsNothing);
    expect(find.byType(ProjectDecisions), findsOneWidget);
  });

  group(
    "Given Design pages' chat on the phone, P13's card in it, and P8 opened after P13 at 14:40, both waiting on you there,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            ...PhoneDecisionPage.p13Alone,
            DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
          ],
          threads: {
            DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
          },
        ),
      );

      Future<void> answerP13FromItsCard(WidgetTester tester) async {
        await showHome(tester, backend);
        await showChat(tester, DecisionsPage.designPages.id);
        await tapAndSettle(tester, find.text('Open decision'));
        await chooseOn(tester, option: 'A', pages: 1);
        await tapAndSettle(tester, inSheet(find.text('Answer')));
      }

      testWidgets('when you tap Open decision and answer A, '
          "then P8's screen shows in P13's place.", (tester) async {
        await answerP13FromItsCard(tester);

        expect(screenOf(DecisionsPage.p8.id), findsOneWidget);
      });

      testWidgets(
        "when you tap Open decision, answer A and then Android's Back on P8's screen, "
        "then Design pages' chat shows, with no decisions over it.",
        (tester) async {
          await answerP13FromItsCard(tester);

          await pressBack(tester);

          expect(find.byType(DecisionScreen), findsNothing);
          expect(find.byType(DecisionsScreen), findsNothing);
          expect(
            tester.widget<ChatScreen>(find.byType(ChatScreen)).chat.id,
            DecisionsPage.designPages.id,
          );
        },
      );
    },
  );
}
