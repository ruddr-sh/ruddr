import 'dart:typed_data' show Float64List;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent, kPrimaryButton;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/code_blame.dart';
import 'package:ruddr_flutter/src/shell/code_marks.dart'
    show CodeGuideDrawn, CodeGuideJoin;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/shell/code_path.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show CodeAcross;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import 'pages.dart' show letPageSettle;
import 'descendant.dart';
import 'reviews.dart' show lineTextReading, wordIn;

// The code's cursor as its tests read it (A152), the review's code and
// Files' alike: where its caret stands, what it selects, what it boxes and
// the guides it draws full, the path bar over it and the scopes kept over
// its top.

/// The rows of the code [code] finds, each a line as it draws, the scopes
/// kept over it left out.
Iterable<ReviewLineRow> _linesIn(WidgetTester tester, Finder code) =>
    _rowsIn(code).map((element) => element.widget as ReviewLineRow);

/// The same as they stand in the tree.
List<Element> _rowsIn(Finder code) {
  final kept = descendant(
    of: keptScopes,
    matching: find.byType(ReviewLineRow),
  ).evaluate().toSet();
  return [
    for (final element in descendant(
      of: code,
      matching: find.byType(ReviewLineRow),
    ).evaluate())
      if (!kept.contains(element)) element,
  ];
}

/// The caret in the code [code] finds: its line's text and where it stands
/// in it; none while none shows.
({String line, int offset})? caretIn(WidgetTester tester, Finder code) {
  for (final row in _linesIn(tester, code)) {
    if (row.marks.caret case final offset?) {
      return (line: row.row.line.text, offset: offset);
    }
  }
  return null;
}

/// The phone's lines in the code [code] finds that it marks as the one gone
/// to, with the cursor's line's two edges, each by its text.
List<String> linesStoodOnIn(WidgetTester tester, Finder code) => [
  for (final line in tester.widgetList<ReviewPhoneLine>(
    find.descendant(of: code, matching: find.byType(ReviewPhoneLine)),
  ))
    if (line.stoodOn) line.row.line.text,
];

/// The numbers in the gutter of the code [code] finds that are drawn in the
/// theme's ink, the desktop's lines or the phone's, the scopes kept over it
/// left out.
List<String> numbersInInk(WidgetTester tester, Finder code) {
  final kept = find
      .descendant(of: keptScopes, matching: find.byType(LinePaint))
      .evaluate()
      .toSet();
  return [
    for (final element
        in find
            .descendant(of: code, matching: find.byType(LinePaint))
            .evaluate())
      if (!kept.contains(element))
        if ((element.widget as LinePaint).number case final number
            when number.style?.color == Palette.of(element).ink)
          number.toPlainText(),
  ];
}

/// What the selection of the code [code] finds holds, as it's drawn on
/// each line, a line break between them; empty for none.
String selectedIn(WidgetTester tester, Finder code) => [
  for (final row in _linesIn(tester, code))
    if (row.marks.selects case final selects?)
      row.row.line.text.substring(selects.from, selects.to),
].join('\n');

/// The one piece that draws [row], a line of the code.
RenderCodeLine _pieceOf(WidgetTester tester, Element row) =>
    tester.renderObject<RenderCodeLine>(
      descendant(of: itself(row), matching: find.byType(LinePaint)),
    );

/// The rows the text of [element], a line of the code, stands in, in order:
/// each one's paragraph, and the code units of the line it draws, from
/// [from] to before [to].
List<({RenderParagraph paragraph, int from, int to})> _textRowsOf(
  WidgetTester tester,
  Element element,
) {
  final row = element.widget as ReviewLineRow;
  final texts = descendant(
    of: itself(element),
    matching: find.byType(RichText),
  ).evaluate().toList();
  return [
    for (var at = 0; at < row.rows.count; at++)
      if (row.rows.rangeOf(at, row.row.line.text) case (final from, final to))
        (
          paragraph: texts[at].renderObject! as RenderParagraph,
          from: from,
          to: to,
        ),
  ];
}

/// What [line] paints by [member], as a canvas records it: where each call
/// draws, from the line's own corner in the window's points, and its paint.
List<({Rect rect, Paint paint})> paintsOf(RenderCodeLine line, Symbol member) {
  final canvas = TestRecordingCanvas();
  line.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  var drawn = Matrix4.identity();
  final saved = <Matrix4>[];
  final paints = <({Rect rect, Paint paint})>[];
  for (final RecordedInvocation(:invocation) in canvas.invocations) {
    switch (invocation.memberName) {
      case #save || #saveLayer:
        saved.add(drawn.clone());
      case #restore:
        drawn = saved.removeLast();
      case #transform:
        drawn = drawn.multiplied(
          Matrix4.fromFloat64List(
            invocation.positionalArguments.first as Float64List,
          ),
        );
      case final name when name == member:
        final shape = invocation.positionalArguments.first;
        paints.add((
          rect: MatrixUtils.transformRect(
            drawn,
            shape is RRect ? shape.outerRect : shape as Rect,
          ),
          paint: invocation.positionalArguments[1] as Paint,
        ));
    }
  }
  return paints;
}

/// How strong [line] paints a Go to's flash all over it, from 0, none, to
/// [palette]'s own.
double flashPaintedBy(RenderCodeLine line, Palette palette) =>
    _paintedOver(line, Offset.zero & line.size, palette.flash);

/// How strong [line] paints [colour] in a rectangle that is [over], as a
/// canvas records it; 0 for none.
double _paintedOver(RenderCodeLine line, Rect over, Color colour) {
  bool same(Rect rect) =>
      (rect.topLeft - over.topLeft).distance < precisionErrorTolerance &&
      (rect.bottomRight - over.bottomRight).distance < precisionErrorTolerance;
  int whole(Color colour) => colour.withValues(alpha: 1).toARGB32();
  final painted = [
    for (final (:rect, :paint) in paintsOf(line, #drawRect))
      if (same(rect) && whole(paint.color) == whole(colour)) paint.color.a,
  ];
  return painted.lastOrNull ?? 0;
}

/// The boxes each line of the code [code] finds paints over its text, as
/// a canvas records them: its line, the words under each box as its text's
/// places at the box's ends read them, the box's fill and its edge.
List<({ReviewLineRow row, String words, Color fill, Color edge})>
_paintedBoxesIn(WidgetTester tester, Finder code) => [
  for (final row in _rowsIn(code)) ..._paintedBy(tester, row),
];

/// The boxes [element], a line of the code, paints over its text's rows:
/// each a filled rounded rectangle, then its edge stroked.
List<({ReviewLineRow row, String words, Color fill, Color edge})> _paintedBy(
  WidgetTester tester,
  Element element,
) {
  final row = element.widget as ReviewLineRow;
  final line = _pieceOf(tester, element);
  final drawn = paintsOf(line, #drawRRect);
  final text = row.row.line.text;
  return [
    for (final (:paragraph, :from, to: _) in _textRowsOf(tester, element))
      for (var at = 0; at + 1 < drawn.length; at++)
        if (drawn[at].paint.style == PaintingStyle.fill &&
            drawn[at + 1].paint.style == PaintingStyle.stroke &&
            _areaOf(paragraph, line).contains(drawn[at].rect.center))
          (
            row: row,
            words: text.substring(
              from +
                  _placeAt(
                    paragraph,
                    line,
                    drawn[at].rect.centerLeft + const Offset(1, 0),
                  ),
              from +
                  _placeAt(
                    paragraph,
                    line,
                    drawn[at].rect.centerRight - const Offset(1, 0),
                  ),
            ),
            fill: painted(drawn[at].paint.color),
            edge: painted(drawn[at + 1].paint.color),
          ),
  ];
}

Rect _areaOf(RenderParagraph paragraph, RenderCodeLine line) =>
    MatrixUtils.transformRect(
      paragraph.getTransformTo(line),
      Offset.zero & paragraph.size,
    );

int _placeAt(RenderParagraph paragraph, RenderCodeLine line, Offset point) =>
    paragraph
        .getPositionForOffset(paragraph.globalToLocal(point, ancestor: line))
        .offset;

/// What the blame at the end of the line reading [text] in the code [code]
/// finds reads (A153), past the room before it; none while that line ends
/// with none, whatever another line ends with.
String? blameOn(WidgetTester tester, Finder code, String text) {
  final blame = descendant(
    of: find.ancestor(
      of: descendant(of: code, matching: lineTextReading(text)),
      matching: find.byType(ReviewLineRow),
    ),
    matching: find.byType(CodeBlameEnd),
  );
  if (blame.evaluate().isEmpty) return null;
  return [
    for (final text in tester.widgetList<RichText>(
      descendant(of: blame, matching: find.byType(RichText)),
    ))
      text.text.toPlainText(),
  ].join(' ').trim();
}

/// Rests the mouse the code's clicks moved on [finder]'s middle, and waits
/// out what that opens, as the blame's card.
Future<void> restClickedMouseOn(WidgetTester tester, Finder finder) async {
  // The clicks' mouse, there since their first: a hover moves it on.
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.moveTo(tester.getCenter(finder));
  await tester.pump(Motion.hoverDelay);
  await letPageSettle(tester);
}

/// Moves the clicks' mouse to the window's top left, off the code, so that
/// no line stands under it (A358), and lets what that moves end.
Future<void> moveClickedMouseOff(WidgetTester tester) async {
  // The clicks' mouse, there since their first: a hover moves it on.
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.moveTo(Offset.zero);
  await letPageSettle(tester);
}

/// The blame at the end of the cursor's line in the code [code] finds.
Finder blameEndIn(Finder code) =>
    descendant(of: code, matching: find.byType(CodeBlameEnd));

/// The type and ink the blame at the end of the cursor's line in the code
/// [code] finds is drawn in.
TextStyle blameStyleIn(WidgetTester tester, Finder code) => tester
    .widget<RichText>(
      descendant(of: blameEndIn(code), matching: find.byType(RichText)),
    )
    .text
    .style!;

/// How many of its line's columns stand between the end of the text of
/// the line reading [text] in the code [code] finds and the first word of
/// the blame at its end, as both are drawn.
double blameGapIn(WidgetTester tester, Finder code, String text) {
  final line = tester.renderObject<RenderParagraph>(
    descendant(of: code, matching: lineTextReading(text)).first,
  );
  double lineAt(int offset) => line
      .localToGlobal(
        line.getOffsetForCaret(TextPosition(offset: offset), Rect.zero),
      )
      .dx;
  final end = lineAt(text.length);
  final column = end - lineAt(text.length - 1);
  final blame = tester.renderObject<RenderParagraph>(
    descendant(of: blameEndIn(code), matching: find.byType(RichText)),
  );
  final said = blame.text.toPlainText();
  final words = said.length - said.trimLeft().length;
  final start = blame
      .localToGlobal(
        blame.getOffsetForCaret(TextPosition(offset: words), Rect.zero),
      )
      .dx;
  return (start - end) / column;
}

/// How the line reading [text] in the code [code] finds is drawn behind
/// its words, the scopes kept over the code left out, as a canvas records
/// it: how many edges across its whole width in the cursor's line's ink,
/// to its screen's 8 bits, and the ground that fills it, none for none.
({int edges, Color? ground}) lineGroundsIn(
  WidgetTester tester,
  Finder code,
  String text,
) {
  final kept = descendant(
    of: keptScopes,
    matching: find.byType(ReviewLineRow),
  ).evaluate().toSet();
  final row = descendant(
    of: code,
    matching: find.byElementPredicate(
      (element) =>
          element.widget is ReviewLineRow &&
          (element.widget as ReviewLineRow).row.line.text == text &&
          !kept.contains(element),
    ),
  );
  final piece = descendant(of: row, matching: find.byType(LinePaint));
  final line = tester.renderObject<RenderBox>(piece);
  // It draws in its own pixels, as large as it stands on the screen.
  final own = line.size / tester.widget<LinePaint>(piece).zoom;
  bool same(double one, double other) =>
      (one - other).abs() < precisionErrorTolerance;
  final edge = Palette.of(tester.element(row)).codeInks.cursorEdge;
  final canvas = TestRecordingCanvas();
  final context = TestRecordingPaintingContext(canvas);
  line.paint(context, Offset.zero);
  context.dispose();
  final rects = [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawRect)
        (
          rect: call.invocation.positionalArguments.first as Rect,
          colour: (call.invocation.positionalArguments[1] as Paint).color,
        ),
  ];
  return (
    edges: rects
        .where(
          (drawn) =>
              drawn.colour.toARGB32() == edge.toARGB32() &&
              same(drawn.rect.width, own.width) &&
              drawn.rect.height < own.height,
        )
        .length,
    ground: rects
        .where(
          (drawn) =>
              same(drawn.rect.width, own.width) &&
              same(drawn.rect.height, own.height),
        )
        .firstOrNull
        ?.colour,
  );
}

/// Each of the blame's card's words, in its order, as it reads them.
List<String> blameCardWords(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(
    descendant(of: find.byType(CodeBlameCard), matching: find.byType(RichText)),
  ))
    if (text.text.toPlainText().trim() case final words when words.isNotEmpty)
      words,
];

/// The blame's card's one button, Open the commit in History.
Finder get blameHistoryButton => descendant(
  of: find.byType(CodeBlameCard),
  matching: find.byType(IconButtonGhost),
);

/// [colour] at eight bits a channel, as a painted one and the theme's are
/// compared: a paint keeps its channels at less precision than a colour.
Color painted(Color colour) => Color(colour.toARGB32());

/// What scrolls the code [code] finds across while its lines don't wrap;
/// none while they do.
ScrollController? codeAcrossIn(WidgetTester tester, Finder code) {
  final across = descendant(of: code, matching: find.byType(CodeAcross));
  if (across.evaluate().isEmpty) return null;
  return tester.widget<CodeAcross>(across.first).controller;
}

/// The boxes painted on the code's line reading [text], in the code [code]
/// finds: the words each holds, its fill and its edge.
List<({String words, Color fill, Color edge})> boxesOn(
  WidgetTester tester,
  Finder code,
  String text,
) => [
  for (final box in _paintedBoxesIn(tester, code))
    if (box.row.row.line.text == text)
      (words: box.words, fill: box.fill, edge: box.edge),
];

/// The places boxed in the code [code] finds, as its lines paint them,
/// those of the symbol at the cursor, not the pair of brackets around it:
/// each as its line's number, a colon and its words, as `3:model`, and its
/// box's fill, in the code's order.
List<({String place, Color fill})> placesIn(WidgetTester tester, Finder code) {
  final inks = Palette.of(tester.element(code)).codeInks;
  return [
    for (final box in _paintedBoxesIn(tester, code))
      if (box.edge == painted(inks.placeEdge))
        (
          place:
              '${box.row.row.line.newLine ?? box.row.row.line.oldLine}:'
              '${box.words}',
          fill: box.fill,
        ),
  ];
}

/// The guides down the code's line reading [text], in the code [code]
/// finds: each one's column and colour.
List<CodeGuideDrawn> guidesOn(WidgetTester tester, Finder code, String text) =>
    [
      for (final row in _linesIn(tester, code))
        if (row.row.line.text == text) ...row.marks.guides,
    ];

/// The line under the code's line reading [text] that joins its block's
/// guide to its opening bracket, in the code [code] finds (L301); none
/// for none.
CodeGuideJoin? joinOn(WidgetTester tester, Finder code, String text) => [
  for (final row in _linesIn(tester, code))
    if (row.row.line.text == text) ?row.marks.joins,
].firstOrNull;

/// The text of each line of the code [code] finds that draws a line
/// joining a guide to its bracket (L301).
List<String> linesJoinedIn(WidgetTester tester, Finder code) => [
  for (final row in _linesIn(tester, code))
    if (row.marks.joins != null) row.row.line.text,
];

/// What the code's line reading [text], in the code [code] finds, paints as
/// plain rectangles past its gutter, as a canvas records them, in the
/// window's coordinates: the guides down its rows, each a column wide, and
/// the line joining one to its bracket, a pixel high; each with its colour
/// (L301).
List<({Rect rect, Color colour})> rectsPaintedOn(
  WidgetTester tester,
  Finder code,
  String text,
) => [
  for (final row in _rowsIn(code))
    if ((row.widget as ReviewLineRow).row.line.text == text)
      ..._rectsPaintedBy(tester, row),
];

List<({Rect rect, Color colour})> _rectsPaintedBy(
  WidgetTester tester,
  Element row,
) {
  final line = _pieceOf(tester, row);
  final toWindow = line.getTransformTo(null);
  final past = _areaOf(_textRowsOf(tester, row).first.paragraph, line).left;
  return [
    for (final (:rect, :paint) in paintsOf(line, #drawRect))
      if (rect.left >= past - .01)
        (
          rect: MatrixUtils.transformRect(toWindow, rect),
          colour: painted(paint.color),
        ),
  ];
}

/// What the rows of the code's line reading [text], in the code [code]
/// finds, paint in [colour], a guide's, in the window's coordinates: the
/// line across them, wider than high, and the guide down them, higher than
/// wide; none for none (A355).
({Rect? across, Rect? down}) guidePaintedOn(
  WidgetTester tester,
  Finder code,
  String text,
  Color colour,
) {
  final drawn = [
    for (final each in rectsPaintedOn(tester, code, text))
      if (each.colour == colour) each.rect,
  ];
  return (
    across: drawn.where((rect) => rect.width > rect.height).firstOrNull,
    down: drawn.where((rect) => rect.height > rect.width).firstOrNull,
  );
}

/// The runs the guide in [colour] makes down the rows of the code's line
/// reading [text], in the code [code] finds, in the window's coordinates:
/// its pieces higher than wide, from the top, those that meet joined into
/// one (A355).
List<Rect> guideRunsOn(
  WidgetTester tester,
  Finder code,
  String text,
  Color colour,
) {
  final pieces = [
    for (final each in rectsPaintedOn(tester, code, text))
      if (each.colour == colour && each.rect.height > each.rect.width)
        each.rect,
  ]..sort((a, b) => a.top.compareTo(b.top));
  final runs = <Rect>[];
  for (final piece in pieces) {
    final last = runs.lastOrNull;
    if (last != null &&
        (piece.left - last.left).abs() < .01 &&
        piece.top <= last.bottom + .01) {
      runs.last = last.expandToInclude(piece);
    } else {
      runs.add(piece);
    }
  }
  return runs;
}

/// Where the code unit at [offset] of the code's line reading [text]
/// stands, in the code [code] finds, in the window's coordinates, on the
/// row of the line that holds it.
Rect characterIn(WidgetTester tester, Finder code, String text, int offset) =>
    _characterOf(tester, _rowsIn(code), text, offset);

/// The same on [rows], those of the code ([_rowsIn]).
Rect _characterOf(
  WidgetTester tester,
  List<Element> rows,
  String text,
  int offset,
) {
  for (final row in rows) {
    if ((row.widget as ReviewLineRow).row.line.text != text) continue;
    for (final (:paragraph, :from, :to) in _textRowsOf(tester, row)) {
      if (offset < from || offset >= to) continue;
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(
              baseOffset: offset - from,
              extentOffset: offset - from + 1,
            ),
          )
          .single;
      return MatrixUtils.transformRect(
        paragraph.getTransformTo(null),
        box.toRect(),
      );
    }
  }
  throw StateError('no row of "$text" holds $offset');
}

/// The tops of the rows the code's line reading [text] stands in, as it
/// wraps, in the code [code] finds, in the window's coordinates, the first
/// first.
List<double> rowTopsOf(WidgetTester tester, Finder code, String text) {
  final rows = _rowsIn(code);
  return {
    for (var at = 0; at < text.length; at++)
      _characterOf(tester, rows, text, at).top,
  }.toList()..sort();
}

/// The box of the character the caret stands before, in the code [code]
/// finds, in the window's coordinates, on the row it stands on.
Rect caretBoxIn(WidgetTester tester, Finder code) {
  final caret = caretIn(tester, code)!;
  return characterIn(tester, code, caret.line, caret.offset);
}

/// The text of each line of the code [code] finds that stands in its
/// sight, the scopes kept over it left out.
Set<String> linesInSight(WidgetTester tester, Finder code) {
  final sight = tester.getRect(code);
  return {
    for (final row in descendant(
      of: code,
      matching: find.byType(ReviewLineRow),
    ).evaluate())
      if (!descendant(
        of: keptScopes,
        matching: find.byType(ReviewLineRow),
      ).evaluate().contains(row))
        if (row.renderObject case final RenderBox box
            when sight.contains(
              box.localToGlobal(box.size.center(Offset.zero)),
            ))
          (row.widget as ReviewLineRow).row.line.text,
  };
}

/// The path bar's segments, in order: its folders, its file, then its
/// symbols.
List<String> pathBarIn(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    descendant(of: thePathBar, matching: find.byType(Text)),
  ))
    text.data!,
];

/// The path bar over the code, and its segment [label].
Finder get thePathBar => find.byType(CodePathBar);
Finder pathSegment(String label) =>
    descendant(of: thePathBar, matching: find.text(label));

/// The scopes kept over the code, and each one's line's text, the
/// outermost first.
Finder get keptScopes => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.label == 'Scopes kept over the code',
);
List<String> keptIn(WidgetTester tester) => [
  for (final row in tester.widgetList<ReviewLineRow>(
    descendant(of: keptScopes, matching: find.byType(ReviewLineRow)),
  ))
    row.row.line.text,
];

/// Clicks [word], its first, of the line reading [text] in the code [code]
/// finds, and waits out what it moves.
Future<void> clickWord(
  WidgetTester tester,
  Finder code,
  String text,
  String word,
) async {
  await tester.tapAt(
    wordIn(tester, descendant(of: code, matching: lineTextReading(text)), word),
    kind: PointerDeviceKind.mouse,
  );
  await letPageSettle(tester);
}

/// Drags the mouse in the code [code] finds from [word] of the line
/// reading [text] to [toWord] of the one reading [toText], and waits out
/// what it moves.
Future<void> dragWords(
  WidgetTester tester,
  Finder code, {
  required String text,
  required String word,
  required String toText,
  required String toWord,
}) async {
  Offset at(String text, String word) => wordIn(
    tester,
    descendant(of: code, matching: lineTextReading(text)),
    word,
  );
  final mouse = await tester.startGesture(
    at(text, word),
    kind: PointerDeviceKind.mouse,
    buttons: kPrimaryButton,
  );
  await tester.pump();
  await mouse.moveTo(at(toText, toWord));
  await tester.pump();
  await mouse.up();
  await letPageSettle(tester);
}

/// Scrolls the wheel [count] notches down at [at], or [up], a frame
/// apart, and waits out the glide.
Future<void> scrollNotches(
  WidgetTester tester,
  Offset at,
  int count, {
  bool up = false,
}) async {
  for (var notch = 0; notch < count; notch++) {
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: at, scrollDelta: Offset(0, up ? -21 : 21)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await letPageSettle(tester);
}

/// Presses [keys] one after another, [held] held down meanwhile, and waits
/// out what they move.
Future<void> pressKeys(
  WidgetTester tester,
  List<LogicalKeyboardKey> keys, {
  LogicalKeyboardKey? held,
}) async {
  if (held != null) await tester.sendKeyDownEvent(held);
  for (final key in keys) {
    await tester.sendKeyEvent(key);
  }
  if (held != null) await tester.sendKeyUpEvent(held);
  await letPageSettle(tester);
}
