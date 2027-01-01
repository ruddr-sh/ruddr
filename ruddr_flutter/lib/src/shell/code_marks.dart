import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import 'code_wrap.dart' show CodeRows;

// What a line of code shows of the cursor that reads it (A152; review.md,
// *Round 4*: a cursor that reads, its symbol's places boxed, its writes
// darker; brackets by depth, the pair around the cursor boxed, the guide of
// its block in their colour, joined to both its brackets as VS Code joins
// its bracket pair's (A355), every other guide gray): the caret, the
// selection, the boxes, the guides and where the block's meets its
// brackets, drawn over and under each row of its text by where its
// characters stand.

/// A box over a run of a line's text, from [start] to [end], filled and
/// edged (round 4's `.oc`, `.ow` and a bracket's `.bx`).
typedef CodeBox = ({int start, int end, Color fill, Color edge});

/// A block's guide down a line (round 4's `.gd`): the column it stands at,
/// in the code's type, its colour, and whether it [hangs] down the rows the
/// line wraps onto over the indent they hang under, as VS Code draws its
/// bracket pair's guide down a wrapped line (A355): the cursor's block's.
typedef CodeGuideDrawn = ({int column, Color colour, bool hangs});

/// Where the cursor's block's guide meets one of its brackets, on the line
/// that holds it (L301, A355; VS Code's bracket pair guide, its horizontal
/// lines): its guide's [column], in the code's type; the bracket, at
/// [bracket] in its line's code units; whether it [opens] the block, the
/// guide running down from it, or closes it, the guide running down to
/// it; whether the line from the guide to the bracket runs along the
/// bracket's [foot], as under an opening one or a closing one after
/// words, or its top; and the guide's [colour].
typedef CodeGuideJoin = ({
  int column,
  int bracket,
  bool opens,
  bool foot,
  Color colour,
});

/// What a line draws of the cursor: its [caret], before the code unit
/// there; what it [selects], and whether that runs on past its end; its
/// [boxes]; its [guides]; where its block's guide [joins] one of its
/// brackets; and whether it's the cursor's line ([cursorLine], `.cl.cur`).
@immutable
class CodeLineMarks {
  const CodeLineMarks({
    this.caret,
    this.selects,
    this.boxes = const [],
    this.guides = const [],
    this.joins,
    this.cursorLine = false,
  });

  static const none = CodeLineMarks();

  final int? caret;
  final ({int from, int to, bool past})? selects;
  final List<CodeBox> boxes;
  final List<CodeGuideDrawn> guides;
  final CodeGuideJoin? joins;
  final bool cursorLine;

  bool get isEmpty =>
      caret == null &&
      selects == null &&
      boxes.isEmpty &&
      guides.isEmpty &&
      joins == null &&
      !cursorLine;

  @override
  bool operator ==(Object other) =>
      other is CodeLineMarks &&
      other.caret == caret &&
      other.selects == selects &&
      listEquals(other.boxes, boxes) &&
      listEquals(other.guides, guides) &&
      other.joins == joins &&
      other.cursorLine == cursorLine;

  @override
  int get hashCode => Object.hash(
    caret,
    selects,
    Object.hashAll(boxes),
    Object.hashAll(guides),
    joins,
    cursorLine,
  );
}

/// What of the cursor a row of a line's text shares with the rows about it, in its
/// line's own pixels: what's [selected] of it, and its [guides], each down the row
/// or as far as its bracket.
typedef CodeMarksDown = ({
  List<Rect> selected,
  List<({Rect at, Color colour})> guides,
});

/// What a line draws of the cursor ([marks]) in each of the [rows] its
/// [text] stands in, by where its characters stand in the paragraph that
/// draws it: what it shares with the rows about it, the selection and the
/// guides, [advance] wide a column, which it lays with theirs ([downIn]; A803);
/// then the boxes under its text, and the line from the block's guide to its
/// bracket ([paintUnder]); then the caret over it ([paintOver]). Drawn by
/// the line itself, as they never move apart (A604).
@immutable
class CodeMarks {
  const CodeMarks({
    required this.marks,
    required this.caret,
    required this.selection,
    required this.advance,
    required this.rows,
    required this.text,
  });

  static const none = CodeMarks(
    marks: CodeLineMarks.none,
    caret: Color(0x00000000),
    selection: Color(0x00000000),
    advance: 0,
    rows: CodeRows([], width: 0),
    text: '',
  );

  final CodeLineMarks marks;
  final Color caret;
  final Color selection;
  final double advance;
  final CodeRows rows;
  final String text;

  bool get isEmpty => marks.isEmpty;

  /// Row [row]'s code units, from [from] to [to], its line's end for the
  /// [last], where the caret at its end stands; and how far past where its
  /// line's text starts it stands.
  ({int from, int? to, bool last, double inset}) _rowAt(int row) {
    final (from, to) = rows.rangeOf(row, text);
    final last = row == rows.count - 1;
    return (
      from: from,
      to: last ? null : to,
      last: last,
      inset: row == 0 ? 0 : rows.hang,
    );
  }

  /// Where the run from [start] to [end] of its line stands in [paragraph],
  /// row [row]'s, as boxes; none past the row.
  List<TextBox> _boxesOf(
    RenderParagraph paragraph,
    int row,
    int start,
    int end,
  ) {
    final (:from, to: rowEnd, last: _, inset: _) = _rowAt(row);
    final first = math.max(start, from) - from;
    final past = (rowEnd == null ? end : math.min(end, rowEnd)) - from;
    if (past <= first) return const [];
    return paragraph.getBoxesForSelection(
      TextSelection(baseOffset: first, extentOffset: past),
    );
  }

  /// Where the cursor's block's guide meets its bracket [joins], on row [row],
  /// its text from [at], and from [top] down its row: on the bracket's row, a
  /// line from the guide to the bracket's box along its foot or its top, [along];
  /// and the guide, [down] from it to the row's foot, or from the row's top down
  /// to it, both meeting its box with no ground between them, from its guide's
  /// column out over the hang before a row its line wraps onto; on a row of its
  /// line before the bracket's, a closing one's, or past it, an opening one's, the
  /// guide down the whole row, over the hang before it too.
  ({Rect? down, Rect? along}) _joinIn(
    RenderParagraph paragraph,
    CodeGuideJoin joins, {
    required int row,
    required Offset at,
    required double top,
    required double rowHeight,
  }) {
    const none = (down: null, along: null);
    final (:from, to: rowEnd, last: _, :inset) = _rowAt(row);
    final x = at.dx + joins.column * advance - inset;
    final bottom = top + rowHeight;
    final past = joins.bracket < from;
    if (past || (rowEnd != null && joins.bracket >= rowEnd)) {
      // Down the whole row, over the hang before it too, as VS Code draws
      // its bracket pair's guide down the rows a line wraps onto.
      return past == joins.opens
          ? (down: Rect.fromLTRB(x, top, x + 1, bottom), along: null)
          : none;
    }
    final box = _boxesOf(
      paragraph,
      row,
      joins.bracket,
      joins.bracket + 1,
    ).firstOrNull?.toRect().shift(at);
    if (box == null) return none;
    // Past the box's rounded corner, into its edge, so they meet.
    const into = Radii.runMark;
    if (box.left > x + 1) {
      // The line along the box, inside its edge: a pixel high, its foot's
      // last or its top's first.
      final along = joins.foot ? box.bottom - 1 : box.top;
      return (
        down: joins.opens
            ? Rect.fromLTRB(x, along, x + 1, bottom)
            : Rect.fromLTRB(x, top, x + 1, along + 1),
        along: Rect.fromLTRB(x, along, box.left + into, along + 1),
      );
    }
    // A bracket at the guide's column: the guide runs into its box.
    return (
      down: joins.opens
          ? Rect.fromLTRB(x, box.bottom - into, x + 1, bottom)
          : Rect.fromLTRB(x, top, x + 1, box.top + into),
      along: null,
    );
  }

  /// How far over [paragraph], drawn from [at], its row starts, [rowHeight] tall.
  static double _topOf(
    RenderParagraph paragraph,
    Offset at,
    double rowHeight,
  ) => at.dy + (paragraph.size.height - rowHeight) / 2;

  /// What of row [row], [paragraph], drawn from [at], its row [rowHeight] tall,
  /// goes on into the rows about it.
  CodeMarksDown downIn(
    RenderParagraph paragraph, {
    required int row,
    required Offset at,
    required double rowHeight,
  }) {
    final (:from, to: rowEnd, :last, :inset) = _rowAt(row);
    final top = _topOf(paragraph, at, rowHeight);
    final selected = <Rect>[];
    // What it selects, past its end by a column where it runs on, as tall as the
    // row, to meet what's selected of the rows about it.
    if (marks.selects case final selects?) {
      for (final box in _boxesOf(paragraph, row, selects.from, selects.to)) {
        selected.add(
          Rect.fromLTRB(
            at.dx + box.left,
            top,
            at.dx + box.right,
            top + rowHeight,
          ),
        );
      }
      final endsHere = last && (rowEnd == null || selects.to >= rowEnd);
      if (selects.past && endsHere) {
        final end = paragraph
            .getOffsetForCaret(
              TextPosition(offset: math.max(0, (rowEnd ?? selects.to) - from)),
              Rect.zero,
            )
            .dx;
        selected.add(Rect.fromLTWH(at.dx + end, top, advance, rowHeight));
      }
    }
    // The guides, down the whole row, under its indent where it hangs;
    // the cursor's block's over that indent too.
    final guides = <({Rect at, Color colour})>[];
    for (final guide in marks.guides) {
      final x = guide.column * advance - inset;
      if (x < 0 && !guide.hangs) continue;
      guides.add((
        at: Rect.fromLTWH(at.dx + x, top, 1, rowHeight),
        colour: guide.colour,
      ));
    }
    if (marks.joins case final joins?) {
      final (:down, along: _) = _joinIn(
        paragraph,
        joins,
        row: row,
        at: at,
        top: top,
        rowHeight: rowHeight,
      );
      if (down != null) guides.add((at: down, colour: joins.colour));
    }
    return (selected: selected, guides: guides);
  }

  /// What stands under the text of row [row] alone, [paragraph], drawn from [at],
  /// its row [rowHeight] tall.
  void paintUnder(
    Canvas canvas,
    RenderParagraph paragraph, {
    required int row,
    required Offset at,
    required double rowHeight,
  }) {
    for (final run in marks.boxes) {
      for (final box in _boxesOf(paragraph, row, run.start, run.end)) {
        final rect = RRect.fromRectAndRadius(
          box.toRect().shift(at),
          const Radius.circular(Radii.runMark),
        );
        canvas
          ..drawRRect(rect, Paint()..color = run.fill)
          ..drawRRect(
            rect.deflate(.5),
            Paint()
              ..color = run.edge
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
      }
    }
    if (marks.joins case final joins?) {
      final (down: _, :along) = _joinIn(
        paragraph,
        joins,
        row: row,
        at: at,
        top: _topOf(paragraph, at, rowHeight),
        rowHeight: rowHeight,
      );
      if (along != null) {
        canvas.drawRect(along, Paint()..color = joins.colour);
      }
    }
  }

  /// What stands over the text of row [row], [paragraph], drawn from [at].
  void paintOver(
    Canvas canvas,
    RenderParagraph paragraph, {
    required int row,
    required Offset at,
  }) {
    final caret = marks.caret;
    if (caret == null) return;
    final (:from, to: rowEnd, :last, inset: _) = _rowAt(row);
    final inRow =
        caret >= from &&
        (rowEnd == null || caret < rowEnd || (caret == rowEnd && last));
    if (!inRow) return;
    final x = paragraph
        .getOffsetForCaret(TextPosition(offset: caret - from), Rect.zero)
        .dx;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(at.dx + x - 1, at.dy, 2, paragraph.size.height),
        // A thin bar's ends, round.
        const Radius.circular(Radii.round),
      ),
      Paint()..color = this.caret,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CodeMarks &&
      other.marks == marks &&
      other.caret == caret &&
      other.selection == selection &&
      other.advance == advance &&
      other.rows == rows &&
      other.text == text;

  @override
  int get hashCode => Object.hash(marks, caret, selection, advance, rows, text);
}
