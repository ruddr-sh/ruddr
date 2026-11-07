import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

void main() {
  group('Given the chat state,', () {
    testWidgets('when it is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        frame: FakeFrame(),
      );
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so the
      // capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      // The page draws the run open.
      await tester.tap(find.text('cmdr agent send reviewer'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'chat.light');

      expect(size, desktopDrawing);
    });

    testWidgets('when it is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.chats,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        frame: FakeFrame(),
      );
      openChat(tester, ChatState.search.id);
      // Design pages' agent works and its avatar never comes to rest, so the
      // capture waits out the rest's motion instead.
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      // The page draws the run open.
      await tester.tap(find.text('cmdr agent send reviewer'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'chat.dark');

      expect(size, desktopDrawing);
    });
  });

  group('Given an empty window, with no chats and none open,', () {
    testWidgets('when it is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, frame: FakeFrame());

      final size = await captureWindow(tester, 'empty.light');

      expect(size, desktopDrawing);
    });

    testWidgets('when it is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, frame: FakeFrame());

      final size = await captureWindow(tester, 'empty.dark');

      expect(size, desktopDrawing);
    });
  });
}
