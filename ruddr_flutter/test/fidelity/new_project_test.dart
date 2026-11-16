import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/new_project.dart';
import 'package:ruddr_flutter/src/shell/project_colour.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/new_project_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Design page 17's round 2, a project of your own (A94): +, the projects'
// foot, New project's sheet, its folders, another folder typed, and a
// project's colour later, each on the desktop in both themes, beside the
// page's drawings.

/// Moves a mouse onto what [finder] finds, letting what that starts end.
Future<void> rest(WidgetTester tester, Finder finder) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(finder));
  await settle(tester);
}

/// The page's `plus` state: Design pages open, +'s menu open.
Future<void> showPlus(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    ProjectOfYourOwn.backend(),
    chat: ChatState.designPages.id,
  );
  await tester.tap(plusButton);
  await settle(tester);
}

/// The page's `foot` state: herdr open in Projects, its projects unfolded,
/// the mouse on New project at their foot.
Future<void> showFoot(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    ProjectOfYourOwn.backend(),
    chat: ChatState.designPages.id,
  );
  await showProject(tester, Projects.herdr.id, page: null);
  await tester.tap(find.widgetWithText(ProjectRow, 'herdr'));
  await settle(tester);
  await rest(tester, find.byType(NewProjectRow));
}

/// The page's `newa` state: New project's sheet, on weather_app.
Future<void> showSheet(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    ProjectOfYourOwn.backend(),
    chat: ChatState.designPages.id,
  );
  await openNewProject(tester);
}

/// New project's sheet on the phone, on weather_app, its faces in one row
/// (L143).
Future<void> showPhoneSheet(WidgetTester tester) async {
  await showAgentsPageOnPhone(tester, ProjectOfYourOwn.backend());
  await openNewProject(tester);
}

/// The page's `fold` state: the sheet's folders open.
Future<void> showFolders(WidgetTester tester) async {
  await showSheet(tester);
  await tester.tap(inNewProject('weather_app'));
  await settle(tester);
}

/// The page's `path` state: Another folder…, `~/Codes/sk` typed.
Future<void> showPath(WidgetTester tester) async {
  await showFolders(tester);
  await tester.tap(
    find.byWidgetPredicate(
      (widget) => widget is MenuItem && widget.label == 'Another folder…',
    ),
  );
  await settle(tester);
  await tester.enterText(
    find
        .descendant(
          of: find.byType(NewProjectSheet),
          matching: find.byType(EditableText),
        )
        .first,
    '~/Codes/sk',
  );
  await settle(tester);
}

/// The page's `edit` state: pebble_sync's Overview, its colour open, the
/// mouse on cyan.
Future<void> showColour(WidgetTester tester) async {
  await showAgentsPage(tester, ProjectOfYourOwn.backend());
  await showProject(tester, Projects.pebbleSync.id);
  await tester.tap(find.byType(ProjectColourDot));
  await settle(tester);
  await rest(tester, swatchOf('cyan'));
}

void main() {
  testWidgets('Given the plus drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPlus(tester);

    final size = await captureWindow(tester, 'project-plus.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the plus drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPlus(tester);

    final size = await captureWindow(tester, 'project-plus.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the projects' foot drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showFoot(tester);

    final size = await captureWindow(tester, 'project-foot.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the projects' foot drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showFoot(tester);

    final size = await captureWindow(tester, 'project-foot.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the sheet drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showSheet(tester);

    final size = await captureWindow(tester, 'project-sheet.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the sheet drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showSheet(tester);

    final size = await captureWindow(tester, 'project-sheet.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the sheet on the phone in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneSheet(tester);

    final size = await captureWindow(tester, 'project-sheet-phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the sheet on the phone in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneSheet(tester);

    final size = await captureWindow(tester, 'project-sheet-phone.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the folders drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showFolders(tester);

    final size = await captureWindow(tester, 'project-folders.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the folders drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showFolders(tester);

    final size = await captureWindow(tester, 'project-folders.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the another folder drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPath(tester);

    final size = await captureWindow(tester, 'project-path.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the another folder drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPath(tester);

    final size = await captureWindow(tester, 'project-path.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the colour drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showColour(tester);

    final size = await captureWindow(tester, 'project-colour.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the colour drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showColour(tester);

    final size = await captureWindow(tester, 'project-colour.dark');

    expect(size, desktopDrawing);
  });
}
