import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/list_runs_on_test.dart' show avatarOf, startOn;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/models_page_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

// Design page 97 v4's Model and effort, its states rest and ctrl, in the
// light and the dark theme (A395).

void main() {
  testWidgets(
    "Given Search open among the shell page's chats on page 97's models, in the light theme, "
    "when the pointer rests on Triage's avatar and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await startOn(
        tester,
        ModelsPage.backend(ModelsPage.chats),
        open: ChatState.search.id,
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(avatarOf('Triage')));
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'list-models.rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open among the shell page's chats on page 97's models, in the dark theme, "
    "when the pointer rests on Triage's avatar and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await startOn(
        tester,
        ModelsPage.backend(ModelsPage.chats),
        open: ChatState.search.id,
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(avatarOf('Triage')));
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'list-models.rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open among the shell page's chats on page 97's models, in the light theme, "
    'when Ctrl is held and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await startOn(
        tester,
        ModelsPage.backend(ModelsPage.chats),
        open: ChatState.search.id,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      final size = await captureWindow(tester, 'list-models.ctrl.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search open among the shell page's chats on page 97's models, in the dark theme, "
    'when Ctrl is held and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await startOn(
        tester,
        ModelsPage.backend(ModelsPage.chats),
        open: ChatState.search.id,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      final size = await captureWindow(tester, 'list-models.ctrl.dark');

      expect(size, desktopDrawing);
    },
  );
}
