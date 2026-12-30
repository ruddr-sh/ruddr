import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/thread_lines.dart';
import 'review_threads_stand_test.dart' show sentBackend;

// Captures of a long thread at a glance under a review's lines (A722; design
// page 144), for the coordinator to hold to the drawing: five messages, eleven,
// and eleven with one opened. The phone's are in
// test/phone/thread_lines_captures_test.dart.

/// Shows the review given the window, your note on lines 42 to 43 with the
/// thread [said] tells.
Future<void> showNote(WidgetTester tester, List<Said> said) async {
  await startWithReview(tester, sentBackend(noteSaying(said)));
  await openReviewExpanded(tester);
}

/// Opens the message whose line starts with [words].
Future<void> openLine(WidgetTester tester, Finder card, String words) async {
  await tester.tap(earlierLine(card, words));
  await letPageSettle(tester);
}

/// The first words of the message of [elevenSaid] that the captures open.
final openedWords = elevenSaid[6].words.split('\n').first;

void main() {
  readsSemantics();

  testWidgets(
    'Given the review given the window, your note with four messages after it, in the light theme, '
    'when the window is captured, '
    'then the capture shows two of them as lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNote(tester, fiveSaid);

      await captureWindow(tester, 'a722/note-five.light');

      expect(linesIn(tester, noteCardOf('n1')), 2);
    },
  );

  testWidgets(
    'Given the review given the window, your note with four messages after it, in the dark theme, '
    'when the window is captured, '
    'then the capture shows two of them as lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNote(tester, fiveSaid);

      await captureWindow(tester, 'a722/note-five.dark');

      expect(linesIn(tester, noteCardOf('n1')), 2);
    },
  );

  testWidgets(
    'Given the review given the window, your note with ten messages after it, in the light theme, '
    'when the window is captured, '
    'then the capture shows four of them as lines, under the row of the oldest.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNote(tester, elevenSaid);

      await captureWindow(tester, 'a722/note-eleven.light');

      expect(
        (
          lines: linesIn(tester, noteCardOf('n1')),
          row: standsIn(tester, noteCardOf('n1'))[1],
        ),
        (lines: 4, row: '4 earlier messages'),
      );
    },
  );

  testWidgets(
    'Given the review given the window, your note with ten messages after it, in the dark theme, '
    'when the window is captured, '
    'then the capture shows four of them as lines, under the row of the oldest.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNote(tester, elevenSaid);

      await captureWindow(tester, 'a722/note-eleven.dark');

      expect(
        (
          lines: linesIn(tester, noteCardOf('n1')),
          row: standsIn(tester, noteCardOf('n1'))[1],
        ),
        (lines: 4, row: '4 earlier messages'),
      );
    },
  );

  testWidgets(
    'Given the review given the window, your note with ten messages after it, a line of them opened, in the light theme, '
    'when the window is captured, '
    'then the capture shows that message open among the lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNote(tester, elevenSaid);
      await openLine(tester, noteCardOf('n1'), openedWords);

      await captureWindow(tester, 'a722/note-opened.light');

      expect(
        standsIn(tester, noteCardOf('n1')),
        contains('opened $openedWords'),
      );
    },
  );

  testWidgets(
    'Given the review given the window, your note with ten messages after it, a line of them opened, in the dark theme, '
    'when the window is captured, '
    'then the capture shows that message open among the lines.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNote(tester, elevenSaid);
      await openLine(tester, noteCardOf('n1'), openedWords);

      await captureWindow(tester, 'a722/note-opened.dark');

      expect(
        standsIn(tester, noteCardOf('n1')),
        contains('opened $openedWords'),
      );
    },
  );
}
