import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/system_drops.dart';

// Captures of a chat that takes what's dragged from another app (A541), which
// no page draws: the line around its box while the drag is over the chat.

void main() {
  testWidgets('Given Search open in the light theme, '
      'when a file is dragged over its thread and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    final drops = GivenDrops();
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      overrides: [drops.given, GivenImages().override],
    );
    await showChat(tester, ChatState.search.id);

    await drops.drag(tester, find.byType(ThreadView));
    await settle(tester);
    final size = await captureWindow(tester, 'dragged-over.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search open in the dark theme, '
      'when a file is dragged over its thread and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    final drops = GivenDrops();
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      overrides: [drops.given, GivenImages().override],
    );
    await showChat(tester, ChatState.search.id);

    await drops.drag(tester, find.byType(ThreadView));
    await settle(tester);
    final size = await captureWindow(tester, 'dragged-over.dark');

    expect(size, desktopDrawing);
  });
}
