import 'dart:ui' show Color, Paint, Rect;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart'
    show RenderBox, RenderParagraph, TextPosition, TextSelection;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart'
    show
        AdaptiveTextSelectionToolbar,
        Container,
        EditableTextState,
        RichText,
        Text;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show SelectionBar, SelectionMenu;
import 'package:ruddr_flutter/src/widgets/own_menu.dart' show HeldMenu;

import 'motion.dart' show settle;

// Selecting what you read outside the chat's thread (L144): a mouse's drag
// and right click on the desktop, a touch's long press and drag on the
// phone.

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
/// selection, the one under its text cursor's region; out of sight too, as
/// under a screen over it, when [text] finds it there. What stands among its words
/// may draw words of its own, as a picture's line does (A813): they're none of it.
RenderParagraph paragraphOf(WidgetTester tester, Finder text) {
  // The one, or none is meant.
  tester.element(text);
  return tester.renderObject<RenderParagraph>(
    find
        .descendant(
          of: text,
          matching: find.byType(RichText, skipOffstage: false),
          matchRoot: true,
          skipOffstage: false,
        )
        .first,
  );
}

/// The platform's menu over the words held: the phone's, on the app's own
/// ground, or Flutter's own on the desktop.
final heldMenu = find.byWidgetPredicate(
  (widget) => widget is HeldMenu || widget is AdaptiveTextSelectionToolbar,
);

/// The item [label] in a selection's menu, as Copy or Search: the app's
/// own on the desktop, the platform's toolbar on the phone.
Finder inMenu(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) =>
        widget is SelectionMenu ||
        widget is HeldMenu ||
        widget is AdaptiveTextSelectionToolbar,
  ),
  matching: find.text(label),
);

/// Right-clicks the middle of [finder], as a selection's menu opens, and
/// waits for the menu to grow in.
Future<void> rightClick(WidgetTester tester, Finder finder) =>
    rightClickAt(tester, tester.getCenter(finder));

/// Right-clicks the window at [at], as [rightClick] does.
Future<void> rightClickAt(WidgetTester tester, Offset at) async {
  final mouse = await tester.startGesture(
    at,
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
/// there, or the one after [after] others, in the window: a box for each
/// line they run over.
List<Rect> wordsLinesIn(
  WidgetTester tester,
  Finder text,
  String words, {
  int after = 0,
}) {
  final paragraph = paragraphOf(tester, text);
  final plain = paragraph.text.toPlainText(includeSemanticsLabels: false);
  final start = words.allMatches(plain).elementAt(after).start;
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
/// there, or the one after [after] others, in the window: the box around
/// their lines.
Rect wordsRectIn(
  WidgetTester tester,
  Finder text,
  String words, {
  int after = 0,
}) => wordsLinesIn(
  tester,
  text,
  words,
  after: after,
).reduce((all, line) => all.expandToInclude(line));

/// Selects [words] in the paragraph [text] finds, their first time there,
/// or the one after [after] others, by a drag of the mouse
/// from just inside their start to just inside their end, lets go there,
/// or at [lands] in the window when given, and says where.
Future<Offset> dragOver(
  WidgetTester tester,
  Finder text,
  String words, {
  int after = 0,
  Offset? lands,
}) async {
  final lines = wordsLinesIn(tester, text, words, after: after);
  final end = lands ?? lines.last.centerRight - const Offset(1, 0);
  final mouse = await tester.startGesture(
    lines.first.centerLeft + const Offset(1, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(end);
  await tester.pump();
  await mouse.up();
  await tester.pump();
  return end;
}

/// Clicks the mouse at [at], [times] times, each click as soon as it counts
/// with the one before, as a double click's second does.
Future<void> clickAt(
  WidgetTester tester,
  Offset at, {
  required int times,
}) async {
  for (var click = 0; click < times; click++) {
    if (click > 0) await tester.pump(kDoubleTapMinTime);
    final mouse = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
    await mouse.up();
  }
  await tester.pump();
}

/// The bar where you let go of words you selected, as large as it's drawn.
Finder get selectionBar => find
    .descendant(of: find.byType(SelectionBar), matching: find.byType(Container))
    .first;

/// What the bar where you let go offers, in its order; nothing with no bar.
List<String> barLabels(WidgetTester tester) => [
  for (final label in tester.widgetList<Text>(
    find.descendant(of: find.byType(SelectionBar), matching: find.byType(Text)),
  ))
    ?label.data,
];

/// The item [label] in the bar where you let go.
Finder inBar(String label) =>
    find.descendant(of: find.byType(SelectionBar), matching: find.text(label));

/// Selects [words] in the paragraph [text] finds as [dragOver] does, and
/// opens the selection's menu with a right click on them, waiting for it to
/// grow in.
Future<void> selectThenRightClick(
  WidgetTester tester,
  Finder text,
  String words,
) async {
  final at = wordsRectIn(tester, text, words);
  await dragOver(tester, text, words);
  await rightClickAt(tester, at.center);
}

/// A touch held on [at] until it selects the word there, with frames drawn
/// while it's held, as a screen draws them.
Future<TestGesture> longPressAt(WidgetTester tester, Offset at) async {
  final touch = await tester.startGesture(at);
  await tester.pump(kPressTimeout);
  await tester.pump(kLongPressTimeout);
  return touch;
}

/// Selects by touch from the word at [from] to the word at [to], as the
/// phone selects: a touch held on the first until it selects it, dragged on
/// to the last in one move and lifted, and waits for the platform's
/// toolbar to show.
Future<void> longPressAcross(
  WidgetTester tester, {
  required Offset from,
  required Offset to,
}) async {
  final touch = await longPressAt(tester, from);
  await touch.moveTo(to);
  await tester.pump();
  await touch.up();
  await settle(tester);
}

/// The labels the platform's toolbar of a selection shows, in its order:
/// its row, or its rest once opened.
List<String> toolbarLabels(WidgetTester tester) => [
  for (final label in tester.widgetList<Text>(
    find.descendant(of: heldMenu, matching: find.byType(Text)),
  ))
    ?label.data,
];

/// Has Android offer [actions], other apps' text actions by their ids, to
/// every selection made from here on, as it offers an installed
/// translator's or assistant's (`ProcessText`), until the test ends.
void offerTextActions(WidgetTester tester, Map<String, String> actions) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemChannels.processText,
    (call) async =>
        call.method == 'ProcessText.queryTextActions' ? actions : null,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.processText, null),
  );
}

/// The middle of [word] in the field [field] finds, its first time there,
/// in the window.
Offset wordIn(WidgetTester tester, Finder field, String word) {
  final state = tester.state<EditableTextState>(field);
  final start = state.textEditingValue.text.indexOf(word);
  final editable = state.renderEditable;
  final inWord = editable.getLocalRectForCaret(
    TextPosition(offset: start + word.length ~/ 2),
  );
  return editable.localToGlobal(inWord.center);
}

/// Holds a touch on [word] in the field [field] finds, its first time
/// there, until it selects it, lifts it, and waits for the platform's
/// toolbar to show, as the phone selects a field's word.
Future<void> longPressWordIn(
  WidgetTester tester,
  Finder field,
  String word,
) async {
  final touch = await longPressAt(tester, wordIn(tester, field, word));
  await touch.up();
  await settle(tester);
}

/// Double-clicks [word] in the field [field] finds, its first time there,
/// with a mouse, which selects it, then right-clicks it, which opens the
/// field's menu, and waits for the menu.
Future<void> doubleClickThenRightClickWordIn(
  WidgetTester tester,
  Finder field,
  String word,
) async {
  final at = wordIn(tester, field, word);
  final first = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
  await first.up();
  // The second click as soon as it makes a double click.
  await tester.pump(kDoubleTapMinTime);
  final second = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
  await second.up();
  await tester.pump();
  final right = await tester.startGesture(
    at,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await right.up();
  await settle(tester);
}

/// The labels of every item the platform's toolbar of a selection holds on
/// the phone, in its order, [toolbarLabels]' row then what its row has no
/// room for, which its ⋮ opens; and its row's alone.
({List<String> row, List<String> all}) toolbarItems(WidgetTester tester) => (
  row: toolbarLabels(tester),
  all: [
    for (final label in tester.widgetList<Text>(
      find.descendant(
        of: heldMenu,
        // Flutter keeps the items its row has no room for, unpainted.
        matching: find.byType(Text, skipOffstage: false),
        skipOffstage: false,
      ),
    ))
      ?label.data,
  ],
);

/// Opens the rest of the platform's toolbar of a selection on the phone,
/// what its row has no room for, as its ⋮ does, and waits for it as
/// [waits] does: till all rests, unless a screen that never rests is under
/// it.
Future<void> openToolbarRest(
  WidgetTester tester, {
  Future<Object?> Function(WidgetTester tester) waits = settle,
}) async {
  await tester.tap(
    find.descendant(
      of: heldMenu,
      // Flutter's own ⋮, under its own tooltip.
      matching: find.byTooltip('More'),
    ),
  );
  await waits(tester);
}
