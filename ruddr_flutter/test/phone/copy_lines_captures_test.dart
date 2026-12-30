import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/images.dart' show fakeClipboard;
import '../support/phone.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'code_hold_captures_test.dart' show holdToLine12;
import 'code_hold_test.dart' show lift;
import 'copy_lines_test.dart' show copyIn, noteOver, tapCopy;

// Captures of Copy in a note's sheet on the phone, beside design page 134's
// #copy-a and #copy-done (A657): picker.dart's lines 42 and 43 held in a
// review, and copied; and Files' sheet, with its title and who answers.

/// The review of picker.dart open on the phone, a note's sheet up on its
/// lines 42 and 43.
Future<void> noteOnPick(WidgetTester tester) async {
  await openReviewOnPhone(tester, ReviewPage.backend());
  await openOnPhone(tester, 'picker.dart');
  await noteOver(
    tester,
    phoneText('if (model == state) return;'),
    phoneText('state = model;'),
  );
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a note's sheet on picker.dart 42–43 on the phone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await noteOnPick(tester);

      final size = await captureWindow(tester, 'a657/sheet.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note's sheet on picker.dart 42–43 on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await noteOnPick(tester);

      final size = await captureWindow(tester, 'a657/sheet.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given picker.dart 42–43 copied from their sheet on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      fakeClipboard(tester);
      await noteOnPick(tester);
      await tapCopy(tester, copyIn(inReviewSheet));

      final size = await captureWindow(tester, 'a657/copied.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given picker.dart 42–43 copied from their sheet on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      fakeClipboard(tester);
      await noteOnPick(tester);
      await tapCopy(tester, copyIn(inReviewSheet));

      final size = await captureWindow(tester, 'a657/copied.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note's sheet on socket_path.dart 8–12 in Files on the phone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await lift(tester, await holdToLine12(tester));

      final size = await captureWindow(tester, 'a657/files.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a note's sheet on socket_path.dart 8–12 in Files on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await lift(tester, await holdToLine12(tester));

      final size = await captureWindow(tester, 'a657/files.dark');

      expect(size, phoneDrawing);
    },
  );
}
