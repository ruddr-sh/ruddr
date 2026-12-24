import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/note_lines_in_sight_test.dart'
    show beginNoteOn, keyboardComesUp, lineReading;
import '../phone/note_lines_in_sight_test.dart' as phone show openAtFoot;
import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_note_in_sight_test.dart';
import 'review_notes_test.dart' show ctrlClick, dragGutter;

// Captures of a note on a file's last lines (L617): its box over the pill,
// a long one's too; and on the phone, its line above the sheet over the
// keyboard's room.

void main() {
  readsSemantics();

  testWidgets(
    "Given a note begun on a file's last three lines in a review given the window, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openAtFoot(tester, reviewOfLines(60));
      await dragGutter(tester, 'line58', 'line60');

      final size = await captureWindow(tester, 'review-note-at-foot.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note of twenty lines written on a file's last line in a review given the window, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openAtFoot(tester, reviewOfLines(60));
      await ctrlClick(tester, 'line60');
      await writeNote(tester, List.filled(20, 'Why?').join('\n'));

      final size = await captureWindow(tester, 'review-note-at-foot-long.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a note begun on a file's last line in a review on the phone, the keyboard up, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await phone.openAtFoot(tester, 60);
      await beginNoteOn(tester, lineReading('line60'));
      await keyboardComesUp(tester);

      final size = await captureWindow(
        tester,
        'review-note-at-foot-phone.light',
      );

      expect(size, phoneDrawing);
    },
  );
}
