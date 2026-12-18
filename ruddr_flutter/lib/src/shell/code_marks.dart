import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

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

/// [child], a row of a line's text, its text's code units from [from] on,
/// [inset] past where its line's text starts, with [marks] drawn by where
/// its characters stand: the selection and the boxes under it, then the
/// guides, [advance] wide a column, down [rowHeight], and where the
/// block's meets its bracket, then the caret over it.
class CodeMarks extends SingleChildRenderObjectWidget {
  const CodeMarks({
    super.key,
    required this.marks,
    required this.caret,
    required this.selection,
    required this.advance,
    required this.rowHeight,
    this.from = 0,
    this.to,
    this.last = true,
    this.inset = 0,
    required super.child,
  });

  final CodeLineMarks marks;
  final Color caret;
  final Color selection;
  final double advance;
  final double rowHeight;
  final int from;

  /// Where its row's code units end; its line's end for the last row.
  final int? to;

  /// Whether it's its line's last row, where the caret at its end stands.
  final bool last;
  final double inset;

  @override
  RenderCodeMarks createRenderObject(BuildContext context) => RenderCodeMarks(
    marks: marks,
    caret: caret,
    selection: selection,
    advance: advance,
    rowHeight: rowHeight,
    from: from,
    to: to,
    last: last,
    inset: inset,
  );

  @override
  void updateRenderObject(BuildContext context, RenderCodeMarks renderObject) =>
      renderObject
        ..marks = marks
        ..caret = caret
        ..selection = selection
        ..advance = advance
        ..rowHeight = rowHeight
        ..from = from
        ..to = to
        ..last = last
        ..inset = inset;
}

class RenderCodeMarks extends RenderProxyBox {
  RenderCodeMarks({
    required this._marks,
    required this._caret,
    required this._selection,
    required this._advance,
    required this._rowHeight,
    required this._from,
    required this._to,
    required this._last,
    required this._inset,
  });

  CodeLineMarks _marks;
  set marks(CodeLineMarks value) {
    if (value == _marks) return;
    _marks = value;
    markNeedsPaint();
  }

  Color _caret;
  set caret(Color value) {
    if (value == _caret) return;
    _caret = value;
    markNeedsPaint();
  }

  Color _selection;
  set selection(Color value) {
    if (value == _selection) return;
    _selection = value;
    markNeedsPaint();
  }

  double _advance;
  set advance(double value) {
    if (value == _advance) return;
    _advance = value;
    markNeedsPaint();
  }

  double _rowHeight;
  set rowHeight(double value) {
    if (value == _rowHeight) return;
    _rowHeight = value;
    markNeedsPaint();
  }

  int _from;
  set from(int value) {
    if (value == _from) return;
    _from = value;
    markNeedsPaint();
  }

  int? _to;
  set to(int? value) {
    if (value == _to) return;
    _to = value;
    markNeedsPaint();
  }

  bool _last;
  set last(bool value) {
    if (value == _last) return;
    _last = value;
    markNeedsPaint();
  }

  double _inset;
  set inset(double value) {
    if (value == _inset) return;
    _inset = value;
    markNeedsPaint();
  }

  /// The paragraph its text is laid out in.
  RenderParagraph? get _paragraph {
    RenderObject? at = child;
    while (at != null) {
      if (at is RenderParagraph) return at;
      RenderObject? next;
      at.visitChildren((each) => next ??= each);
      at = next;
    }
    return null;
  }

  /// Where [run] of its line stands in its paragraph, as boxes; none past
  /// its row.
  List<TextBox> _boxesOf(RenderParagraph paragraph, int start, int end) {
    final rowEnd = _to;
    final from = math.max(start, _from) - _from;
    final to = (rowEnd == null ? end : math.min(end, rowEnd)) - _from;
    if (to <= from) return const [];
    return paragraph.getBoxesForSelection(
      TextSelection(baseOffset: from, extentOffset: to),
    );
  }

  /// Where the cursor's block's guide meets its bracket [joins], on this
  /// row, from [left], the row's own, its text from [at], and from [top]
  /// down its row: on the bracket's row, a line from the guide to the
  /// bracket's box along its foot or its top, the guide down from it to
  /// the row's foot, or from the row's top down to it, both meeting its
  /// box with no ground between them, from its guide's column out over
  /// the hang before a row its line wraps onto; on a row of its line
  /// before the bracket's, a closing one's, or past it, an opening one's,
  /// the guide down the whole row, over the hang before it too.
  void _paintJoin(
    Canvas canvas,
    RenderParagraph paragraph,
    CodeGuideJoin joins,
    double left,
    Offset at,
    double top,
  ) {
    final paint = Paint()..color = joins.colour;
    final x = left + joins.column * _advance - _inset;
    final bottom = top + _rowHeight;
    final rowEnd = _to;
    final past = joins.bracket < _from;
    if (past || (rowEnd != null && joins.bracket >= rowEnd)) {
      // Down the whole row, over the hang before it too, as VS Code draws
      // its bracket pair's guide down the rows a line wraps onto.
      if (past == joins.opens) {
        canvas.drawRect(Rect.fromLTRB(x, top, x + 1, bottom), paint);
      }
      return;
    }
    final box = _boxesOf(
      paragraph,
      joins.bracket,
      joins.bracket + 1,
    ).firstOrNull?.toRect().shift(at);
    if (box == null) return;
    // Past the box's rounded corner, into its edge, so they meet.
    const into = Radii.runMark;
    if (box.left > x + 1) {
      // The line along the box, inside its edge: a pixel high, its foot's
      // last or its top's first.
      final along = joins.foot ? box.bottom - 1 : box.top;
      canvas
        ..drawRect(Rect.fromLTRB(x, along, box.left + into, along + 1), paint)
        ..drawRect(
          joins.opens
              ? Rect.fromLTRB(x, along, x + 1, bottom)
              : Rect.fromLTRB(x, top, x + 1, along + 1),
          paint,
        );
      return;
    }
    // A bracket at the guide's column: the guide runs into its box.
    canvas.drawRect(
      joins.opens
          ? Rect.fromLTRB(x, box.bottom - into, x + 1, bottom)
          : Rect.fromLTRB(x, top, x + 1, box.top + into),
      paint,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paragraph = _paragraph;
    final marks = _marks;
    if (paragraph == null || marks.isEmpty) {
      return super.paint(context, offset);
    }
    final canvas = context.canvas;
    // Its paragraph's place in it.
    final within = paragraph.localToGlobal(Offset.zero, ancestor: this);
    final at = offset + within;
    final textHeight = paragraph.size.height;
    // What it selects, past its end by a column where it runs on.
    if (marks.selects case final selects?) {
      final paint = Paint()..color = _selection;
      for (final box in _boxesOf(paragraph, selects.from, selects.to)) {
        canvas.drawRect(box.toRect().shift(at), paint);
      }
      final rowEnd = _to;
      final endsHere = _last && (rowEnd == null || selects.to >= rowEnd);
      if (selects.past && endsHere) {
        final end = paragraph
            .getOffsetForCaret(
              TextPosition(offset: math.max(0, (rowEnd ?? selects.to) - _from)),
              Rect.zero,
            )
            .dx;
        canvas.drawRect(
          Rect.fromLTWH(at.dx + end, at.dy, _advance, textHeight),
          paint,
        );
      }
    }
    for (final run in marks.boxes) {
      for (final box in _boxesOf(paragraph, run.start, run.end)) {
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
    // The guides, down the whole row, under its indent where it hangs;
    // the cursor's block's over that indent too.
    final top = offset.dy + (size.height - _rowHeight) / 2;
    for (final guide in marks.guides) {
      final x = guide.column * _advance - _inset;
      if (x < 0 && !guide.hangs) continue;
      canvas.drawRect(
        Rect.fromLTWH(offset.dx + x, top, 1, _rowHeight),
        Paint()..color = guide.colour,
      );
    }
    if (marks.joins case final joins?) {
      _paintJoin(canvas, paragraph, joins, offset.dx, at, top);
    }
    super.paint(context, offset);
    if (marks.caret case final caret?) {
      final rowEnd = _to;
      final inRow =
          caret >= _from &&
          (rowEnd == null || caret < rowEnd || (caret == rowEnd && _last));
      if (inRow) {
        final x = paragraph
            .getOffsetForCaret(TextPosition(offset: caret - _from), Rect.zero)
            .dx;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(at.dx + x - 1, at.dy, 2, textHeight),
            // A thin bar's ends, round.
            const Radius.circular(Radii.round),
          ),
          Paint()..color = _caret,
        );
      }
    }
  }
}
