import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/app.dart' show deliver;
import '../support/decision_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/phone_decision.dart';

// On the phone, an answer you give on the desktop clears the options you'd
// ticked before it (L693).

Finder button(String label) => onDecision(find.widgetWithText(Button, label));

void main() {
  testWidgets("Given P3's options 1 and 2 ticked on the phone, "
      'when the desktop answers 3 and the agent replies, '
      'then Answer 1, 2 is no longer offered.', (tester) async {
    final backend = DecisionsPage.backend();
    await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
    await swipeLeft(tester);
    await tapAndSettle(tester, button('Tick 1'));
    await swipeLeft(tester);
    await tapAndSettle(tester, button('Tick 2'));
    final offered = button('Answer 1, 2').evaluate().length;

    await backend.answerDecision(
      DecisionsPage.p3.id,
      version: 1,
      options: ['3'],
      sendId: 'from-the-desktop',
    );
    await deliver(tester);
    await settle(tester);
    backend.replyToDecision(DecisionsPage.p3.id, 'In which order?');
    await deliver(tester);
    await settle(tester);

    expect(
      (before: offered, after: button('Answer 1, 2').evaluate().length),
      (before: 1, after: 0),
    );
    expect(button('Tick 2'), findsOneWidget);
  });
}
