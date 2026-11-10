import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// Starts the phone's list on the page's chats, as Home holds it.
Future<void> pumpList(WidgetTester tester) async {
  await pumpFrame(
    tester,
    const PhoneList(),
    backend: FakeBackend(chats: ChatState.chats),
  );
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts Search's chat on the phone with its run open, as the desktop's
/// chat drawing has it.
Future<void> pumpSearch(WidgetTester tester) async {
  await pumpFrame(
    tester,
    PhoneChat(chat: ChatState.search.id),
    backend: FakeBackend(
      chats: ChatState.chats,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
  );
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(inThread('Ask the reviewer to compare A and B'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts Retry fix's chat on the phone as the failed drawing has it: its
/// Allow? unanswered until Claude stopped at its own dialog.
Future<void> pumpFailed(WidgetTester tester) async {
  var now = FailedState.askedAt;
  final backend = FakeBackend(
    chats: FailedState.chats(FailedState.asking),
    threads: {ChatState.retryFix.id: FailedState.thread},
  )..screens[ChatState.retryFix.id] = FailedState.screen;
  await pumpFrame(
    tester,
    PhoneChat(chat: ChatState.retryFix.id),
    backend: backend,
    clock: Clock(() => now),
  );
  await tester.pump(motionLimit);
  await tester.pump();
  now = FailedState.drawnAt;
  backend.chats = FailedState.chats(FailedState.blocked);
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts a new chat opened from Search on the phone, with its role chip's
/// menu open, as the new-chat drawing has it.
Future<void> pumpSheet(WidgetTester tester) async {
  await pumpFrame(
    tester,
    const Ground(child: ChatArea()),
    backend: FakeBackend(chats: ChatState.chats),
    seeds: () => 'as56',
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(ChatArea)),
  );
  container.read(openChatIdProvider.notifier).open(ChatState.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  container.read(newChatProvider.notifier).open();
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(find.widgetWithText(HeaderChip, 'Coordinator'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets('Given the phone\'s list in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpList(tester);

    final size = await captureWindow(tester, 'phone-list.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the phone\'s list in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpList(tester);

    final size = await captureWindow(tester, 'phone-list.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Search\'s chat on the phone in the light theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpSearch(tester);

    final size = await captureWindow(tester, 'phone-chat.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Search\'s chat on the phone in the dark theme, '
      'when the screen is captured, '
      'then the capture is the size of the phone\'s drawing.', (tester) async {
    setPhoneDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpSearch(tester);

    final size = await captureWindow(tester, 'phone-chat.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given Retry fix\'s chat on the phone, as the failed drawing has it, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpFailed(tester);

      final size = await captureWindow(tester, 'phone-failed.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Retry fix\'s chat on the phone, as the failed drawing has it, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpFailed(tester);

      final size = await captureWindow(tester, 'phone-failed.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a new chat\'s role menu open on the phone in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpSheet(tester);

      final size = await captureWindow(tester, 'phone-sheet.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a new chat\'s role menu open on the phone in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpSheet(tester);

      final size = await captureWindow(tester, 'phone-sheet.dark');

      expect(size, phoneDrawing);
    },
  );
}
