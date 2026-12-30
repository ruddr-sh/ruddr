import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/post_cards.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_pull_test.dart' show postAtFoot;

// Captures of Post review's sheet on the phone (A725), for the coordinator to
// hold to design page 145's `#phone`: five comments, and Post review at the
// code's foot once a tap on one took you there.

Future<void> _sheet(WidgetTester tester) async {
  await openReviewOnPhone(tester, harborBackend(comments: fiveComments));
  await tester.tap(postAtFoot);
  await letPageSettle(tester);
}

/// The code at line 150, its thread left, Post review at its foot.
Future<void> _code(WidgetTester tester) async {
  await _sheet(tester);
  await pressPostLine(tester, 'Close it on every way out.');
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given Post review's sheet on the phone, five comments on it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _sheet(tester);

      final size = await captureWindow(tester, 'a725/phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Post review's sheet on the phone, five comments on it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _sheet(tester);

      final size = await captureWindow(tester, 'a725/phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's code at line 150, come to from its comment on Post review's sheet, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _code(tester);

      final size = await captureWindow(tester, 'a725/phone-code.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the phone's code at line 150, come to from its comment on Post review's sheet, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _code(tester);

      final size = await captureWindow(tester, 'a725/phone-code.dark');

      expect(size, phoneDrawing);
    },
  );
}
