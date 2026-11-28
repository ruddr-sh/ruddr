import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';

import '../shell/projects_rail_test.dart'
    show footRow, projectView, showView, viewLink;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of design page 40's sections 1 and 2 (polish.md, *1* and *2*;
// L249): the projects' foot folded and unfolded, New project folding with
// them, on the desktop and the phone; and the Overview's + for New chat,
// its tip showing, and on the phone's app bar.

/// The chats of five projects, pebble_sync's Retry fix asking an Allow?.
FakeBackend fiveProjects() => FakeBackend(chats: ChatState.atRest);

/// Starts the phone on [backend], Home in Projects.
Future<void> showPhoneProjects(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await tester.tap(viewLink('Projects'));
  await settle(tester);
}

void main() {
  testWidgets('Given the chats of five projects, in the light theme, '
      'when Projects opens on Larch, its projects folded, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: fiveProjects());
    await showView(tester, 'Projects');

    final size = await captureWindow(tester, 'polish-projects-fold.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the chats of five projects, in the light theme, '
      'when Projects opens on Larch, its projects unfolded, and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: fiveProjects());
    await showView(tester, 'Projects');
    await tester.tap(footRow('Larch'));
    await settle(tester);

    final size = await captureWindow(tester, 'polish-projects-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the chats of five projects on the phone, in the light theme, '
    'when Home shows Projects on Larch, its projects folded, and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneProjects(tester, fiveProjects());

      final size = await captureWindow(
        tester,
        'phone-polish-projects-fold.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the chats of five projects on the phone, in the light theme, '
    'when Home shows Projects on Larch, its projects unfolded, and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneProjects(tester, fiveProjects());
      await tester.tap(footRow('Larch'));
      await settle(tester);

      final size = await captureWindow(
        tester,
        'phone-polish-projects-open.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's Overview open in Projects, in the light theme, "
    'when the pointer rests on its + for New chat and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ProjectState.chats),
        clock: drawingClock(ProjectState.drawnAt),
      );
      await showProject(tester, Projects.fieldNotebook.id);
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(pointer.removePointer);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(
        tester.getCenter(
          find.descendant(
            of: find.byType(ProjectPageView),
            matching: find.byType(OverviewNewChat),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'polish-overview-plus.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the chats of five projects on the phone, in the light theme, '
    "when Larch's Overview opens and the window is captured, "
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneProjects(tester, fiveProjects());
      await tester.tap(projectView('Overview'));
      await settle(tester);

      final size = await captureWindow(
        tester,
        'phone-polish-overview-plus.light',
      );

      expect(size, phoneDrawing);
    },
  );
}
