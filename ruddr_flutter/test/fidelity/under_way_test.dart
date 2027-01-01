import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../shell/live_line_test.dart' show chatsWith;
import '../shell/waits_for_test.dart' show clickCode, holdWork;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';

// Captures of design page 40's section 3 (polish.md, *3*; L252): a working
// chat's line, its face moving, and Code's face while it reads kestrel's work.

void main() {
  testWidgets(
    'Given Design pages working with no words from hc, in the light theme, '
    'when its chat opens and the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      tester.view
        ..physicalSize = desktopDrawing
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: chatsWith(ChatState.designPages)),
      );
      await showChat(tester, ChatState.designPages.id);

      final size = await captureWindow(tester, 'l252/working-line.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview, the server holding kestrel's work, in the light theme, "
    'when Code is clicked, 600 ms pass, its face fades in and the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = CodeWork.backend();
      holdWork(backend);
      await startOnKestrel(tester, backend);
      await clickCode(tester, const Duration(milliseconds: 600));
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'l252/code-reading.light');

      expect(size, desktopDrawing);
    },
  );
}
