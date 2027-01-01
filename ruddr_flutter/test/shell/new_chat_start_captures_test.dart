import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/new_chat_start.dart';
import '../support/phone.dart';
import '../support/system.dart';

void main() {
  testWidgets(
    'Given Retry fix at work, and a new chat on the desktop whose first message was sent, '
    'when the window is captured while the server holds its start, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(
        chats: chatsWith(atWork: {'Retry fix'}),
        clock: drawingClock(),
      )..launchesAtRest = true;
      holdLaunches(backend);
      setWindowSize(tester, desktopDrawing);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await sendFromNewChat(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'new-chat-sent.desktop');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix at work, and a new chat on the desktop whose first message was sent, '
    'when its agent starts and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(
        chats: chatsWith(atWork: {'Retry fix'}),
        clock: drawingClock(),
      )..launchesAtRest = true;
      final held = holdLaunches(backend);
      setWindowSize(tester, desktopDrawing);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        seeds: () => 'as56',
      );
      await sendFromNewChat(tester);
      await settle(tester);

      held.complete();
      await deliver(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'new-chat-started.desktop');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Retry fix at work, and a new chat on the phone whose first message was sent, '
    'when the window is captured while the server holds its start, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(
        chats: chatsWith(atWork: {'Retry fix'}),
        clock: drawingClock(),
      )..launchesAtRest = true;
      holdLaunches(backend);
      setWindowSize(tester, narrowPhone);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await chooseNewChat(tester);
      await settle(tester);
      await sendOnPhone(tester);
      await settle(tester);

      final size = await captureWindow(tester, 'new-chat-sent.phone');

      expect(size, narrowPhone);
    },
  );

  testWidgets(
    'Given Retry fix at work, and a new chat on the phone whose first message was sent, '
    'when its agent starts and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(
        chats: chatsWith(atWork: {'Retry fix'}),
        clock: drawingClock(),
      )..launchesAtRest = true;
      final held = holdLaunches(backend);
      setWindowSize(tester, narrowPhone);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await chooseNewChat(tester);
      await settle(tester);
      await sendOnPhone(tester);
      await settle(tester);

      held.complete();
      await deliver(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'new-chat-started.phone');

      expect(size, narrowPhone);
    },
  );
}
