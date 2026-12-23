import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/calls.dart' show containerOf;
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'phone_decision_test.dart' show showP13Option;

// What the phone's screen of a decision says over its question as it goes
// on, the bands it shares with the panel (A434): drawn by hand on the
// decisions page's phone, and compared with it by eye.

/// Shows P13 as [decision] and [view] have it, on its own screen on the
/// phone at 14:40, in [brightness].
Future<void> showP13(
  WidgetTester tester,
  Brightness brightness,
  Decision decision,
  DecisionView view,
) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    PhoneDecisionPage.backend(
      decisions: PhoneDecisionPage.decisionsWith(decision),
      views: {decision.id: view},
    ),
    decision.id,
    at: DateTime(2026, 11, 6, 14, 40),
  );
}

/// Shows P13's B on the phone in [brightness], your answer of A sent, as its
/// agent settles it on A.
Future<void> showBAsItSettles(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  final backend = PhoneDecisionPage.backend(
    decisions: PhoneDecisionPage.decisionsWith(answered),
    views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Answered},
  );
  await showPhoneDecision(
    tester,
    backend,
    PhoneDecisionPage.p13.id,
    at: DateTime(2026, 11, 6, 14, 40),
  );
  await showP13Option(tester, pages: 2);
  agentSettlesP13OnA(backend);
  await tester.pump();
  await settle(tester);
}

/// P13 answered A at 14:33, waiting on its agent.
final answered = PhoneDecisionPage.p13.copyWith(
  waitsOn: () => WaitsOn.agent,
  answered: () => const [TitledOption('A', 'Home is the only root')],
);

/// P13 back on you once its agent asked about your answer, at 14:36.
final repliedView = PhoneDecisionPage.p13View.copyWith(
  thread: [
    PhoneDecisionPage.p13Answer,
    DecisionEntry(
      id: 'n2',
      kind: DecisionEntryKind.reply,
      at: DateTime(2026, 11, 6, 14, 36),
      text: 'Does the inbox stay in the app bar too?',
    ),
  ],
);

/// P13 at v4, its question, its context and its A patched from 14:36, a minute
/// apart.
final patchedView = DecisionView(
  version: 4,
  blocks: PhoneDecisionPage.p13View.blocks,
  captures: PhoneDecisionPage.p13Captures,
  thread: [
    for (final (index, block) in ['q', 'ctx', 'A'].indexed)
      DecisionEntry(
        kind: DecisionEntryKind.patch,
        at: DateTime(2026, 11, 6, 14, 36 + index),
        version: index + 2,
        block: block,
      ),
  ],
);

/// P13 withdrawn at 14:36.
final withdrawnView = PhoneDecisionPage.p13View.copyWith(
  thread: [
    DecisionEntry(
      kind: DecisionEntryKind.withdraw,
      at: DateTime(2026, 11, 6, 14, 36),
      text: 'Opened twice: P12 asks it.',
    ),
  ],
);

void main() {
  readsSemantics();

  testWidgets(
    'Given P13 answered A at 14:33 and waiting on Design pages, on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.light,
        answered,
        PhoneDecisionPage.p13Answered,
      );

      final size = await captureWindow(tester, 'decision-answered.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered A at 14:33 and waiting on Design pages, on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.dark,
        answered,
        PhoneDecisionPage.p13Answered,
      );

      final size = await captureWindow(tester, 'decision-answered.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 back on you as Design pages replied to your answer at 14:36, on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.light,
        PhoneDecisionPage.p13.copyWith(waitsOn: () => WaitsOn.you),
        repliedView,
      );

      final size = await captureWindow(tester, 'decision-replied.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 back on you as Design pages replied to your answer at 14:36, on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.dark,
        PhoneDecisionPage.p13.copyWith(waitsOn: () => WaitsOn.you),
        repliedView,
      );

      final size = await captureWindow(tester, 'decision-replied.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 not blocking, Design pages going on with A, on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.light,
        PhoneDecisionPage.p13.copyWith(
          state: DecisionState.notBlocking,
          goesOnWith: 'A',
        ),
        PhoneDecisionPage.p13View,
      );

      final size = await captureWindow(tester, 'decision-goes.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 not blocking, Design pages going on with A, on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.dark,
        PhoneDecisionPage.p13.copyWith(
          state: DecisionState.notBlocking,
          goesOnWith: 'A',
        ),
        PhoneDecisionPage.p13View,
      );

      final size = await captureWindow(tester, 'decision-goes.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 at v4, its question, its context and its A patched since you saw v1, on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.light,
        PhoneDecisionPage.p13.copyWith(latestVersion: 4, seenVersion: 1),
        patchedView,
      );

      final size = await captureWindow(tester, 'decision-changed.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 at v4, its question, its context and its A patched since you saw v1, on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.dark,
        PhoneDecisionPage.p13.copyWith(latestVersion: 4, seenVersion: 1),
        patchedView,
      );

      final size = await captureWindow(tester, 'decision-changed.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13 settled on A as you read B's page on the phone, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showBAsItSettles(tester, Brightness.light);

      final size = await captureWindow(
        tester,
        'decision-settled-reading.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13 settled on A as you read B's page on the phone, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showBAsItSettles(tester, Brightness.dark);

      final size = await captureWindow(tester, 'decision-settled-reading.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 withdrawn at 14:36 as opened twice, on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.light,
        PhoneDecisionPage.p13.copyWith(
          state: DecisionState.withdrawn,
          withdrawnAt: DateTime(2026, 11, 6, 14, 36),
          withdrawnReason: 'Opened twice: P12 asks it.',
        ),
        withdrawnView,
      );

      final size = await captureWindow(tester, 'decision-withdrawn.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 withdrawn at 14:36 as opened twice, on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.dark,
        PhoneDecisionPage.p13.copyWith(
          state: DecisionState.withdrawn,
          withdrawnAt: DateTime(2026, 11, 6, 14, 36),
          withdrawnReason: 'Opened twice: P12 asks it.',
        ),
        withdrawnView,
      );

      final size = await captureWindow(tester, 'decision-withdrawn.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 passed on to as you answered P8 with A, the one left there, on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.light,
        PhoneDecisionPage.p13,
        PhoneDecisionPage.p13View,
      );
      containerOf(tester).read(passedOnProvider.notifier).state = PassedOn(
        answered: DecisionsPage.p8,
        answer: 'A',
        to: PhoneDecisionPage.p13.id,
        from: DecisionsPage.p8,
        left: 1,
      );
      await settle(tester);

      final size = await captureWindow(tester, 'decision-passed.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 passed on to as you answered P8 with A, the one left there, on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showP13(
        tester,
        Brightness.dark,
        PhoneDecisionPage.p13,
        PhoneDecisionPage.p13View,
      );
      containerOf(tester).read(passedOnProvider.notifier).state = PassedOn(
        answered: DecisionsPage.p8,
        answer: 'A',
        to: PhoneDecisionPage.p13.id,
        from: DecisionsPage.p8,
        left: 1,
      );
      await settle(tester);

      final size = await captureWindow(tester, 'decision-passed.dark');

      expect(size, phoneDrawing);
    },
  );
}
