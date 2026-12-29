import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show DecisionCard;
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/decisions_view.dart' show inRow;
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart';
import '../support/semantics.dart';
import 'startup_test.dart' show loseServer, reachServer;

// An answer that hasn't gone yet says so everywhere (L607): while the server
// can't be reached, or past its wait (A425's answer 2), the panel's pill, its
// foot, the chat's card and a project's Decisions all say it's on its way,
// never that its agent has it, and the option you picked keeps its mark.

/// P8's first option, as a screen reader names it.
const p8A = 'A. Docked, with Pop out';

/// What the panel, the card beside it and the option you picked say of your
/// answer: the pill's words, the foot's, and whether the option [label]
/// reads as yours, with [card], the chat's card's words.
({int pill, int foot, int option, int card}) saysOnItsWay(
  WidgetTester tester, {
  required String pill,
  required String card,
  required String option,
}) => (
  pill: inPanel(find.text(pill)).evaluate().length,
  foot: inFoot(find.text('On its way')).evaluate().length,
  option: inOption(option, 'Your answer').evaluate().length,
  card: find
      .descendant(of: find.byType(DecisionCardView), matching: find.text(card))
      .evaluate()
      .length,
);

/// [decision] alone in its chat, whose thread is its [card].
FakeBackend alone(Decision decision, DecisionCard card) =>
    DecisionsPage.backend(
      decisions: [decision],
      threads: {
        decision.chat: [card],
      },
      clock: Clock.fixed(DateTime(2026, 11, 6, 14, 41)),
    );

/// Shows [decision] in the side panel beside its card in its chat, with
/// what [overrides] give.
Future<void> showBesideItsCard(
  WidgetTester tester,
  FakeBackend backend,
  Decision decision, {
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, overrides: overrides);
  await readDecisions(tester);
  await showChat(tester, decision.chat);
  openDecision(tester, decision.id);
  await tester.pump();
  await settle(tester);
}

/// Picks [title]'s option in the panel, brought into sight first.
Future<void> pick(WidgetTester tester, String title) async {
  await tester.ensureVisible(inPanel(find.text(title)));
  await tester.tap(inPanel(find.text(title)));
  await settle(tester);
}

/// Clicks the foot's [label] and draws what it moves.
Future<void> clickAnswer(WidgetTester tester, String label) async {
  await tester.tap(footButton(label));
  await tester.pump();
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given P8 alone waiting on you, in the side panel beside its card in the chat, the server out of reach,',
    () {
      late FakeBackend backend;

      setUp(() => backend = alone(DecisionsPage.p8, DecisionsPage.p8Card));

      /// What your answers wait for, until it completes.
      Future<Completer<void>> show(WidgetTester tester) async {
        final held = holdAnswers(backend);
        await showBesideItsCard(tester, backend, DecisionsPage.p8);
        await loseServer(tester, backend);
        return held;
      }

      testWidgets(
        'when you answer A, '
        'then its pill, its foot and its card say it is on its way, and A is marked as your answer.',
        (tester) async {
          await show(tester);
          await pick(tester, 'Docked, with Pop out');

          await clickAnswer(tester, 'Answer A');

          expect(
            saysOnItsWay(
              tester,
              pill: 'Answered · on its way',
              card: 'Answered A · on its way',
              option: p8A,
            ),
            (pill: 1, foot: 1, option: 1, card: 1),
          );
        },
      );

      testWidgets(
        'when you answer A and an hour passes, '
        'then its pill, its foot and its card still say it is on its way, and A is marked as your answer.',
        (tester) async {
          await show(tester);
          await pick(tester, 'Docked, with Pop out');
          await clickAnswer(tester, 'Answer A');

          await tester.pump(const Duration(hours: 1));
          await settle(tester);

          expect(
            saysOnItsWay(
              tester,
              pill: 'Answered · on its way',
              card: 'Answered A · on its way',
              option: p8A,
            ),
            (pill: 1, foot: 1, option: 1, card: 1),
          );
        },
      );

      testWidgets(
        'when you answer A, the server is back and takes it, and P8 is opened again, '
        'then its pill says it waits on Design pages, its foot that Design pages has your answer, and A stays marked with when you gave it.',
        (tester) async {
          final held = await show(tester);
          await pick(tester, 'Docked, with Pop out');
          await clickAnswer(tester, 'Answer A');

          await reachServer(tester, backend);
          held.complete();
          await deliver(tester);
          await settle(tester);
          // Nothing else on you there, the panel closed as it was taken
          // (L180).
          openDecision(tester, DecisionsPage.p8.id);
          await tester.pump();
          await settle(tester);

          expect(
            (
              pill: inPanel(
                find.text('Answered · waits on Design pages'),
              ).evaluate().length,
              foot: inFoot(
                find.text('Design pages has your answer'),
              ).evaluate().length,
              option: find
                  .descendant(
                    of: optionOf(p8A),
                    matching: find.textContaining('Your answer, '),
                  )
                  .evaluate()
                  .length,
            ),
            (pill: 1, foot: 1, option: 1),
          );
        },
      );

      testWidgets(
        'when you answer A, and the server is back and refuses it, '
        'then its pill says it waits on you, its foot why it was not sent, and no option is marked as your answer.',
        (tester) async {
          backend.refusals[DecisionsPage.p8.id] = 'settled meanwhile';
          final held = await show(tester);
          await pick(tester, 'Docked, with Pop out');
          await clickAnswer(tester, 'Answer A');

          await reachServer(tester, backend);
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              pill: inPanel(find.text('Waits on you')).evaluate().length,
              foot: inFoot(
                find.text('Not sent · settled meanwhile'),
              ).evaluate().length,
              option: inPanel(
                find.textContaining('Your answer'),
              ).evaluate().length,
            ),
            (pill: 1, foot: 1, option: 0),
          );
        },
      );

      testWidgets('when you write "Docked reads best." and send it, '
          'then its foot says it is on its way.', (tester) async {
        await show(tester);
        await writeInDecision(tester, 'Docked reads best.');

        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(inFoot(find.text('On its way')), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given P8 alone waiting on you, in the side panel beside its card in the chat, the server answering nothing, '
    'when you answer A and its wait passes, '
    'then its pill, its foot and its card say it is on its way (A425).',
    (tester) async {
      final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
      holdAnswers(backend);
      await showBesideItsCard(tester, backend, DecisionsPage.p8);
      await pick(tester, 'Docked, with Pop out');
      await clickAnswer(tester, 'Answer A');

      await tester.pump(Acts.wait);
      await settle(tester);

      expect(
        saysOnItsWay(
          tester,
          pill: 'Answered · on its way',
          card: 'Answered A · on its way',
          option: p8A,
        ),
        (pill: 1, foot: 1, option: 1, card: 1),
      );
    },
  );

  testWidgets(
    'Given P3 of several choices in the side panel, the server out of reach, '
    'when you answer 1 and 2, '
    'then its foot says it is on its way, and 1 and 2 alone are marked as your answer.',
    (tester) async {
      final backend = DecisionsPage.backend(decisions: [DecisionsPage.p3]);
      holdAnswers(backend);
      await showDecision(tester, backend, DecisionsPage.p3.id);
      await loseServer(tester, backend);
      await pick(tester, 'Captures and the live view in the app');
      await pick(tester, 'The B harness in Larch');

      await clickAnswer(tester, 'Answer 1, 2');

      expect(
        (
          foot: inFoot(find.text('On its way')).evaluate().length,
          one: inOption(
            '1. Captures and the live view in the app',
            'Your answer',
          ).evaluate().length,
          two: inOption(
            '2. The B harness in Larch',
            'Your answer',
          ).evaluate().length,
          three: inOption(
            '3. A spike before C',
            'Your answer',
          ).evaluate().length,
        ),
        (foot: 1, one: 1, two: 1, three: 0),
      );
    },
  );

  testWidgets(
    'Given a check to approve in the side panel beside its card in the chat, the server out of reach, '
    'when you approve it, '
    'then its pill, its foot and its card say it is on its way.',
    (tester) async {
      final backend = alone(
        DecisionsPage.releaseCheck,
        DecisionsPage.releaseCheckCard,
      );
      holdAnswers(backend);
      await showBesideItsCard(tester, backend, DecisionsPage.releaseCheck);
      await loseServer(tester, backend);

      await clickAnswer(tester, 'Approve');

      expect(
        (
          pill: inPanel(find.text('Approved · on its way')).evaluate().length,
          foot: inFoot(find.text('On its way')).evaluate().length,
          card: find
              .descendant(
                of: find.byType(DecisionCardView),
                matching: find.text('Approved · on its way'),
              )
              .evaluate()
              .length,
        ),
        (pill: 1, foot: 1, card: 1),
      );
    },
  );

  testWidgets('Given P8 answered A in the side panel, the server out of reach, '
      "when kestrel's Decisions view shows, "
      "then P8's row says you answered A and it is on its way.", (
    tester,
  ) async {
    final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
    holdAnswers(backend);
    await showDecision(tester, backend, DecisionsPage.p8.id);
    await loseServer(tester, backend);
    await pick(tester, 'Docked, with Pop out');
    await clickAnswer(tester, 'Answer A');

    await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);

    expect(
      inRow(
        'P8. ${DecisionsPage.p8Question}',
        find.text('you answered A · on its way'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given P8 and P10 waiting on you in Design pages, P8 in the side panel, the server out of reach, '
    'when you answer A, '
    'then the band over P10 says P8 was answered with A and is on its way.',
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.p8, DecisionsPage.p10],
        clock: Clock.fixed(DateTime(2026, 11, 6, 14, 41)),
      );
      holdAnswers(backend);
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await loseServer(tester, backend);
      await pick(tester, 'Docked, with Pop out');

      await clickAnswer(tester, 'Answer A');

      expect(
        inPanel(
          find.text(
            'P8 answered with A, and it is on its way. Next, the one left '
            'here.',
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
