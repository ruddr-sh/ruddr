import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show FakeFrame, composerField;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show openReviewOnFile, startWithReview;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'box_left_where_it_is_test.dart' show beginReply, fieldIn;
import 'review_outdated_test.dart' show clickRowInThreads;
import 'review_tall_thread_test.dart'
    show card, noteOf, replyOf, rowInThreads, tallThread;
import 'review_threads_stand_test.dart' show takeCodeToStart;

// A selection dragged past the edge of a box begins at the letter you pressed,
// however far the drag scrolls (A718), at the zoom of 1.1 a window with its
// frame draws at, which a test's has none of unless it gives one: in the box's
// own scroll, as the chat's and a card's, and in the one that carries it, as
// the code's under a review's lines. The field alone is in
// test/widgets/field_drag_test.dart.

/// Forty lines, more than any of these boxes shows, or the code's view holds in
/// a window 640 tall.
final fortyLines = [
  for (var line = 1; line <= 40; line++) 'Line $line of your words.',
].join('\n');

/// How far into [fortyLines] the letter pressed stands, the `o` of `of`: in its
/// third line for a drag down, and in its 38th for one up.
final pressed = fortyLines.indexOf('of', fortyLines.indexOf('Line 3 '));
final pressedLow = fortyLines.indexOf('of', fortyLines.indexOf('Line 38 '));

/// The line of [fortyLines] the letter [at] so far into them stands in.
int lineOf(int at) => '\n'.allMatches(fortyLines.substring(0, at)).length + 1;

/// Where the letter [at] so far into [field]'s words stands, in the window.
Offset letterIn(WidgetTester tester, Finder field, int at) {
  final render = tester.state<EditableTextState>(field).renderEditable;
  final caret = render.getLocalRectForCaret(TextPosition(offset: at));
  return render.localToGlobal(caret.center + const Offset(1, 0));
}

/// Puts the caret at the start of [field]'s words, which shows their first
/// lines.
Future<void> showStart(WidgetTester tester, Finder field) async {
  final state = tester.state<EditableTextState>(field);
  state.updateEditingValue(
    state.textEditingValue.copyWith(
      selection: const TextSelection.collapsed(offset: 0),
    ),
  );
  await letPageSettle(tester);
}

/// What a drag selected: where the selection [begins], whether the words went
/// ten lines by, [scrolled], and whether its other end stands ten lines from
/// where it was pressed, or more, the way it was dragged, [far].
typedef Dragged = ({int begins, bool scrolled, bool far});

/// Presses the letter [from] of [field]'s words with the mouse, or rests a
/// [finger] on it, drags to [past] in the window, beyond an edge of what shows
/// of them, and on there, until they went ten lines by, or forty moves.
Future<Dragged> dragTenLines(
  WidgetTester tester,
  Finder field, {
  required int from,
  required double past,
  bool finger = false,
}) async {
  double start() => letterIn(tester, field, 0).dy;
  final before = start();
  final tenLines =
      letterIn(tester, field, fortyLines.indexOf('Line 11 ')).dy - before;
  final at = letterIn(tester, field, from);
  final down = past > at.dy;
  final pointer = await tester.startGesture(
    at,
    kind: finger ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
  );
  await tester.pump(Duration(milliseconds: finger ? 600 : 100));
  await pointer.moveBy(const Offset(30, 0));
  await tester.pump(const Duration(milliseconds: 100));
  for (var move = 0; move < 40 && (start() - before).abs() < tenLines; move++) {
    await pointer.moveTo(Offset(at.dx + 30 + move % 2, past));
    await tester.pump(const Duration(milliseconds: 100));
  }
  final selection = tester
      .state<EditableTextState>(field)
      .textEditingValue
      .selection;
  final went = start() - before;
  await pointer.up();
  await letPageSettle(tester);
  final lines = lineOf(selection.extentOffset) - lineOf(from);
  return (
    begins: selection.baseOffset,
    scrolled: (down ? -went : went) >= tenLines,
    far: (down ? lines : -lines) >= 10,
  );
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a window drawn at the zoom of 1.1, and forty lines in the chat's box, their first in sight, "
    'when a selection is dragged from a letter of the third past its foot until ten lines went by, '
    'then it begins at that letter.',
    (tester) async {
      await startThreaded(tester, manyThreads(), frame: FakeFrame());
      await tester.enterText(composerField, fortyLines);
      await letPageSettle(tester);
      await showStart(tester, composerField);

      final dragged = await dragTenLines(
        tester,
        composerField,
        from: pressed,
        past: tester.getRect(composerField).bottom + 12,
      );

      expect(dragged, (begins: pressed, scrolled: true, far: true));
    },
  );

  testWidgets(
    "Given a window drawn at the zoom of 1.1, and forty lines in the box of a thread's card in the side panel, their first in sight, "
    'when a selection is dragged from a letter of the third past its foot until ten lines went by, '
    'then it begins at that letter.',
    (tester) async {
      await showThreads(tester, manyThreads(), frame: FakeFrame());
      await tapThenSettle(tester, cardOf(Threaded.context));
      await tester.enterText(contextBoxField, fortyLines);
      await letPageSettle(tester);
      await showStart(tester, contextBoxField);

      final dragged = await dragTenLines(
        tester,
        contextBoxField,
        from: pressed,
        past: tester.getRect(contextBoxField).bottom + 12,
      );

      expect(dragged, (begins: pressed, scrolled: true, far: true));
    },
  );

  testWidgets(
    "Given a window 640 tall drawn at the zoom of 1.1, and forty lines in the box of a thread under a review's lines, their first in sight, "
    "when a selection is dragged from a letter of the third past the foot of the code's view until ten lines went by, "
    'then it begins at that letter.',
    (tester) async {
      await startWithReview(
        tester,
        tallThread([
          noteOf(note: 1),
          replyOf('n2', about: 'Lamps', long: 1),
        ], unread: false),
        frame: FakeFrame(),
        size: const Size(1280, 640),
      );
      await openReviewOnFile(tester, 'moorings.dart');
      await settle(tester);
      await clickRowInThreads(tester, rowInThreads);
      final field = fieldIn(card);
      await beginReply(tester, card, fortyLines);
      await takeCodeToStart(tester, card);

      final dragged = await dragTenLines(
        tester,
        field,
        from: pressed,
        past: 640,
      );

      expect(dragged, (begins: pressed, scrolled: true, far: true));
    },
  );

  testWidgets(
    "Given a window drawn at the zoom of 1.1, and forty lines in the chat's box, their last in sight, "
    'when a selection is dragged from a letter of the 38th past its top until ten lines went by, '
    'then it begins at that letter, and ends ten lines up or more.',
    (tester) async {
      await startThreaded(tester, manyThreads(), frame: FakeFrame());
      await tester.enterText(composerField, fortyLines);
      await letPageSettle(tester);

      final dragged = await dragTenLines(
        tester,
        composerField,
        from: pressedLow,
        past: tester.getRect(composerField).top - 12,
      );

      expect(dragged, (begins: pressedLow, scrolled: true, far: true));
    },
  );

  testWidgets(
    "Given a window 640 tall drawn at the zoom of 1.1, and forty lines in the box of a thread under a review's lines, their last in sight, "
    "when a selection is dragged from a letter of the 38th past the top of the code's view until ten lines went by, "
    'then it begins at that letter, and ends ten lines up or more.',
    (tester) async {
      await startWithReview(
        tester,
        tallThread([
          noteOf(note: 1),
          replyOf('n2', about: 'Lamps', long: 1),
        ], unread: false),
        frame: FakeFrame(),
        size: const Size(1280, 640),
      );
      await openReviewOnFile(tester, 'moorings.dart');
      await settle(tester);
      await clickRowInThreads(tester, rowInThreads);
      final field = fieldIn(card);
      await beginReply(tester, card, fortyLines);

      final dragged = await dragTenLines(
        tester,
        field,
        from: pressedLow,
        past: 1,
      );

      expect(dragged, (begins: pressedLow, scrolled: true, far: true));
    },
  );

  testWidgets(
    "Given the phone, whose screens are drawn at a zoom of their own, and forty lines in the chat's box, their last in sight, "
    'when a finger rests on a word of the 38th and is dragged past its top until ten lines went by, '
    'then the selection begins at the end of that word, and ends ten lines up or more.',
    (tester) async {
      await startThreadedPhone(tester, manyThreads());
      await tester.enterText(composerField, fortyLines);
      await letPageSettle(tester);

      final dragged = await dragTenLines(
        tester,
        composerField,
        from: pressedLow,
        past: tester.getRect(composerField).top - 12,
        finger: true,
      );

      expect(dragged, (
        begins: pressedLow + 'of'.length,
        scrolled: true,
        far: true,
      ));
    },
  );
}
