import 'dart:ui' show Color, Paint, Rect;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart'
    show RenderBox, RenderParagraph, TextSelection;
import 'package:flutter/material.dart'
    show AdaptiveTextSelectionToolbar, RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/read_selection.dart' show SelectionMenu;

import 'motion.dart' show settle;

// Selecting what you read outside the chat's thread (L144): a mouse's drag
// and right click on the desktop.

/// Drags a mouse from just inside the start of [from] to just inside the
/// end of [to], in one move, and lets go.
Future<void> dragAcross(
  WidgetTester tester, {
  required Finder from,
  required Finder to,
}) async {
  final mouse = await tester.startGesture(
    tester.getRect(from).centerLeft + const Offset(1, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(tester.getRect(to).centerRight - const Offset(1, 0));
  await tester.pump();
  await mouse.up();
  await tester.pump();
}

/// The paragraph that draws the words [text] finds, a text's own or, in a
/// selection, the one under its text cursor's region.
RenderParagraph paragraphOf(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: text,
        matching: find.byType(RichText),
        matchRoot: true,
      ),
    );

/// The item [label] in a selection's menu, as Copy or Search: the app's
/// own on the desktop, the platform's toolbar on the phone.
Finder inMenu(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) =>
        widget is SelectionMenu || widget is AdaptiveTextSelectionToolbar,
  ),
  matching: find.text(label),
);

/// Right-clicks the middle of [finder], as a selection's menu opens, and
/// waits for the menu to grow in.
Future<void> rightClick(WidgetTester tester, Finder finder) async {
  final mouse = await tester.startGesture(
    tester.getCenter(finder),
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await mouse.up();
  await settle(tester);
}

/// The rectangles [box] paints in [selection], its selection's colour, as
/// it paints them, in its own place.
List<Rect> selectionPaintedBy(RenderBox box, Color selection) {
  final canvas = TestRecordingCanvas();
  box.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawRect &&
          (call.invocation.positionalArguments[1] as Paint).color.toARGB32() ==
              selection.toARGB32())
        call.invocation.positionalArguments[0] as Rect,
  ];
}

/// Where [words] stand in the paragraph [text] finds, their first time
/// there, in the window: a box for each line they run over.
List<Rect> wordsLinesIn(WidgetTester tester, Finder text, String words) {
  final paragraph = paragraphOf(tester, text);
  final plain = paragraph.text.toPlainText(includeSemanticsLabels: false);
  final start = plain.indexOf(words);
  return [
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + words.length),
    ))
      Rect.fromPoints(
        paragraph.localToGlobal(box.toRect().topLeft),
        paragraph.localToGlobal(box.toRect().bottomRight),
      ),
  ];
}

/// Where [words] stand in the paragraph [text] finds, their first time
/// there, in the window: the box around their lines.
Rect wordsRectIn(WidgetTester tester, Finder text, String words) =>
    wordsLinesIn(
      tester,
      text,
      words,
    ).reduce((all, line) => all.expandToInclude(line));

/// Selects [words] in the paragraph [text] finds by a drag of the mouse
/// from just inside their start to just inside their end, and opens the
/// selection's menu with a right click on them, waiting for it to grow in.
Future<void> selectThenRightClick(
  WidgetTester tester,
  Finder text,
  String words,
) async {
  final at = wordsRectIn(tester, text, words);
  final mouse = await tester.startGesture(
    at.centerLeft + const Offset(1, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(at.centerRight - const Offset(1, 0));
  await tester.pump();
  await mouse.up();
  await tester.pump();
  final click = await tester.startGesture(
    at.center,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await click.up();
  await settle(tester);
}

/// A touch held on [at] until it selects the word there, with frames drawn
/// while it's held, as a screen draws them.
Future<TestGesture> longPressAt(WidgetTester tester, Offset at) async {
  final touch = await tester.startGesture(at);
  await tester.pump(kPressTimeout);
  await tester.pump(kLongPressTimeout);
  return touch;
}
