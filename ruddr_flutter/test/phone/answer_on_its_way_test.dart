import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../shell/answer_on_its_way_test.dart' show atEachFrame, backAfter;
import '../shell/page_notes_test.dart' show drawnAt;
import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show agentWithdraws;
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import 'decision_press_test.dart' show screenAnswer, screenDone;

// On the phone too, an answer or a note you send as the connection comes
// back is on its way until the server answers it (A568): the line under its
// title says so, and it stands in the thread on the question's page from
// the tap until the server takes it or refuses it, as the decision closes
// under it too.

/// What the decision's box holds.
String boxWords(WidgetTester tester) =>
    tester.widget<EditableText>(decisionField).controller.text;

/// What the decision's screen says is on its way, under its title.
final saysOnItsWay = onDecision(
  find.textContaining('on its way', findRichText: true),
);

void main() {
  readsSemantics();

  group(
    'Given P13 on its screen on the phone, answered with A and "As today." from A\'s page with no connection, the question\'s page shown again, and a server slow to answer,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.p13Alone,
        ),
      );

      /// What the server takes the answer after, once it completes.
      Future<Completer<void>> answerIt(WidgetTester tester) async {
        final held = holdAnswers(backend);
        await showPhoneDecision(
          tester,
          backend,
          PhoneDecisionPage.p13.id,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );
        cutOff(backend);
        await deliver(tester);
        await swipeToOption(tester, pages: 1);
        await tester.enterText(decisionField, 'As today.');
        await tester.pump();
        await tester.tap(screenAnswer);
        await tester.pump();
        await swipeRight(tester);
        return held;
      }

      testWidgets(
        'when the connection is back 0.2 s later, '
        'then under its title it still says it was answered and is on its way.',
        (tester) async {
          await answerIt(tester);

          await backAfter(tester, backend, const Duration(milliseconds: 200));

          expect(saysOnItsWay, findsOneWidget);
        },
      );

      testWidgets(
        'when the connection is back 1.5 s later, '
        'then under its title it still says it was answered and is on its way.',
        (tester) async {
          await answerIt(tester);

          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          expect(saysOnItsWay, findsOneWidget);
        },
      );

      testWidgets(
        'when the connection is back 5 s later, '
        'then under its title it still says it was answered and is on its way.',
        (tester) async {
          await answerIt(tester);

          await backAfter(tester, backend, const Duration(seconds: 5));

          expect(saysOnItsWay, findsOneWidget);
        },
      );

      testWidgets(
        'when the connection is back 1.5 s later and the server takes it, '
        'then the server has it once, and nothing says it is on its way.',
        (tester) async {
          final held = await answerIt(tester);

          await backAfter(tester, backend, const Duration(milliseconds: 1500));
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            [
              for (final (_, entry) in backend.decided)
                (entry.kind, entry.options.join(', '), entry.text),
            ],
            [(DecisionEntryKind.answer, 'A', 'As today.')],
          );
          expect(
            find.textContaining('on its way', findRichText: true),
            findsNothing,
          );
        },
      );

      testWidgets('when its agent withdraws it and the connection is back, '
          'then its words stand in its thread, dimmed, and its box is empty.', (
        tester,
      ) async {
        await answerIt(tester);

        agentWithdraws(
          backend,
          PhoneDecisionPage.p13,
          view: PhoneDecisionPage.p13View,
          reason: 'Asked twice.',
          at: DateTime(2026, 11, 6, 14, 41),
        );
        await backAfter(tester, backend, const Duration(milliseconds: 1500));

        expect(drawnAt(tester, wordsOnDecision('As today.')), PendingDim.dim);
        expect(boxWords(tester), '');
      });

      testWidgets('when its agent settles it on B and the connection is back, '
          'then its words stand in its thread, dimmed, and its box is empty.', (
        tester,
      ) async {
        await answerIt(tester);

        backend
          ..tellView(
            PhoneDecisionPage.p13.id,
            PhoneDecisionPage.p13View.copyWith(
              thread: [
                DecisionEntry(
                  kind: DecisionEntryKind.settle,
                  at: DateTime(2026, 11, 6, 14, 41),
                  options: const ['B'],
                ),
              ],
            ),
          )
          ..decisions = [
            PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
          ];
        await backAfter(tester, backend, const Duration(milliseconds: 1500));

        expect(drawnAt(tester, wordsOnDecision('As today.')), PendingDim.dim);
        expect(boxWords(tester), '');
      });

      testWidgets(
        'when its agent patches its context and the connection is back, '
        'then under its title it still says it was answered and is on its way.',
        (tester) async {
          await answerIt(tester);

          backend
            ..tellView(
              PhoneDecisionPage.p13.id,
              DecisionView(
                version: 2,
                blocks: [
                  for (final block in PhoneDecisionPage.p13View.blocks)
                    block.id == 'ctx'
                        ? const DecisionBlock(
                            id: 'ctx',
                            text: 'The phone does everything but deep review.',
                          )
                        : block,
                ],
                captures: PhoneDecisionPage.p13View.captures,
              ),
            )
            ..decisions = [PhoneDecisionPage.p13.copyWith(latestVersion: 2)];
          await backAfter(tester, backend, const Duration(milliseconds: 1500));

          expect(saysOnItsWay, findsOneWidget);
        },
      );

      testWidgets(
        'when its agent withdraws it, the connection is back and the server refuses it, '
        'then its words stood in its thread or its box at every frame, and end in its box, with why.',
        (tester) async {
          final held = await answerIt(tester);

          agentWithdraws(
            backend,
            PhoneDecisionPage.p13,
            view: PhoneDecisionPage.p13View,
            reason: 'Asked twice.',
            at: DateTime(2026, 11, 6, 14, 41),
          );
          backend.refusals[PhoneDecisionPage.p13.id] = 'shell/p13 is withdrawn';
          bool stands() =>
              boxWords(tester) == 'As today.' ||
              wordsOnDecision('As today.').evaluate().isNotEmpty;
          final stood = [...await atEachFrame(tester, stands)];
          reachAgain(backend);
          stood.addAll(await atEachFrame(tester, stands));
          held.complete();
          stood.addAll(await atEachFrame(tester, stands));

          expect(stood, everyElement(isTrue));
          expect(
            (
              box: boxWords(tester),
              why: onDecision(
                find.text('Not sent · shell/p13 is withdrawn'),
              ).evaluate().length,
            ),
            (box: 'As today.', why: 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given P13 on its screen on the phone, "Only at its foot." sent as a note with no connection, and a server slow to answer, '
    'when the connection is back 1.5 s later, '
    'then its words still stand in its thread, dimmed as on their way.',
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.p13Alone,
      );
      holdAnswers(backend);
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      cutOff(backend);
      await deliver(tester);
      await tester.enterText(decisionField, 'Only at its foot.');
      await tester.pump();
      await tester.tap(onDecision(find.byType(SendButton)));
      await tester.pump();

      await backAfter(tester, backend, const Duration(milliseconds: 1500));

      expect(
        drawnAt(tester, wordsOnDecision('Only at its foot.')),
        PendingDim.dim,
      );
    },
  );

  testWidgets(
    "Given Observações's check on its screen on the phone, Done tapped with no connection, and a server slow to answer, "
    'when the connection is back 1.5 s later, '
    'then under its title it still says it is on its way.',
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.screenCheck],
      );
      holdAnswers(backend);
      await showPhoneDecision(
        tester,
        backend,
        DecisionsPage.screenCheck.id,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      cutOff(backend);
      await deliver(tester);
      await tester.tap(screenDone);
      await tester.pump();

      await backAfter(tester, backend, const Duration(milliseconds: 1500));

      expect(saysOnItsWay, findsOneWidget);
    },
  );
}
