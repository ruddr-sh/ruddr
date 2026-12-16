import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/projects_rail_test.dart' show footRow, projectView, viewLink;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

// The shell page's phone in its Projects state (`design/shell/index.html`,
// the phone's Projects), and each of the project's views as a screen over
// it (A83).

/// Taps what [finder] finds and waits out what that moves: an agent at work
/// never lets the screen come to rest.
Future<void> tapAndWait(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts the phone on the project drawing's chats and projects, as the
/// page draws them, and kestrel's notes, as the notes state draws them, at
/// the drawing's time.
Future<void> pumpProjects(WidgetTester tester) async {
  setWindowSize(tester, phoneScreen);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ProjectState.chats,
      projects: ProjectState.projects,
      notes: {NotesState.emulator.project: NotesState.notes},
    ),
    clock: drawingClock(ProjectState.drawnAt),
  );
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts the phone on the decisions page's view state: kestrel's and Larch's
/// decisions, at its time.
Future<void> pumpDecisions(WidgetTester tester) async {
  setWindowSize(tester, phoneScreen);
  await pumpApp(
    tester,
    backend: DecisionsView.backend(),
    clock: drawingClock(DecisionsView.drawnAt),
  );
  await readDecisions(tester);
}

/// Shows Projects, on Larch, then opens field_notebook from the foot, every
/// project showing.
Future<void> showFieldNotebookUnfolded(WidgetTester tester) async {
  await tapAndWait(tester, viewLink('Projects'));
  await tapAndWait(tester, footRow('Larch'));
  await tapAndWait(tester, footRow('field_notebook'));
}

/// Shows Projects on field_notebook, the list folded to it, as the page
/// draws the phone's Projects.
Future<void> showFieldNotebook(WidgetTester tester) async {
  await showFieldNotebookUnfolded(tester);
  await tapAndWait(tester, footRow('field_notebook'));
}

/// Shows Projects, on Larch, then kestrel from the foot, the list folded to
/// it.
Future<void> showKestrel(WidgetTester tester) async {
  await tapAndWait(tester, viewLink('Projects'));
  await tapAndWait(tester, footRow('Larch'));
  await tapAndWait(tester, footRow('kestrel'));
  await tapAndWait(tester, footRow('kestrel'));
}

void main() {
  testWidgets(
    "Given the phone's Projects on field_notebook in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpProjects(tester);
      await showFieldNotebook(tester);

      final size = await captureWindow(tester, 'phone-projects.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets("Given the phone's Projects on field_notebook in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's screen.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await pumpProjects(tester);
    await showFieldNotebook(tester);

    final size = await captureWindow(tester, 'phone-projects.dark');

    expect(size, phoneScreen);
  });

  testWidgets(
    "Given the phone's Projects on field_notebook, every project showing, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpProjects(tester);
      await showFieldNotebookUnfolded(tester);

      final size = await captureWindow(tester, 'phone-projects-open.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given the phone's Projects on field_notebook, every project showing, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await pumpProjects(tester);
      await showFieldNotebookUnfolded(tester);

      final size = await captureWindow(tester, 'phone-projects-open.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given field_notebook's Overview open from the phone's Projects in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpProjects(tester);
      await showFieldNotebook(tester);
      await tapAndWait(tester, projectView('Overview'));

      final size = await captureWindow(tester, 'phone-project-overview.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given field_notebook's Overview open from the phone's Projects in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await pumpProjects(tester);
      await showFieldNotebook(tester);
      await tapAndWait(tester, projectView('Overview'));

      final size = await captureWindow(tester, 'phone-project-overview.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given kestrel's Decisions open from the phone's Projects in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpDecisions(tester);
      await showKestrel(tester);
      await tapAndWait(tester, projectView('Decisions'));

      final size = await captureWindow(tester, 'phone-project-decisions.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given kestrel's Decisions open from the phone's Projects in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await pumpDecisions(tester);
      await showKestrel(tester);
      await tapAndWait(tester, projectView('Decisions'));

      final size = await captureWindow(tester, 'phone-project-decisions.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given kestrel's Notes open from the phone's Projects in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpProjects(tester);
      await showKestrel(tester);
      await tapAndWait(tester, projectView('Notes'));

      final size = await captureWindow(tester, 'phone-project-notes.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given kestrel's Notes open from the phone's Projects in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await pumpProjects(tester);
      await showKestrel(tester);
      await tapAndWait(tester, projectView('Notes'));

      final size = await captureWindow(tester, 'phone-project-notes.dark');

      expect(size, phoneScreen);
    },
  );
}
