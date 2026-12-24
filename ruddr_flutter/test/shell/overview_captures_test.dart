import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/projects_test.dart' show tapAndSettle;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/overview.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'projects_rail_test.dart' show projectView, viewLink;

/// Captures of a project's Overview with a team of 26 (design page 118's
/// `#overview-on`), for the coordinator to hold to the page.
void main() {
  testWidgets(
    'Given a project whose chat has a team of 26, in the light theme, '
    'when its Overview is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: teamOf26(),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);
      final size = await captureWindow(tester, 'overview-on.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given a project whose chat has a team of 26, in the dark theme, '
      'when its Overview is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: teamOf26(),
      clock: drawingClock(ProjectState.drawnAt),
    );

    await showProject(tester, Projects.fieldNotebook.id);
    final size = await captureWindow(tester, 'overview-on.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given a project whose chat has a team of 26, in the light theme, '
    'when its Overview is captured on the phone, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: teamOf26(),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, projectView('Overview'));
      final size = await captureWindow(tester, 'overview-on-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given a project whose chat has a team of 26, in the dark theme, '
      'when its Overview is captured on the phone, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    setPhoneDrawingSize(tester);
    await pumpApp(
      tester,
      backend: teamOf26(),
      clock: drawingClock(ProjectState.drawnAt),
    );

    await tapAndSettle(tester, viewLink('Projects'));
    await tapAndSettle(tester, projectView('Overview'));
    final size = await captureWindow(tester, 'overview-on-phone.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given a project whose chat has a team of 26, in the light theme, '
    'when its Overview is captured in a window 1100 wide, '
    'then the capture is the size of that window.',
    (tester) async {
      const window = Size(1100, 800);
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, window);
      await pumpApp(
        tester,
        backend: teamOf26(),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);
      final size = await captureWindow(tester, 'overview-on-1100.light');

      expect(size, window);
    },
  );

  testWidgets('Given a project whose chat has a team of 26, in the dark theme, '
      'when its Overview is captured in a window 1100 wide, '
      'then the capture is the size of that window.', (tester) async {
    const window = Size(1100, 800);
    setSystemBrightness(tester, Brightness.dark);
    setWindowSize(tester, window);
    await pumpApp(
      tester,
      backend: teamOf26(),
      clock: drawingClock(ProjectState.drawnAt),
    );

    await showProject(tester, Projects.fieldNotebook.id);
    final size = await captureWindow(tester, 'overview-on-1100.dark');

    expect(size, window);
  });

  testWidgets(
    'Given a project whose chat has a team of 26, in the light theme, '
    'when its Overview is captured in a window 1000 wide, '
    'then the capture is the size of that window.',
    (tester) async {
      const window = Size(1000, 800);
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, window);
      await pumpApp(
        tester,
        backend: teamOf26(),
        clock: drawingClock(ProjectState.drawnAt),
      );

      await showProject(tester, Projects.fieldNotebook.id);
      final size = await captureWindow(tester, 'overview-on-1000.light');

      expect(size, window);
    },
  );

  testWidgets('Given a project whose chat has a team of 26, in the dark theme, '
      'when its Overview is captured in a window 1000 wide, '
      'then the capture is the size of that window.', (tester) async {
    const window = Size(1000, 800);
    setSystemBrightness(tester, Brightness.dark);
    setWindowSize(tester, window);
    await pumpApp(
      tester,
      backend: teamOf26(),
      clock: drawingClock(ProjectState.drawnAt),
    );

    await showProject(tester, Projects.fieldNotebook.id);
    final size = await captureWindow(tester, 'overview-on-1000.dark');

    expect(size, window);
  });
}
