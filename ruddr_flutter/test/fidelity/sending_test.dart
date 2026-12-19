import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../shell/on_its_way_test.dart' show Unwritten;
import '../shell/queue_test.dart' show asked;

/// Opens [chat] in the desktop window, or, given the [row] it reads on the
/// phone's Home, pushes it from there, and lets it come in. A working
/// agent's avatar loops, so it waits only for finite transitions.
Future<void> openOn(WidgetTester tester, ChatId chat, {String? row}) async {
  if (row == null) {
    openChat(tester, chat);
  } else {
    await tester.tap(find.text(row));
  }
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Writes [text] in the composer and presses Send, and lets the message
/// open in.
Future<void> pressSend(WidgetTester tester, String text) async {
  await writeInComposer(tester, text);
  await tester.tap(find.bySemanticsLabel('Send'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Design pages at work, after you asked it for the Projects view.
Unwritten designPagesAtWork() => Unwritten(
  chats: ChatState.chats,
  threads: {
    ChatState.designPages.id: [asked('Draw the Projects view.')],
  },
);

/// Search with its agent done, its thread ending in the agent's reply.
Unwritten searchAtRest() => Unwritten(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: ChatState.searchThread},
);

void main() {
  readsSemantics();

  testWidgets(
    'Given your message on its way to Design pages while its agent works, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: designPagesAtWork(), frame: FakeFrame());
      await openOn(tester, ChatState.designPages.id);
      await pressSend(tester, 'And the same in dark theme.');

      final size = await captureWindow(tester, 'sending.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your message on its way to Design pages while its agent works, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: designPagesAtWork(), frame: FakeFrame());
      await openOn(tester, ChatState.designPages.id);
      await pressSend(tester, 'And the same in dark theme.');

      final size = await captureWindow(tester, 'sending.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your message to Search not sent after 10 s, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: searchAtRest(), frame: FakeFrame());
      await openOn(tester, ChatState.search.id);
      await pressSend(tester, 'B it is.');
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);

      final size = await captureWindow(tester, 'notsent.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your message to Search not sent after 10 s, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: searchAtRest(), frame: FakeFrame());
      await openOn(tester, ChatState.search.id);
      await pressSend(tester, 'B it is.');
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);

      final size = await captureWindow(tester, 'notsent.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your message on its way to Design pages while its agent works, pushed on the phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: designPagesAtWork());
      await openOn(
        tester,
        ChatState.designPages.id,
        row: 'Design pages · kestrel',
      );
      await pressSend(tester, 'And the same in dark theme.');

      final size = await captureWindow(tester, 'phone-sending.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given your message on its way to Design pages while its agent works, pushed on the phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: designPagesAtWork());
      await openOn(
        tester,
        ChatState.designPages.id,
        row: 'Design pages · kestrel',
      );
      await pressSend(tester, 'And the same in dark theme.');

      final size = await captureWindow(tester, 'phone-sending.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given your message to Search not sent after 10 s, pushed on the phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchAtRest());
      await openOn(tester, ChatState.search.id, row: 'Search · Larch');
      await pressSend(tester, 'B it is.');
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);

      final size = await captureWindow(tester, 'phone-notsent.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given your message to Search not sent after 10 s, pushed on the phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s screen.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(tester, backend: searchAtRest());
      await openOn(tester, ChatState.search.id, row: 'Search · Larch');
      await pressSend(tester, 'B it is.');
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);

      final size = await captureWindow(tester, 'phone-notsent.dark');

      expect(size, phoneScreen);
    },
  );
}
