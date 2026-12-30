import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/project_terminals.dart' show projectViewNamed;
import '../support/system.dart';

/// Taps [text] and waits out what it moves.
Future<void> tapAndWait(WidgetTester tester, String text) =>
    tapOnAndWait(tester, find.text(text));

/// Taps what [on] finds and waits out what it moves: an agent at work never
/// lets the window come to rest.
Future<void> tapOnAndWait(WidgetTester tester, Finder on) async {
  await tester.tap(on);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens Observações, then Projects, which opens on its project's Overview,
/// as the page draws the project state.
Future<void> openFieldNotebook(WidgetTester tester) async {
  await showChat(tester, ProjectState.observacoes.id);
  await tapAndWait(tester, 'Projects');
}

/// Opens Design pages, then Projects, on kestrel, then its Notes, and opens
/// its first note with a click past the end of its title, as the page draws
/// the notes state.
Future<void> openKestrelsNotes(WidgetTester tester) async {
  await showChat(tester, ChatState.designPages.id);
  await tapAndWait(tester, 'Projects');
  await tapOnAndWait(tester, projectViewNamed('Notes'));
  await tester.tapAt(
    tester.getRect(find.text(NotesState.emulator.title)).centerRight -
        const Offset(2, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets('Given the project drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ProjectState.chats,
        projects: ProjectState.projects,
      ),
      frame: FakeFrame(),
      clock: drawingClock(ProjectState.drawnAt),
    );
    await openFieldNotebook(tester);

    final size = await captureWindow(tester, 'project.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the project drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ProjectState.chats,
        projects: ProjectState.projects,
      ),
      frame: FakeFrame(),
      clock: drawingClock(ProjectState.drawnAt),
    );
    await openFieldNotebook(tester);

    final size = await captureWindow(tester, 'project.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the notes drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ProjectState.chats,
        projects: ProjectState.projects,
        notes: {NotesState.emulator.project: NotesState.notes},
      ),
      frame: FakeFrame(),
      clock: drawingClock(ProjectState.drawnAt),
    );
    await openKestrelsNotes(tester);

    final size = await captureWindow(tester, 'notes.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the notes drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ProjectState.chats,
        projects: ProjectState.projects,
        notes: {NotesState.emulator.project: NotesState.notes},
      ),
      frame: FakeFrame(),
      clock: drawingClock(ProjectState.drawnAt),
    );
    await openKestrelsNotes(tester);

    final size = await captureWindow(tester, 'notes.dark');

    expect(size, desktopDrawing);
  });
}
