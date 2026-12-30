import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/review_threads_stand_test.dart' show sentBackend;
import '../shell/thread_lines_captures_test.dart' show openLine, openedWords;
import '../support/captures.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/thread_lines.dart';
import 'review_agent_notes_test.dart' show sheetThread;
import 'thread_lines_test.dart' show openThreadOnPhone;

// Captures of a long thread at a glance in the phone's sheet (A722; design
// page 144), for the coordinator to hold to the drawing: five messages, eleven,
// and eleven with one opened.

void main() {
  readsSemantics();

  testWidgets(
    'Given your note with four messages after it in its sheet on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture shows two of them as lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openThreadOnPhone(tester, sentBackend(noteSaying(fiveSaid)));

      await captureWindow(tester, 'a722/phone-note-five.light');

      expect(linesIn(tester, sheetThread), 2);
    },
  );

  testWidgets(
    'Given your note with four messages after it in its sheet on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture shows two of them as lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openThreadOnPhone(tester, sentBackend(noteSaying(fiveSaid)));

      await captureWindow(tester, 'a722/phone-note-five.dark');

      expect(linesIn(tester, sheetThread), 2);
    },
  );

  testWidgets(
    'Given your note with ten messages after it in its sheet on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture shows four of them as lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openThreadOnPhone(tester, sentBackend(noteSaying(elevenSaid)));

      await captureWindow(tester, 'a722/phone-note-eleven.light');

      expect(linesIn(tester, sheetThread), 4);
    },
  );

  testWidgets(
    'Given your note with ten messages after it in its sheet on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture shows four of them as lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openThreadOnPhone(tester, sentBackend(noteSaying(elevenSaid)));

      await captureWindow(tester, 'a722/phone-note-eleven.dark');

      expect(linesIn(tester, sheetThread), 4);
    },
  );

  testWidgets(
    'Given your note with ten messages after it in its sheet on the phone, a line of them opened, in the light theme, '
    'when the window is captured, '
    'then the capture shows that message open among the lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openThreadOnPhone(tester, sentBackend(noteSaying(elevenSaid)));
      await openLine(tester, sheetThread, openedWords);

      await captureWindow(tester, 'a722/phone-note-opened.light');

      expect(standsIn(tester, sheetThread), contains('opened $openedWords'));
    },
  );

  testWidgets(
    'Given your note with ten messages after it in its sheet on the phone, a line of them opened, in the dark theme, '
    'when the window is captured, '
    'then the capture shows that message open among the lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openThreadOnPhone(tester, sentBackend(noteSaying(elevenSaid)));
      await openLine(tester, sheetThread, openedWords);

      await captureWindow(tester, 'a722/phone-note-opened.dark');

      expect(standsIn(tester, sheetThread), contains('opened $openedWords'));
    },
  );
}
