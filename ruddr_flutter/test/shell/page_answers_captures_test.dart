import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../phone/page_answers_test.dart' as phone;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart' show readsSemantics;
import '../support/system.dart';
import 'decision_passing_test.dart' show answerWith;
import 'page_answers_test.dart' show answerWithAll, openP9, p9A, p9B;
import 'page_margin_test.dart' show webWith;

// Captures of your answer that waits for Send notes, read back as its
// options' picks (L218), for the coordinator to hold to the decisions
// page: P9 opened again in the panel, of one choice answered A and of
// several answered A and B, and on the phone, of several, in its page's
// sheet.

void main() {
  readsSemantics();

  testWidgets(
    'Given the decisions page going together and P9 answered with A, waiting for Send notes, in the light theme, '
    'when P9 is opened again in the panel and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Talked,
        questions: [PagesPage.p9],
      );
      await startWithPage(tester, backend, webWith());
      await openP9(tester);
      await answerWith(tester, title: p9A, option: 'A');

      await openP9(tester);
      final size = await captureWindow(tester, 'answer-waits.one.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page going together and P9 of several choices answered with A and B, waiting for Send notes, in the light theme, '
    'when P9 is opened again in the panel and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Talked,
        questions: [PagesPage.p9Several],
      );
      await startWithPage(tester, backend, webWith());
      await openP9(tester);
      await answerWithAll(tester, titles: [p9A, p9B], options: 'A, B');

      await openP9(tester);
      final size = await captureWindow(tester, 'answer-waits.several.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page going together on the phone and P9 of several choices answered with A and B, waiting for Send notes, in the light theme, '
    "when P9 is opened again in its page's sheet and captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Talked,
        questions: [PagesPage.p9Several],
      );
      await phone.startOnPhone(tester, backend);
      await phone.answerP9WithAB(tester);

      await phone.openP9(tester);
      final size = await captureWindow(tester, 'answer-waits.phone.light');

      expect(size, phoneDrawing);
    },
  );
}
