import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../shell/page_one_margin_test.dart' show p9At;
import '../shell/page_question_options_test.dart'
    show drawnBackend, optionA, optionB, pick;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'pages_test.dart' show drawPage;

// A page's question beside its drawing (design page 29, asks/p1 A): the
// page's card in the chat with its question and its options' letters, and
// P9 beside the page with A, then B, picked, On the page, its line to its
// element for a moment.

/// Design pages with the decisions page's card, P9 and P10 waiting on you
/// on it, in [brightness].
Future<void> drawCard(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    PagesPage.backend(questions: [PagesPage.p9, PagesPage.p10]),
    FakePageWeb(),
  );
}

/// P9 beside the decisions page given the window, in [brightness], its A
/// drawn at #d-card and its B at #d-tryit, with [option] picked.
Future<void> drawPicked(
  WidgetTester tester,
  Brightness brightness, {
  required String option,
}) async {
  await drawPage(
    tester,
    brightness,
    backend: drawnBackend(
      PagesPage.p9,
      PagesPage.p9ViewDrawn(a: '#d-card', b: '#d-tryit'),
    ),
    shows: PageQuestionShows(PagesPage.p9.id),
    questionPlaces: {'9': p9At},
  );
  await pick(tester, option);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the decisions page's card in Design pages, P9 and P10 waiting on you, in the light theme, "
    'when the window is captured, '
    'then the capture is a desktop drawing.',
    (tester) async {
      await drawCard(tester, Brightness.light);

      final size = await captureWindow(tester, 'page-question.card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's card in Design pages, P9 and P10 waiting on you, in the dark theme, "
    'when the window is captured, '
    'then the capture is a desktop drawing.',
    (tester) async {
      await drawCard(tester, Brightness.dark);

      final size = await captureWindow(tester, 'page-question.card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P9 beside the decisions page given the window, A picked, in the light theme, '
    'when the window is captured, '
    'then the capture is a desktop drawing.',
    (tester) async {
      await drawPicked(tester, Brightness.light, option: optionA);

      final size = await captureWindow(tester, 'page-question.a.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P9 beside the decisions page given the window, A picked, in the dark theme, '
    'when the window is captured, '
    'then the capture is a desktop drawing.',
    (tester) async {
      await drawPicked(tester, Brightness.dark, option: optionA);

      final size = await captureWindow(tester, 'page-question.a.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P9 beside the decisions page given the window, B picked, in the light theme, '
    'when the window is captured, '
    'then the capture is a desktop drawing.',
    (tester) async {
      await drawPicked(tester, Brightness.light, option: optionB);

      final size = await captureWindow(tester, 'page-question.b.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P9 beside the decisions page given the window, B picked, in the dark theme, '
    'when the window is captured, '
    'then the capture is a desktop drawing.',
    (tester) async {
      await drawPicked(tester, Brightness.dark, option: optionB);

      final size = await captureWindow(tester, 'page-question.b.dark');

      expect(size, desktopDrawing);
    },
  );
}
