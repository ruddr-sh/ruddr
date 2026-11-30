import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';

// Done and Answer take your press in its own frame on the phone too (the
// owner, 2026-11-21; L197): the sheet's Answer and a check's Done read as
// taken in the frame you tap them and take no other tap until the server
// takes the answer or refuses it.

/// Opens P13 from its card in Design pages' chat, chooses A and raises the
/// answer sheet.
Future<void> openP13AndChooseA(WidgetTester tester, FakeBackend backend) async {
  await showHome(tester, backend);
  await showChat(tester, DecisionsPage.designPages.id);
  await tapAndSettle(tester, find.text('Open decision'));
  await chooseOn(tester, option: 'A', pages: 1);
}

/// The answer sheet's Answer.
final sheetAnswer = inSheet(find.widgetWithText(Button, 'Answer'));

/// The check's Done on its screen.
final screenDone = onDecision(find.widgetWithText(Button, 'Done'));

/// Whether [button] takes a press.
bool takesPress(WidgetTester tester, Finder button) =>
    tester.widget<Button>(button).onPressed != null;

/// How many of your notes and answers to decision [decision] the server
/// took.
int takenFor(FakeBackend backend, DecisionId decision) =>
    backend.decided.where((each) => each.$1 == decision).length;

void main() {
  group(
    "Given Design pages' chat on the phone, P13's card in it, P13 the one decision waiting on you, "
    'and the server slow to take answers,',
    () {
      late FakeBackend backend;
      late Completer<void> takes;

      setUp(() {
        // Sync, as it is made outside the test's clock: it hands on as it
        // completes.
        takes = Completer.sync();
        backend = PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.p13Alone,
          threads: {
            DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
          },
        )..decidedAfter = takes.future;
      });

      testWidgets('when you open P13 from its card, choose A and tap Answer, '
          'then in the next frame Answer reads as taken, taking no tap.', (
        tester,
      ) async {
        await openP13AndChooseA(tester, backend);

        await tester.tap(sheetAnswer);
        await tester.pump();

        expect(takesPress(tester, sheetAnswer), isFalse);
      });

      testWidgets(
        'when you open P13 from its card, choose A, tap Answer twice and the server takes it, '
        'then the server took the one answer.',
        (tester) async {
          await openP13AndChooseA(tester, backend);
          final answer = tester.getCenter(sheetAnswer);

          await tester.tapAt(answer);
          await tester.pump();
          await tester.tapAt(answer);
          await tester.pump();
          takes.complete();
          await tester.pump();
          await settle(tester);

          expect(takenFor(backend, PhoneDecisionPage.p13.id), 1);
        },
      );
    },
  );

  group("Given the screen of Observações's screen check, on the phone, "
      'and the server slow to take answers,', () {
    late FakeBackend backend;
    late Completer<void> takes;

    setUp(() {
      // Sync, as it is made outside the test's clock: it hands on as it
      // completes.
      takes = Completer.sync();
      backend = PhoneDecisionPage.backend(
        decisions: [DecisionsPage.screenCheck],
      )..decidedAfter = takes.future;
    });

    testWidgets('when you tap Done, '
        'then in the next frame Done reads as taken, taking no tap.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, DecisionsPage.screenCheck.id);

      await tester.tap(screenDone);
      await tester.pump();

      expect(takesPress(tester, screenDone), isFalse);
    });
  });
}
