import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/from_agents_captures_test.dart'
    show clickLine, openOnDesktop, openOnPhone;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

void main() {
  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'quiet-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'quiet-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'quiet-run.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'quiet-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the agent\'s words open in Search\'s run of a turn you didn\'t start, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);
      await clickLine(tester, QuietState.wordsLine);

      final size = await captureWindow(tester, 'quiet-words.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the agent\'s words open in Search\'s run of a turn you didn\'t start, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);
      await clickLine(tester, QuietState.wordsLine);

      final size = await captureWindow(tester, 'quiet-words.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'phone-quiet-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'phone-quiet-rest.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'phone-quiet-run.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'phone-quiet-run.dark');

      expect(size, phoneDrawing);
    },
  );
}
