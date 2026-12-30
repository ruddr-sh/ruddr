import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart' show DecisionsScreen;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough;
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';

// A closed decision keeps its field on the phone (A383; the owner,
// 2026-12-21: "I should be able to send a message to a decision that was
// closed to reopen it"): under how it was settled, its question and its
// thread, the field takes a note on the question, its placeholder saying
// so, and Send reopens it, its pages coming back as they went, and its row
// in its chat's Decisions waiting on its agent.

/// After P13 settled, as the page's Answered draws it.
final afterTheSettle = DateTime(2026, 11, 6, 14, 35);

/// Writes [words] in the decision's field and taps its Send.
Future<void> sendNote(WidgetTester tester, String words) async {
  await tester.enterText(decisionField, words);
  await tester.pump();
  await tester.tap(onDecision(find.byType(SendButton)));
  await deliver(tester);
}

void main() {
  readsSemantics();

  group('Given P13 settled on A,', () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
        ),
        views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled},
      ),
    );

    testWidgets('when its screen shows, '
        'then its field asks for a note that reopens it.', (tester) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      expect(onDecision(find.text('Write to reopen it')), findsOneWidget);
    });

    testWidgets('when you write "Tabs after all?" and tap Send, '
        'then the server takes it as a note on the question.', (tester) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      await sendNote(tester, 'Tabs after all?');

      expect(
        [
          for (final (id, entry) in backend.decided)
            (id, entry.kind, entry.pin, entry.text),
        ],
        [
          (
            PhoneDecisionPage.p13.id,
            DecisionEntryKind.note,
            'q',
            'Tabs after all?',
          ),
        ],
      );
    });

    testWidgets('when you write "Tabs after all?" and tap Send, '
        'then how it was settled is gone, neither option ticked (A434).', (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      await sendNote(tester, 'Tabs after all?');
      await settle(tester);

      expect(onDecision(find.textContaining('Settled on A at')), findsNothing);
      expect(ticked(tester, ['Home is the only root', 'Bottom tabs']), [
        false,
        false,
      ]);
    });

    testWidgets('when you write "Tabs after all?" and tap Send, '
        'then its field asks for a note again.', (tester) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      await sendNote(tester, 'Tabs after all?');
      await settle(tester);

      expect(
        onDecision(find.text('Write a note for Design pages')),
        findsOneWidget,
      );
    });

    testWidgets('when you write "Tabs after all?" and tap Send, '
        'then midway how it was settled is fading out as it folds (A434).', (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );
      final question = onDecision(find.text(PhoneDecisionPage.p13Question));
      final stood = tester.getTopLeft(question).dy;

      await sendNote(tester, 'Tabs after all?');
      await tester.pump(midMotion);

      expect(
        opacityOf(
          tester,
          onDecision(find.text('Settled on A at 14:34, as you answered')),
        ),
        inExclusiveRange(0, 1),
      );
      expect(tester.getTopLeft(question).dy, lessThan(stood));
    });
  });

  group("Given P13 settled on A, in Design pages' chat,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
        ),
        views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled},
        threads: {
          DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
        },
      ),
    );

    testWidgets(
      'when you open P13 over its Decisions, write "Tabs after all?", tap Send and go back, '
      'then its row there says you wrote a note and it waits on Design pages.',
      (tester) async {
        await showHome(tester, backend, at: afterTheSettle);
        await showChat(tester, DecisionsPage.designPages.id);
        await goThrough(tester, PanelKind.decisions);
        await openPhoneDecision(tester, PhoneDecisionPage.p13.id);

        await sendNote(tester, 'Tabs after all?');
        await settle(tester);
        await tapAndSettle(tester, onDecision(findGlyph(Glyphs.back)));

        expect(
          find.descendant(
            of: find.byType(DecisionsScreen),
            matching: find.text('you wrote a note · waits on Design pages'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
