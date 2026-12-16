import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart' show ProjectRow;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;

// Captures of design page 63's desktop (navigation.md, *One + per page*;
// A233): Chats' head, Design pages open, the pointer on + for New chat,
// Bring in beside it; and Projects' head, kestrel's Overview open and its
// projects unfolded, the pointer on + for New project, the list ending at
// its last project.

/// Starts a desktop window as big as a drawing on the shell's chats, at
/// rest, and opens Design pages.
Future<void> showDesignPages(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    frame: FakeFrame(),
  );
  openChat(tester, ChatState.designPages.id);
  await settle(tester);
}

/// The page's Chats: Design pages open, the pointer resting on +.
Future<void> showChatsPlus(WidgetTester tester) async {
  await showDesignPages(tester);
  await restOn(tester, plusButton);
}

/// The page's Projects: kestrel's Overview, its projects unfolded, the pointer
/// resting on +.
Future<void> showProjectsPlus(WidgetTester tester) async {
  await showDesignPages(tester);
  await showProject(tester, Projects.kestrel.id);
  await tester.tap(find.widgetWithText(ProjectRow, 'kestrel'));
  await settle(tester);
  await restOn(tester, plusButton);
}

void main() {
  testWidgets('Given Design pages open in the light theme, '
      "when the pointer rests on Chats' + and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showChatsPlus(tester);

    expect(await captureWindow(tester, 'plus-chats.light'), desktopDrawing);
  });

  testWidgets('Given Design pages open in the dark theme, '
      "when the pointer rests on Chats' + and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showChatsPlus(tester);

    expect(await captureWindow(tester, 'plus-chats.dark'), desktopDrawing);
  });

  testWidgets(
    "Given kestrel's Overview open in Projects, its projects unfolded, in the light theme, "
    "when the pointer rests on Projects' + and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showProjectsPlus(tester);

      expect(
        await captureWindow(tester, 'plus-projects.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given kestrel's Overview open in Projects, its projects unfolded, in the dark theme, "
    "when the pointer rests on Projects' + and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showProjectsPlus(tester);

      expect(await captureWindow(tester, 'plus-projects.dark'), desktopDrawing);
    },
  );
}
