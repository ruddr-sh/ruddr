import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../shell/queue_test.dart' show inThread;

/// Opens the run of Design pages' file calls whole, from the line it rests
/// on, its Write's file, then its 1 more, as the chat page draws B's five
/// lines.
Future<void> openFiles(WidgetTester tester) async {
  await tester.tap(inThread('chat_p4.py'));
  await settle(tester);
  await tester.tap(inThread('1 more'));
  await settle(tester);
}

/// Rests the mouse on the scratchpad's line, as the chat page's B draws it.
Future<void> restOnScratchpad(WidgetTester tester) async {
  final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(pointer.removePointer);
  await pointer.addPointer(location: Offset.zero);
  await pointer.moveTo(tester.getCenter(inThread('Write')));
  await settle(tester);
}

void main() {
  testWidgets("Given Design pages' file calls open in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: FileState.chats,
        threads: {FileState.designPages.id: FileState.thread},
      ),
      frame: FakeFrame(),
    );
    openChat(tester, FileState.designPages.id);
    await settle(tester);
    await openFiles(tester);

    final size = await captureWindow(tester, 'files.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' file calls open in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: FileState.chats,
        threads: {FileState.designPages.id: FileState.thread},
      ),
      frame: FakeFrame(),
    );
    openChat(tester, FileState.designPages.id);
    await settle(tester);
    await openFiles(tester);

    final size = await captureWindow(tester, 'files.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' file calls open in the light theme, "
      "the mouse resting on the scratchpad's line, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: FileState.chats,
        threads: {FileState.designPages.id: FileState.thread},
      ),
      frame: FakeFrame(),
    );
    openChat(tester, FileState.designPages.id);
    await settle(tester);
    await openFiles(tester);
    await restOnScratchpad(tester);

    final size = await captureWindow(tester, 'files-tip.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' file calls open in the dark theme, "
      "the mouse resting on the scratchpad's line, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: FileState.chats,
        threads: {FileState.designPages.id: FileState.thread},
      ),
      frame: FakeFrame(),
    );
    openChat(tester, FileState.designPages.id);
    await settle(tester);
    await openFiles(tester);
    await restOnScratchpad(tester);

    final size = await captureWindow(tester, 'files-tip.dark');

    expect(size, desktopDrawing);
  });
}
