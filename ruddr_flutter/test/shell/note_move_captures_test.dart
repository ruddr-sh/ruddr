import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/system.dart';
import 'note_move_test.dart' show kestrelWithPicture, openMove;
import 'note_images_test.dart' show openNotes;
import 'notes_test.dart' show noteCard;

// Captures of Move to another project (S501): a note open, its Move's menu
// of the projects but its own open under it, in both themes.

void main() {
  final card = noteCard("Search's empty state");

  testWidgets(
    "Given kestrel's note carrying a picture, open on its Notes, in the dark theme, "
    'when you open it, click Move to another project and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openNotes(tester, kestrelWithPicture());
      await openMove(tester, card);

      final size = await captureWindow(tester, 's501-move.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's note carrying a picture, open on its Notes, in the light theme, "
    'when you open it, click Move to another project and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openNotes(tester, kestrelWithPicture());
      await openMove(tester, card);

      final size = await captureWindow(tester, 's501-move.light');

      expect(size, desktopDrawing);
    },
  );
}
