import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/no_project_fixtures.dart';
import '../support/system.dart';

// Captures of design page 64's *A new chat's project* (agents.md, *Chats
// with no project*; A232), beside its drawings: a new chat from Design
// pages, its project chip's menu open with No project under the projects
// (`menu`), then No project picked (`none`), and Trip plans, a chat in no
// project, open in Chats (`pb`).

/// Opens a new chat from [from], and its project chip's menu, which reads
/// [project].
Future<void> openNewChatsProjects(
  WidgetTester tester, {
  required ChatId from,
  required String project,
}) async {
  openChat(tester, from);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await chooseNewChat(tester);
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(find.widgetWithText(HeaderChip, project));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Picks No project in the open project chip's menu.
Future<void> pickNoProject(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(MenuItem, 'No project'));
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    "Given a new chat from Design pages in kestrel, among the shell's chats, in the light theme, "
    'when its project chip opens its menu and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.chats),
        frame: FakeFrame(),
        seeds: () => 'ab7w',
      );

      await openNewChatsProjects(
        tester,
        from: ChatState.designPages.id,
        project: 'kestrel',
      );

      expect(
        await captureWindow(tester, 'no-project-menu.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given a new chat from Design pages in kestrel, among the shell's chats, in the dark theme, "
    'when its project chip opens its menu and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.chats),
        frame: FakeFrame(),
        seeds: () => 'ab7w',
      );

      await openNewChatsProjects(
        tester,
        from: ChatState.designPages.id,
        project: 'kestrel',
      );

      expect(
        await captureWindow(tester, 'no-project-menu.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given a new chat from Design pages in kestrel, among the shell's chats, in the light theme, "
    'when No project is picked on its project chip and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.chats),
        frame: FakeFrame(),
        seeds: () => 'ab7w',
      );
      await openNewChatsProjects(
        tester,
        from: ChatState.designPages.id,
        project: 'kestrel',
      );

      await pickNoProject(tester);

      expect(
        await captureWindow(tester, 'no-project-picked.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given a new chat from Design pages in kestrel, among the shell's chats, in the dark theme, "
    'when No project is picked on its project chip and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.chats),
        frame: FakeFrame(),
        seeds: () => 'ab7w',
      );
      await openNewChatsProjects(
        tester,
        from: ChatState.designPages.id,
        project: 'kestrel',
      );

      await pickNoProject(tester);

      expect(
        await captureWindow(tester, 'no-project-picked.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Trip plans in no project among the shell's chats, in the light theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: NoProject.backend(), frame: FakeFrame());

      await showChat(tester, NoProject.tripPlans.id);

      expect(
        await captureWindow(tester, 'no-project-chat.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Trip plans in no project among the shell's chats, in the dark theme, "
    'when it opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: NoProject.backend(), frame: FakeFrame());

      await showChat(tester, NoProject.tripPlans.id);

      expect(
        await captureWindow(tester, 'no-project-chat.dark'),
        desktopDrawing,
      );
    },
  );
}
