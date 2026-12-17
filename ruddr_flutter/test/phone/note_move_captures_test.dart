import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../shell/note_move_test.dart' show openMove;
import '../shell/notes_test.dart' show noteCard;
import '../support/captures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'note_images_test.dart' show larchNote, openNotesOnPhone;

// A capture of Move to another project on the phone (S501): the open
// note's Move, its projects but its own as the phone's sheet.

void main() {
  final card = noteCard("Search's empty state");

  testWidgets(
    "Given Larch's note carrying a picture, on the phone, in the light theme, "
    'when you open it, tap Move to another project and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openNotesOnPhone(tester, larchNote());
      await openMove(tester, card);

      final size = await captureWindow(tester, 's501-move-phone.light');

      expect(size, phoneDrawing);
    },
  );
}
