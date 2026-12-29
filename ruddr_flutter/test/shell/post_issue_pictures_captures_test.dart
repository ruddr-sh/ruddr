import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import 'post_issue_pictures_test.dart';

// Captures of Post as an issue on a note with pictures (A618), for the
// coordinator: the line under its Text that says they stay in the note.

const _text = 'Its chip [image 1] stays red, and here [image 2] it goes blue.';

void main() {
  testWidgets(
    'Given Post as an issue open on a note with a picture on the desktop, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openSheet(
        tester,
        PostedNotes(
          Projects.kestrel,
          'Its chip [image 1] stays red.',
          pictures: 1,
        ),
      );

      final size = await captureWindow(tester, 'a618/sheet-picture.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Post as an issue open on a note with two pictures on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openSheetOnPhone(
        tester,
        PostedNotes(Projects.larch, _text, pictures: 2),
      );

      final size = await captureWindow(tester, 'a618/sheet-pictures.dark');

      expect(size, phoneDrawing);
    },
  );
}
