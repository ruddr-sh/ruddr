import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures;

/// After P13 settled, at 14:34.
final afterTheSettle = DateTime(2026, 11, 6, 14, 35);

/// Swipes from P13's question to its [pages]th option, chooses Home on its
/// capture bar, as the page's phone shows them, and decodes the captures it
/// shows.
Future<void> showP13Option(WidgetTester tester, {required int pages}) async {
  for (var page = 0; page < pages; page++) {
    await swipeLeft(tester);
  }
  await tapAndSettle(tester, onDecision(find.bySemanticsLabel('Home')));
  await decodeCaptures(tester);
}

/// Shows P13's option A, its capture on Home, As drawn. written in its
/// field, as the page's Answer draws it with the field on the screen.
Future<void> showP13Answer(WidgetTester tester) async {
  await showP13Option(tester, pages: 1);
  await tester.enterText(decisionField, 'As drawn.');
  await tester.pump();
}

/// P13 settled on A, with your answer and its agent's reply.
List<Decision> get p13SettledRows => PhoneDecisionPage.decisionsWith(
  PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
);

void main() {
  readsSemantics();

  testWidgets(
    "Given P13's question on its own screen on the phone, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );

      final size = await captureWindow(tester, 'phone-decision-question.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's question on its own screen on the phone, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );

      final size = await captureWindow(tester, 'phone-decision-question.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's option A on the phone, its capture on Home, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      await showP13Option(tester, pages: 1);

      final size = await captureWindow(tester, 'phone-decision-a.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's option A on the phone, its capture on Home, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      await showP13Option(tester, pages: 1);

      final size = await captureWindow(tester, 'phone-decision-a.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's option B on the phone, its capture on Home, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      await showP13Option(tester, pages: 2);

      final size = await captureWindow(tester, 'phone-decision-b.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's option B on the phone, its capture on Home, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      await showP13Option(tester, pages: 2);

      final size = await captureWindow(tester, 'phone-decision-b.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's option A on the phone, its capture on Home, As drawn. written in its field, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      await showP13Answer(tester);

      final size = await captureWindow(tester, 'phone-decision-answer.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's option A on the phone, its capture on Home, As drawn. written in its field, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(),
        PhoneDecisionPage.p13.id,
      );
      await showP13Answer(tester);

      final size = await captureWindow(tester, 'phone-decision-answer.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered A from its page on the phone, with As drawn., opened over its chat, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHome(tester, PhoneDecisionPage.backend());
      await showOverChat(
        tester,
        PhoneDecisionPage.p13.id,
        PhoneDecisionPage.p13.chat!,
      );
      await showP13Answer(tester);
      await tapAndSettle(tester, answerButton);

      final size = await captureWindow(tester, 'phone-decision-sent.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered A from its page on the phone, with As drawn., opened over its chat, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHome(tester, PhoneDecisionPage.backend());
      await showOverChat(
        tester,
        PhoneDecisionPage.p13.id,
        PhoneDecisionPage.p13.chat!,
      );
      await showP13Answer(tester);
      await tapAndSettle(tester, answerButton);

      final size = await captureWindow(tester, 'phone-decision-sent.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered on the phone, settled on A with its reply, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          decisions: p13SettledRows,
          views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled},
        ),
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      final size = await captureWindow(tester, 'decision-settled.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered on the phone, settled on A with its reply, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          decisions: p13SettledRows,
          views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled},
        ),
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      final size = await captureWindow(tester, 'decision-settled.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered on the phone, settled on A and built by three commits, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.decisionsWith(
            PhoneDecisionPage.p13.copyWith(state: DecisionState.built),
          ),
          views: {
            PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled.copyWith(
              commits: DecisionsPage.rowsCommits,
            ),
          },
        ),
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      final size = await captureWindow(tester, 'decision-built.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered on the phone, settled on A and built by three commits, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.decisionsWith(
            PhoneDecisionPage.p13.copyWith(state: DecisionState.built),
          ),
          views: {
            PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Settled.copyWith(
              commits: DecisionsPage.rowsCommits,
            ),
          },
        ),
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      final size = await captureWindow(tester, 'decision-built.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, on the phone, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(decisions: [DecisionsPage.releaseCheck]),
        DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'phone-check-approve.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, on the phone, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(decisions: [DecisionsPage.releaseCheck]),
        DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'phone-check-approve.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and waiting on Observações, on the phone, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          decisions: [DecisionsPage.releaseApproved],
          views: {
            DecisionsPage.releaseCheck.id: DecisionsPage.releaseApprovedView,
          },
        ),
        DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'phone-check-approved.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and waiting on Observações, on the phone, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(
        tester,
        PhoneDecisionPage.backend(
          decisions: [DecisionsPage.releaseApproved],
          views: {
            DecisionsPage.releaseCheck.id: DecisionsPage.releaseApprovedView,
          },
        ),
        DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'phone-check-approved.dark');

      expect(size, phoneDrawing);
    },
  );
}
