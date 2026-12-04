import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart' show rightClick;
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of a new chat's draft keeping its row (design page 51,
// `#draft`; shell.md, *A new chat's draft keeps its row*; A206), for the
// coordinator to hold to the page's drawing: a new chat left with "Can the
// retry back off once the queue's empty?" among the shell page's chats.

/// The words the new chat is left with.
const _words = "Can the retry back off once the queue's empty?";

/// Opens [chat] in the window and lets it fade in.
Future<void> _showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts the desktop at the drawing's size in [brightness], on the shell
/// page's chats at rest with Search open, and leaves a new chat with
/// [_words] for Search.
Future<void> _leaveOnDesktop(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    frame: FakeFrame(),
    seeds: () => 'as56',
  );
  await _showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await writeInComposer(tester, _words);
  await _showChat(tester, ChatState.search.id);
}

void main() {
  testWidgets(
    'Given a new chat left with its words for Search, in the light theme, '
    'when the desktop lists All and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _leaveOnDesktop(tester, Brightness.light);

      final size = await captureWindow(tester, 'draft-row.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new chat left with its words for Search, in the dark theme, '
    'when the desktop lists All and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _leaveOnDesktop(tester, Brightness.dark);

      final size = await captureWindow(tester, 'draft-row.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new chat left with its words for Search, in the light theme, '
    'when the desktop lists Focus and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _leaveOnDesktop(tester, Brightness.light);
      await lookThrough(tester, 'Focus');

      final size = await captureWindow(tester, 'draft-row-focus.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new chat left with its words for Search, in the light theme, "
    "when its row is right-clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _leaveOnDesktop(tester, Brightness.light);
      await rightClick(tester, chatRowOf('New chat'));
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'draft-row-menu.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new chat on the phone left with its words by Android's Back, in the light theme, "
    "when Home shows and the window is captured, "
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        seeds: () => 'as56',
      );
      await chooseNewChat(tester);
      await settle(tester);
      await writeInComposer(tester, _words);
      await tester.binding.handlePopRoute();
      await settle(tester);

      final size = await captureWindow(tester, 'phone-draft-row.light');

      expect(size, phoneDrawing);
    },
  );
}
