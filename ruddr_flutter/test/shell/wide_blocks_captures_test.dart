import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/wide_blocks.dart';
import 'copy_test.dart' show openFormattedOnPhone;
import 'formatted_bubble_test.dart' show searchWith;
import 'selection_drag_test.dart' show desktop, openOnDesktop;

// Captures of what's wider than its room (A773), for the coordinator to hold
// to design page 152's option A, its `draft-a`, `message-a` and `phone-a`: a
// suggestion in a comment an agent drafted, a message's table, command and
// tree with the pointer on the tree, and the same message on the phone; light
// and dark.

/// Opens PR #212's review on the comment drafted on the picker's lines.
Future<void> _openDraft(WidgetTester tester) async {
  await startWithReview(tester, commentDrafted(suggestedWords));
  await openReviewOnFile(tester, 'picker.dart');
}

/// Opens page 152's message in Search on the desktop, the pointer on its tree.
Future<void> _openMessage(WidgetTester tester) async {
  await openOnDesktop(tester, [answerOf(partsWords)]);
  await pointAt(tester, codeBlock('lib/src/search'));
}

void main() {
  testWidgets(
    "Given PR #212's review open on the comment drafted on the picker's lines 42 to 43, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openDraft(tester);

      final size = await captureWindow(tester, 'a773/draft-a.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review open on the comment drafted on the picker's lines 42 to 43, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openDraft(tester);

      final size = await captureWindow(tester, 'a773/draft-a.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given page 152's message open in Search on the desktop, the pointer on its tree, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openMessage(tester);

      final size = await captureWindow(tester, 'a773/message-a.light');

      expect(size, desktopDrawing);
    },
    variant: desktop,
  );

  testWidgets(
    "Given page 152's message open in Search on the desktop, the pointer on its tree, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openMessage(tester);

      final size = await captureWindow(tester, 'a773/message-a.dark');

      expect(size, desktopDrawing);
    },
    variant: desktop,
  );

  testWidgets(
    "Given page 152's message open in Search on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is a phone drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openFormattedOnPhone(tester, searchWith([answerOf(partsWords)]));

      final size = await captureWindow(tester, 'a773/phone-a.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given page 152's message open in Search on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is a phone drawing's size.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openFormattedOnPhone(tester, searchWith([answerOf(partsWords)]));

      final size = await captureWindow(tester, 'a773/phone-a.dark');

      expect(size, phoneDrawing);
    },
  );
}
