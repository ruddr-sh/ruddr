import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

// What a line of code shows of the cursor that reads it (A152; review.md,
// *Round 4*: a cursor that reads, its symbol's places boxed, its writes
// darker; brackets by depth, the pair around the cursor boxed, the guide of
// its block in their colour, joined to its opening bracket by a line under
// its opening line, every other guide gray): the caret, the selection, the
// boxes, the guides and that line, drawn over and under each row of its
// text by where its characters stand.

/// A box over a run of a line's text, from [start] to [end], filled and
/// edged (round 4's `.oc`, `.ow` and a bracket's `.bx`).
typedef CodeBox = ({int start, int end, Color fill, Color edge});

/// A block's guide down a line (round 4's `.gd`): the column it stands at,
/// in the code's type, and its colour.
typedef CodeGuideDrawn = ({int column, Color colour});

/// The line under the cursor's block's opening line (L301; VS Code's
/// horizontal bracket guide): from its guide's [column], in the code's
/// type, to the left edge of its opening bracket, at [bracket] in its
/// line's code units, in the guide's [colour], at the foot of the row that
/// holds the bracket.
typedef CodeGuideJoin = ({int column, int bracket, Color colour});

/// What a line draws of the cursor: its [caret], before the code unit
/// there; what it [selects], and whether that runs on past its end; its
/// [boxes]; its [guides]; the line under it that [joins] its block's guide
/// to its opening bracket; and whether it's the cursor's line
/// ([cursorLine], `.cl.cur`).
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
/// guides, [advance] wide a column, down [rowHeight], and the line that
/// joins one to its opening bracket, then the caret over it.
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
    // The guides, down the whole row, under its indent where it hangs.
    final top = offset.dy + (size.height - _rowHeight) / 2;
    for (final guide in marks.guides) {
      final x = guide.column * _advance - _inset;
      if (x < 0) continue;
      canvas.drawRect(
        Rect.fromLTWH(offset.dx + x, top, 1, _rowHeight),
        Paint()..color = guide.colour,
      );
    }
    // The line under the block's opening line, at the foot of the row that
    // holds its bracket, where the guide below starts: from its guide's
    // column, on a row its line wraps onto out over the hang before it.
    if (marks.joins case final joins?) {
      final below = top + _rowHeight;
      final bracket = _boxesOf(
        paragraph,
        joins.bracket,
        joins.bracket + 1,
      ).firstOrNull;
      if (bracket != null) {
        final from = offset.dx + joins.column * _advance - _inset;
        final to = at.dx + bracket.left;
        if (to > from) {
          canvas.drawRect(
            Rect.fromLTRB(from, below - 1, to, below),
            Paint()..color = joins.colour,
          );
        }
      }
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
