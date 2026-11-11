import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'opened_message_test.dart' show formattedFirst, formattedWords;
import 'your_turns_test.dart' show reviewerMail;

/// Opens Search with [thread] among [chats] in a desktop window.
Future<void> openOnDesktop(
  WidgetTester tester, {
  required List<Chat> chats,
  required List<ThreadItem> thread,
}) async {
  await pumpApp(
    tester,
    backend: FakeBackend(chats: chats, threads: {ChatState.search.id: thread}),
    frame: FakeFrame(),
  );
  openChat(tester, ChatState.search.id);
  // Design pages' agent works and its avatar never comes to rest, so the
  // capture waits out the rest's motion instead.
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens Search with [thread] among [chats] on the phone.
Future<void> openOnPhone(
  WidgetTester tester, {
  required List<Chat> chats,
  required List<ThreadItem> thread,
}) async {
  await pumpFrame(
    tester,
    PhoneChat(chat: ChatState.search.id),
    backend: FakeBackend(chats: chats, threads: {ChatState.search.id: thread}),
  );
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks [what] in the thread and lets the resulting motion settle.
Future<void> clickLine(WidgetTester tester, String what) async {
  await tester.tap(
    find.descendant(of: find.byType(ThreadView), matching: find.text(what)),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets('Given Search\'s run resting on a report, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await openOnDesktop(
      tester,
      chats: ChatState.chats,
      thread: ChatState.searchThreadWithReports,
    );

    final size = await captureWindow(tester, 'from-closed.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s run resting on a report, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openOnDesktop(
      tester,
      chats: ChatState.chats,
      thread: ChatState.searchThreadWithReports,
    );

    final size = await captureWindow(tester, 'from-closed.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s run of reports open, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await openOnDesktop(
      tester,
      chats: ChatState.chats,
      thread: ChatState.searchThreadWithReports,
    );
    await clickLine(tester, 'From reviewer');

    final size = await captureWindow(tester, 'from-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s run of reports open, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await openOnDesktop(
      tester,
      chats: ChatState.chats,
      thread: ChatState.searchThreadWithReports,
    );
    await clickLine(tester, 'From reviewer');

    final size = await captureWindow(tester, 'from-open.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the reviewer\'s report open in Search\'s run, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );
      await clickLine(tester, 'From reviewer');
      await clickLine(tester, 'From reviewer');

      final size = await captureWindow(tester, 'from-message.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the reviewer\'s report open in Search\'s run, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );
      await clickLine(tester, 'From reviewer');
      await clickLine(tester, 'From reviewer');

      final size = await captureWindow(tester, 'from-message.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run resting on a report on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );

      final size = await captureWindow(tester, 'phone-from-closed.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run resting on a report on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );

      final size = await captureWindow(tester, 'phone-from-closed.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of reports open on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );
      await clickLine(tester, 'From reviewer');

      final size = await captureWindow(tester, 'phone-from-open.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of reports open on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );
      await clickLine(tester, 'From reviewer');

      final size = await captureWindow(tester, 'phone-from-open.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the reviewer\'s report open in Search\'s run on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );
      await clickLine(tester, 'From reviewer');
      await clickLine(tester, 'From reviewer');

      final size = await captureWindow(tester, 'phone-from-message.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the reviewer\'s report open in Search\'s run on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: ChatState.searchThreadWithReports,
      );
      await clickLine(tester, 'From reviewer');
      await clickLine(tester, 'From reviewer');

      final size = await captureWindow(tester, 'phone-from-message.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the agent's words on the reviewer's mail, with a table, bold words and a list, open in Search's run, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: [...ChatState.searchThread, reviewerMail, formattedWords],
      );
      await clickLine(tester, formattedFirst);
      await clickLine(tester, formattedFirst);

      final size = await captureWindow(tester, 'words-opened.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the agent's words on the reviewer's mail, with a table, bold words and a list, open in Search's run, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: [...ChatState.searchThread, reviewerMail, formattedWords],
      );
      await clickLine(tester, formattedFirst);
      await clickLine(tester, formattedFirst);

      final size = await captureWindow(tester, 'words-opened.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's session brought in at 15:00, its history ending on the reviewer's mail and the agent's words on it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: [
          for (final chat in ChatState.chats)
            chat.id == ChatState.search.id
                ? Chat(
                    id: chat.id,
                    name: chat.name,
                    project: chat.project,
                    projectId: chat.projectId,
                    palette: chat.palette,
                    folder: chat.folder,
                    latest: chat.latest,
                    latestAt: chat.latestAt,
                    seed: chat.seed,
                    createdAt: DateTime(2026, 11, 6, 15),
                  )
                : chat,
        ],
        thread: [...ChatState.searchThread, reviewerMail, formattedWords],
      );

      final size = await captureWindow(tester, 'history-brought-in.light');

      expect(size, desktopDrawing);
    },
  );
}
