import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../shell/page_threads_one_view_test.dart'
    show openOverFile, openOverPage, openOverReview, two;
import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import '../support/system.dart';

// Captures of the same thread whole in the phone's sheet over a page, over a
// file and over a review's code (A534), for the coordinator to hold the
// three to one frame.

void main() {
  readsSemantics();

  testWidgets(
    'Given two threads on the decisions page on the phone, in the light theme, '
    'when the first is opened whole and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOverPage(tester, two, two[0].words);

      final size = await captureWindow(tester, 'a534/over-page.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given two threads on the decisions page on the phone, in the dark theme, '
    'when the first is opened whole and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOverPage(tester, two, two[0].words);

      final size = await captureWindow(tester, 'a534/over-page.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given two threads on a file's lines on the phone, in the light theme, "
    'when the first is opened whole and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOverFile(tester, two, two[0].words);

      final size = await captureWindow(tester, 'a534/over-file.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given two threads on a file's lines on the phone, in the dark theme, "
    'when the first is opened whole and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOverFile(tester, two, two[0].words);

      final size = await captureWindow(tester, 'a534/over-file.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given two threads on a review's lines on the phone, in the light theme, "
    'when the first is opened whole and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOverReview(tester, two, two[0].words);

      final size = await captureWindow(tester, 'a534/over-review.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given two threads on a review's lines on the phone, in the dark theme, "
    'when the first is opened whole and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOverReview(tester, two, two[0].words);

      final size = await captureWindow(tester, 'a534/over-review.dark');

      expect(size, phoneDrawing);
    },
  );
}
