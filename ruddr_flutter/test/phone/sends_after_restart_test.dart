import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import 'decision_press_test.dart' show screenAnswer;

// An answer you give on the phone with no connection goes by itself after
// Android ends Ruddr meanwhile, as it does with a phone in a pocket (A517;
// chat.md, *Your message shows as you send it*). What else you send does
// too, by the same pieces: `test/shell/sends_after_restart_test.dart`.

void main() {
  readsSemantics();

  group(
    'Given P13 answered on the phone with A and "As today." from A\'s page with no connection, and Ruddr ended on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.p13Alone,
        );
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await showPhoneDecision(
          tester,
          backend,
          PhoneDecisionPage.p13.id,
          overrides: cutOffStart(backend, sends: sends),
        );
        await deliver(tester);
        await settle(tester);
      }

      Future<void> answerAndEnd(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await deliver(tester);
        await swipeToOption(tester, pages: 1);
        await tester.enterText(decisionField, 'As today.');
        await tester.pump();
        await tester.tap(screenAnswer);
        await settle(tester);
        await closeWindow(tester);
      }

      /// The answers the server took: what each picks, and its words.
      List<(String, String?)> taken() => [
        for (final (_, entry) in backend.decided)
          if (entry.kind == DecisionEntryKind.answer)
            (entry.options.join(', '), entry.text),
      ];

      String boxWords(WidgetTester tester) =>
          tester.widget<EditableText>(decisionField).controller.text;

      testWidgets('when it starts again with the server still out of reach, '
          'then under its title it says it was answered and is on its way.', (
        tester,
      ) async {
        await answerAndEnd(tester);

        await open(tester);

        expect(
          onDecision(find.textContaining('on its way', findRichText: true)),
          findsOneWidget,
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server has the one answer, of A, with its words.', (
        tester,
      ) async {
        await answerAndEnd(tester);
        reachAgain(backend);

        await open(tester);

        expect(taken(), [('A', 'As today.')]);
      });

      testWidgets(
        'when it starts again with the server there, which refuses it as settled meanwhile, '
        'then its words are back in its box, with why under it.',
        (tester) async {
          await answerAndEnd(tester);
          backend.refusals[PhoneDecisionPage.p13.id] = 'P13 is settled already';
          reachAgain(backend);

          await open(tester);

          expect(
            (
              words: boxWords(tester),
              why: onDecision(
                find.text('Not sent · P13 is settled already'),
              ).evaluate().length,
            ),
            (words: 'As today.', why: 1),
          );
        },
      );

      testWidgets(
        'when it starts again a day later with the server there, '
        'then the server took none, and its words are back in its box, which says that it waited over a day.',
        (tester) async {
          await answerAndEnd(tester);
          sends.waitADay();
          reachAgain(backend);

          await open(tester);

          expect(
            (
              taken: taken().length,
              words: boxWords(tester),
              why: onDecision(
                find.text('Not sent · It waited over a day.'),
              ).evaluate().length,
            ),
            (taken: 0, words: 'As today.', why: 1),
          );
        },
      );
    },
  );
}
