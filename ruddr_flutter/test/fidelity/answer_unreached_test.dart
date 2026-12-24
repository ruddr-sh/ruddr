import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/answer_unreached_test.dart'
    show bringOverFoot, longP9, sheetOption;
import '../phone/page_settled_questions_test.dart' show openList, p9Row;
import '../shell/answer_unreached_test.dart'
    show alone, clickAnswer, pick, showBesideItsCard;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/startup_test.dart' show loseServer;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// An answer given with the server out of reach, beside its card in the
// chat, and the last option of a page's long question picked in the phone's
// sheet, over the foot that grew for it (L607).

/// P8 answered A with the server out of reach, in [brightness].
Future<void> showUnreached(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = alone(DecisionsPage.p8, DecisionsPage.p8Card);
  holdAnswers(backend);
  await showBesideItsCard(tester, backend, DecisionsPage.p8);
  await loseServer(tester, backend);
  await pick(tester, 'Docked, with Pop out');
  await clickAnswer(tester, 'Answer A');
}

/// The last option of P9's six picked in the phone's sheet, in
/// [brightness].
Future<void> showPicked(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = marginBackend()..tellView(PagesPage.p9.id, longP9);
  await openList(tester, backend);
  await tester.tap(p9Row);
  await letPageSettle(tester);
  final last = sheetOption('F. Place 6');
  await bringOverFoot(tester, last);
  await tester.tap(last);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given P8 answered A with the server out of reach, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await showUnreached(tester, Brightness.light);

      final size = await captureWindow(tester, 'answer-unreached.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P8 answered A with the server out of reach, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await showUnreached(tester, Brightness.dark);

      final size = await captureWindow(tester, 'answer-unreached.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the last of six options picked in the phone\'s sheet, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showPicked(tester, Brightness.light);

      final size = await captureWindow(tester, 'phone-option-picked.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the last of six options picked in the phone\'s sheet, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showPicked(tester, Brightness.dark);

      final size = await captureWindow(tester, 'phone-option-picked.dark');

      expect(size, phoneDrawing);
    },
  );
}
