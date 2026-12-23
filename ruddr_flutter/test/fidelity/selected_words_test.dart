import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/captures.dart';
import '../support/long_turn.dart' show inThread;
import '../support/motion.dart';
import '../support/selected_words_fixtures.dart';
import '../support/selection.dart';
import '../support/system.dart';
import '../support/threads.dart';

// Captures of words you select in a chat, with the bar where you let go
// (design page 108, *Words you select in a chat*), at the page's own words
// and its drawing's size: a sentence in one message, which can start a
// thread, and one across two, which can only be copied.

/// The size of page 108's drawing.
const wordsDrawing = Size(760, 372);

/// A window whose chat, beside the rail, is as wide as the drawing.
final wordsWindow = Size(
  SideWidths.drawnRail + wordsDrawing.width,
  desktopDrawing.height,
);

/// The part of the window the page draws: the chat from its left edge, its
/// thread's foot in it and the room under that, where a bar stands under
/// the last line.
Rect drawnPart(WidgetTester tester) {
  final thread = tester.getRect(find.byType(ThreadView));
  return thread.bottomLeft - Offset(0, wordsDrawing.height - 32) & wordsDrawing;
}

/// Design pages in [brightness], a sentence of its agent's message selected,
/// let go of at its end.
Future<void> drawInOne(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(tester, SelectedWords.backend(), size: wordsWindow);
  await dragOver(tester, inThread(SelectedWords.shadow), SelectedWords.shadow);
  await settle(tester);
}

/// Design pages in [brightness], the last sentence of one message and the
/// first of the next selected, let go of at the end of that.
Future<void> drawAcrossTwo(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(tester, SelectedWords.backend(), size: wordsWindow);
  final next = wordsLinesIn(
    tester,
    inThread(SelectedWords.three),
    SelectedWords.three,
  ).last;
  await dragOver(
    tester,
    inThread(SelectedWords.line),
    SelectedWords.line,
    lands: next.centerRight - const Offset(1, 0),
  );
  await settle(tester);
}

void main() {
  testWidgets(
    'Given a sentence of a message selected in a chat, in the light theme, '
    'when the thread is captured, '
    "then the capture is the size of page 108's drawing.",
    (tester) async {
      await drawInOne(tester, Brightness.light);

      final size = await captureArea(tester, drawnPart(tester), 'words.light');

      expect(size, wordsDrawing);
    },
  );

  testWidgets(
    'Given a sentence of a message selected in a chat, in the dark theme, '
    'when the thread is captured, '
    "then the capture is the size of page 108's drawing.",
    (tester) async {
      await drawInOne(tester, Brightness.dark);

      final size = await captureArea(tester, drawnPart(tester), 'words.dark');

      expect(size, wordsDrawing);
    },
  );

  testWidgets(
    'Given words selected across two messages in a chat, in the light theme, '
    'when the thread is captured, '
    "then the capture is the size of page 108's drawing.",
    (tester) async {
      await drawAcrossTwo(tester, Brightness.light);

      final size = await captureArea(
        tester,
        drawnPart(tester),
        'words-two.light',
      );

      expect(size, wordsDrawing);
    },
  );

  testWidgets(
    'Given words selected across two messages in a chat, in the dark theme, '
    'when the thread is captured, '
    "then the capture is the size of page 108's drawing.",
    (tester) async {
      await drawAcrossTwo(tester, Brightness.dark);

      final size = await captureArea(
        tester,
        drawnPart(tester),
        'words-two.dark',
      );

      expect(size, wordsDrawing);
    },
  );
}
