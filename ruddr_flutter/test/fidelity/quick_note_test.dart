import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/quick_note_test.dart'
    show
        keepNote,
        noteButton,
        notesBackend,
        openNoteDialog,
        startWith,
        writeNote;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

// A note from anywhere (A88), beside design page 20's v2, each of its
// states with Retry fix open, a chat of pebble_sync: the note button with
// its tip, its dialog with words in its box, and the notification the
// dialog folds into once the note is kept.

/// The words page 20's dialog holds.
const drawnWords =
    'The retry chip should read the last try, not the last error. '
    'Check the reconnect path too.';

/// Starts the app in [brightness] with Retry fix open.
Future<void> showRetryFix(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWith(tester, notesBackend(), chat: ChatState.retryFix.id);
}

/// Rests the pointer on the note button until its tip shows.
Future<void> restOnNoteButton(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(noteButton));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Opens the dialog and writes page 20's words in its box.
Future<void> writeDrawnNote(WidgetTester tester) async {
  await openNoteDialog(tester);
  await writeNote(tester, drawnWords);
  await settle(tester);
}

void main() {
  testWidgets('Given Retry fix open in the light theme, '
      'when the pointer rests on the note button and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showRetryFix(tester, Brightness.light);
    await restOnNoteButton(tester);

    final size = await captureWindow(tester, 'quick-note-bar.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Retry fix open in the dark theme, '
      'when the pointer rests on the note button and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showRetryFix(tester, Brightness.dark);
    await restOnNoteButton(tester);

    final size = await captureWindow(tester, 'quick-note-bar.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Retry fix open in the light theme, '
      "when the note dialog opens with page 20's words in it and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showRetryFix(tester, Brightness.light);
    await writeDrawnNote(tester);

    final size = await captureWindow(tester, 'quick-note-card.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Retry fix open in the dark theme, '
      "when the note dialog opens with page 20's words in it and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showRetryFix(tester, Brightness.dark);
    await writeDrawnNote(tester);

    final size = await captureWindow(tester, 'quick-note-card.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Retry fix open in the light theme, '
      "when page 20's note is kept and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showRetryFix(tester, Brightness.light);
    await writeDrawnNote(tester);
    await keepNote(tester);

    final size = await captureWindow(tester, 'quick-note-kept.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Retry fix open in the dark theme, '
      "when page 20's note is kept and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    await showRetryFix(tester, Brightness.dark);
    await writeDrawnNote(tester);
    await keepNote(tester);

    final size = await captureWindow(tester, 'quick-note-kept.dark');

    expect(size, desktopDrawing);
  });
}
