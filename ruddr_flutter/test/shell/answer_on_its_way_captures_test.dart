import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/system.dart';
import 'answer_on_its_way_test.dart' show backAfter, saidInThread;
import 'answer_unreached_test.dart' show alone, pick, showBesideItsCard;

// Captures of an answer on its way to a decision its agent withdrew
// meanwhile (A568), for the coordinator: given with no connection, the
// connection back and the server yet to answer, its words in the thread on
// both devices.

/// [decision]'s agent withdraws it on [backend], then the connection comes
/// back.
Future<void> _withdrawnAndBack(
  WidgetTester tester,
  FakeBackend backend,
  Decision decision,
  DecisionView view,
) async {
  agentWithdraws(
    backend,
    decision,
    view: view,
    reason: 'Asked twice.',
    at: DateTime(2026, 11, 6, 14, 41),
  );
  await backAfter(tester, backend, const Duration(milliseconds: 1500));
}

/// Answers P8 with A and "As today." on the desktop, its thread in view.
Future<void> _answerP8(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
  holdAnswers(backend);
  await showBesideItsCard(
    tester,
    backend,
    DecisionsPage.p8,
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  cutOff(backend);
  await deliver(tester);
  await pick(tester, 'Docked, with Pop out');
  await writeInDecision(tester, 'As today.');
  await tester.tap(footButton('Answer A'));
  await tester.pump();
  await _withdrawnAndBack(
    tester,
    backend,
    DecisionsPage.p8,
    DecisionsPage.p8View,
  );
  await tester.ensureVisible(saidInThread('As today.'));
  await settle(tester);
}

/// Answers P13 with A and "As today." on the phone, its question's page and
/// its thread in view.
Future<void> _answerP13(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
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
  await swipeToOption(tester, pages: 1);
  await tester.enterText(decisionField, 'As today.');
  await tester.pump();
  await tester.tap(answerButton);
  await tester.pump();
  await swipeRight(tester);
  await _withdrawnAndBack(
    tester,
    backend,
    PhoneDecisionPage.p13,
    PhoneDecisionPage.p13View,
  );
  await tester.ensureVisible(wordsOnDecision('As today.'));
  await settle(tester);
}

void main() {
  testWidgets(
    'Given P8 answered on the desktop with no connection, withdrawn meanwhile, the connection back, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _answerP8(tester, Brightness.light);

      final size = await captureWindow(tester, 'a568/desktop.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P8 answered on the desktop with no connection, withdrawn meanwhile, the connection back, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _answerP8(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a568/desktop.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P13 answered on the phone with no connection, withdrawn meanwhile, the connection back, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _answerP13(tester, Brightness.light);

      final size = await captureWindow(tester, 'a568/phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P13 answered on the phone with no connection, withdrawn meanwhile, the connection back, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _answerP13(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a568/phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
