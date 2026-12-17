import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../phone/note_images_test.dart' show larchNote, openNotesOnPhone;
import '../shell/note_images_test.dart'
    show notesWithPicture, openNotes, picture;
import '../shell/notes_test.dart' show noteCard, textField;
import '../shell/quick_note_test.dart'
    show inCorner, noteBox, openNoteDialog, writeNote;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures;
import '../support/keys.dart' show findTip;

// A project's notes holding images (L114): kestrel's Notes with a note
// carrying a made-up picture of Search's empty state, at rest and open; the
// note dialog with a picked picture waiting over its words, its clip at its
// foot; and Larch's Notes on the phone.

/// Draws kestrel's Notes in [brightness], with the note carrying the picture,
/// open when [opened].
Future<void> drawNotes(
  WidgetTester tester,
  Brightness brightness, {
  bool opened = false,
}) async {
  setSystemBrightness(tester, brightness);
  await openNotes(tester, notesWithPicture());
  if (opened) {
    await tester.tap(textField(noteCard("Search's empty state")));
    await settle(tester);
  }
  await decodeCaptures(tester);
}

/// Draws Retry fix in [brightness] with the note dialog open, words in its
/// box and a picked picture waiting over them.
Future<void> drawDialog(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: notesWithPicture(),
    frame: FakeFrame(),
    overrides: [
      GivenImages(
        files: [YourImage(name: 'search.png', bytes: picture)],
      ).override,
    ],
  );
  await deliver(tester);
  await showChat(tester, ChatState.retryFix.id);
  await openNoteDialog(tester);
  await writeNote(tester, 'The empty state needs a hint.', title: 'Search');
  await tester.showKeyboard(noteBox);
  await tester.tap(inCorner(findTip('Attach an image')));
  await settle(tester);
  await decodeCaptures(tester);
}

void main() {
  testWidgets(
    "Given kestrel's Notes, a note carrying a picture, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNotes(tester, Brightness.light);

      expect(await captureWindow(tester, 'l114-notes.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Notes, a note carrying a picture, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNotes(tester, Brightness.dark);

      expect(await captureWindow(tester, 'l114-notes.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Notes, the note carrying a picture open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNotes(tester, Brightness.light, opened: true);

      expect(await captureWindow(tester, 'l114-open.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Notes, the note carrying a picture open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNotes(tester, Brightness.dark, opened: true);

      expect(await captureWindow(tester, 'l114-open.dark'), desktopDrawing);
    },
  );

  testWidgets(
    'Given the note dialog with a picked picture over its words, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDialog(tester, Brightness.light);

      expect(await captureWindow(tester, 'l114-dialog.light'), desktopDrawing);
    },
  );

  testWidgets(
    'Given the note dialog with a picked picture over its words, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDialog(tester, Brightness.dark);

      expect(await captureWindow(tester, 'l114-dialog.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Larch's Notes on the phone, a note carrying a picture, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openNotesOnPhone(tester, larchNote());
      await decodeCaptures(tester);

      expect(await captureWindow(tester, 'l114-phone.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Larch's Notes on the phone, a note carrying a picture, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openNotesOnPhone(tester, larchNote());
      await decodeCaptures(tester);

      expect(await captureWindow(tester, 'l114-phone.dark'), phoneDrawing);
    },
  );
}
