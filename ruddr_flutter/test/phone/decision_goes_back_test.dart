import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show decisionsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart' show DecisionsScreen;
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart';
import '../support/pages.dart' show goThrough;
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';

// On the phone, your answer, with nothing else on you where you opened the
// decision, a lone one too, takes its screen back to the one it came from,
// as its ← does, as soon as the server takes it, not once its agent
// replies (the owner, 2026-11-20: "whenever I answer a decision, the panel
// keeps opened in front of me until the agent acknowledges"; L180). A note
// alone stays.

/// P13 as the window has it.
Decision? p13Of(WidgetTester tester) => containerOf(tester)
    .read(decisionsProvider)
    .value
    ?.where((each) => each.id == PhoneDecisionPage.p13.id)
    .firstOrNull;

void main() {
  group(
    "Given Design pages' chat on the phone, P13's card in it, P13 the one decision waiting on you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.p13Alone,
          threads: {
            DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
          },
        ),
      );

      testWidgets(
        'when you tap Open decision, choose A and tap Answer, '
        "then Design pages' chat shows, while P13 still waits on Design pages.",
        (tester) async {
          await showHome(tester, backend);
          await showChat(tester, DecisionsPage.designPages.id);

          await tapAndSettle(tester, find.text('Open decision'));
          await chooseOn(tester, option: 'A', pages: 1);
          await tapAndSettle(tester, inSheet(find.text('Answer')));

          expect(find.byType(DecisionScreen), findsNothing);
          expect(
            tester.widget<ChatScreen>(find.byType(ChatScreen)).chat.id,
            DecisionsPage.designPages.id,
          );
          expect(p13Of(tester)?.onAgent, isTrue);
        },
      );

      testWidgets(
        "when its Decisions is tapped, P13's row, A chosen and Answer tapped, "
        "then Design pages' decisions show in P13's place.",
        (tester) async {
          await showHome(tester, backend);
          await showChat(tester, DecisionsPage.designPages.id);

          await goThrough(tester, PanelKind.decisions);
          await tapAndSettle(
            tester,
            find.descendant(
              of: find.byType(DecisionsScreen),
              matching: find.text('P13'),
            ),
          );
          await chooseOn(tester, option: 'A', pages: 1);
          await tapAndSettle(tester, inSheet(find.text('Answer')));

          expect(find.byType(DecisionScreen), findsNothing);
          expect(
            tester.widget<DecisionsScreen>(find.byType(DecisionsScreen)).chat,
            DecisionsPage.designPages.id,
          );
        },
      );

      testWidgets('when you tap Open decision, write a note and tap Send, '
          "then P13's screen stays.", (tester) async {
        await showHome(tester, backend);
        await showChat(tester, DecisionsPage.designPages.id);

        await tapAndSettle(tester, find.text('Open decision'));
        await tester.enterText(
          onDecision(find.byType(EditableText)),
          'And on the phone?',
        );
        await tester.pump();
        await tapAndSettle(tester, onDecision(find.byType(SendButton)));

        expect(screenOf(PhoneDecisionPage.p13.id), findsOneWidget);
      });
    },
  );
}
