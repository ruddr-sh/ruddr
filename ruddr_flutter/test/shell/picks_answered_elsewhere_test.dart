import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionView;

import '../support/app.dart' show deliver;
import '../support/begun.dart' show heldIn;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart' show settle;

// An answer you give on another device clears the options you'd picked on this
// one before it (L693); a pick made after it stands, and so do words you'd
// begun.

/// Your phone answers P8 with A, with no words, as its Answer A does.
Future<void> answerFromThePhone(
  WidgetTester tester,
  FakeBackend backend, {
  int version = 1,
}) async {
  await backend.answerDecision(
    DecisionsPage.p8.id,
    version: version,
    options: ['A'],
    sendId: 'from-the-phone',
  );
  await deliver(tester);
  await settle(tester);
}

/// P8's agent replies, which opens it to another answer.
Future<void> agentReplies(WidgetTester tester, FakeBackend backend) async {
  backend.replyToDecision(DecisionsPage.p8.id, 'At which width?');
  await deliver(tester);
  await settle(tester);
}

Future<void> pick(WidgetTester tester, String option) async {
  await tester.tap(inPanel(find.text(option)));
  await settle(tester);
}

void main() {
  const optionB = 'Always its own window';

  group('Given P8 open on the desktop, its option B picked,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend());

    Future<void> pickB(WidgetTester tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await pick(tester, optionB);
    }

    testWidgets('when your phone answers A and the agent replies, '
        'then Answer B is no longer offered.', (tester) async {
      await pickB(tester);

      await answerFromThePhone(tester, backend);
      await agentReplies(tester, backend);

      expect(footButton('Answer B'), findsNothing);
    });

    testWidgets(
      'when you had begun writing too, and your phone answers A and the agent replies, '
      'then your words stand, with Answer B no longer offered.',
      (tester) async {
        await pickB(tester);
        await tester.enterText(decisionWords, 'It needs its own.');
        await tester.pump();

        await answerFromThePhone(tester, backend);
        await agentReplies(tester, backend);

        expect(heldIn(tester, decisionWords), 'It needs its own.');
        expect(footButton('Answer B'), findsNothing);
      },
    );

    testWidgets(
      'when its agent patches it to v2, your phone answers A and the agent replies, '
      'then Answer B is no longer offered.',
      (tester) async {
        await pickB(tester);
        backend.patch(
          DecisionsPage.p8.id,
          DecisionView(
            version: 2,
            blocks: DecisionsPage.p8View.blocks,
            thread: DecisionsPage.p8View.thread,
          ),
        );
        await deliver(tester);
        await settle(tester);

        await answerFromThePhone(tester, backend, version: 2);
        await agentReplies(tester, backend);

        expect(footButton('Answer B'), findsNothing);
      },
    );

    testWidgets('when its agent replies with no answer of yours, '
        'then Answer B is still offered.', (tester) async {
      await pickB(tester);

      await agentReplies(tester, backend);

      expect(footButton('Answer B'), findsOneWidget);
    });
  });

  testWidgets(
    'Given P8 answered A on your phone and its agent back with a reply, '
    'when B is picked on the desktop, '
    'then Answer B is offered.',
    (tester) async {
      final backend = DecisionsPage.backend();
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await answerFromThePhone(tester, backend);
      await agentReplies(tester, backend);

      await pick(tester, optionB);

      expect(footButton('Answer B'), findsOneWidget);
    },
  );
}
