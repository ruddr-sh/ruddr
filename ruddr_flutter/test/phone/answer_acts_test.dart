import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';

// Your answer on the phone is an act of yours, as on the desktop (A425):
// from the frame you give it, the screen passes on, the server held a
// while; one the server refuses says so over the next one (A425's answer
// 1).

void main() {
  readsSemantics();

  testWidgets(
    "Given P13 alone waiting on you in Design pages, on the phone's screen 360 wide, the server answering nothing, "
    'when you answer A and 10 s pass, '
    'then its app bar says it was answered and is on its way, as its card would (A425\'s answer 2; A426).',
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      );
      holdAnswers(backend);
      setWindowSize(tester, narrowPhone);
      await pumpApp(
        tester,
        backend: backend,
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);
      await openPhoneDecision(tester, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 1);

      await tester.tap(answerButton);
      await tester.pump();
      await tester.pump(Acts.wait);
      await tester.pump();

      expect(
        find.textContaining('answered, on its way', findRichText: true),
        findsOneWidget,
      );
    },
  );

  group(
    "Given P13, and P10 at 14:40 and P8 at 14:45 opened after it, waiting on you in Design pages, P13 on the phone's screen 360 wide, the server holding your answers,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            ...PhoneDecisionPage.p13Alone,
            DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 14, 45)),
            DecisionsPage.p10.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
          ],
        ),
      );

      testWidgets('when you answer A, '
          "then in the frame you answer it P8's screen stands in its place.", (
        tester,
      ) async {
        holdAnswers(backend);
        setWindowSize(tester, narrowPhone);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(DecisionsPage.drawnAt),
        );
        await readDecisions(tester);
        await openPhoneDecision(tester, PhoneDecisionPage.p13.id);
        await swipeToOption(tester, pages: 1);

        await tester.tap(answerButton);
        await tester.pump();

        expect(screenOf(DecisionsPage.p8.id), findsOneWidget);
      });

      testWidgets('when you answer A and the server refuses it, '
          "then a line over P8's question says P13 wasn't answered, and why.", (
        tester,
      ) async {
        final held = holdAnswers(backend);
        backend.refusals[PhoneDecisionPage.p13.id] = 'settled meanwhile';
        setWindowSize(tester, narrowPhone);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(DecisionsPage.drawnAt),
        );
        await readDecisions(tester);
        await openPhoneDecision(tester, PhoneDecisionPage.p13.id);
        await swipeToOption(tester, pages: 1);
        await tester.tap(answerButton);
        await tester.pump();

        held.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          find.descendant(
            of: screenOf(DecisionsPage.p8.id),
            matching: find.text("P13 wasn't answered · settled meanwhile"),
          ),
          findsOneWidget,
        );
      });
    },
  );
}
