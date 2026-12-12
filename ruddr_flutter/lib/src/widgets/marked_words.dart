import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/quoted_words.dart';

/// [child], with [words] in what it draws marked (design page 73's `.mkw`):
/// [ground] under them, and a line in [line] along their foot, painted
/// under their letters, as the selection is, at [shown] of their strength.
/// The words are found in its text as a selection in it counts it: its
/// selectable paragraphs' own text, in their order, joined with nothing
/// between, the words' runs of whitespace standing for any run or none, as
/// a copy parts what a selection holds; the time nearest where they
/// [QuotedWords.start] is the one marked. Words it doesn't hold mark
/// nothing.
class MarkedWords extends SingleChildRenderObjectWidget {
  const MarkedWords({
    super.key,
    required this.words,
    required this.ground,
    required this.line,
    this.shown = 1,
    required super.child,
  });

  final QuotedWords? words;
  final Color ground;
  final Color line;
  final double shown;

  @override
  RenderMarkedWords createRenderObject(BuildContext context) =>
      RenderMarkedWords(words: words, ground: ground, line: line, shown: shown);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderMarkedWords renderObject,
  ) => renderObject
    ..words = words
    ..ground = ground
    ..line = line
    ..shown = shown;
}

/// What lays [MarkedWords] out and paints it.
class RenderMarkedWords extends RenderProxyBox {
  RenderMarkedWords({
    required this._words,
    required this._ground,
    required this._line,
    required this._shown,
  });

  /// How thick the line along the words' foot is (`.mkw`'s inset shadow).
  static const lineWidth = 1.5;

  QuotedWords? _words;
  set words(QuotedWords? value) {
    if (value == _words) return;
    _words = value;
    markNeedsPaint();
  }

  Color _ground;
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  Color _line;
  set line(Color value) {
    if (value == _line) return;
    _line = value;
    markNeedsPaint();
  }

  /// How strong its mark is now, from none at 0 to its own at 1.
  double get shown => _shown;
  double _shown;
  set shown(double value) {
    if (value == _shown) return;
    _shown = value;
    markNeedsPaint();
  }

  /// Where the words stand in it, a box for each line of them, in its own
  /// place; none while it holds none of them.
  List<Rect> get marked {
    final words = _words;
    final child = this.child;
    if (words == null || child == null) return const [];
    // Each selectable paragraph's text, and where each of its characters
    // stands in it: what a selection counts, without what stands in for a
    // widget among its words.
    final text = StringBuffer();
    final at = <(RenderParagraph, int)>[];
    void visit(RenderObject object) {
      if (object is RenderParagraph && object.registrar != null) {
        final plain = object.text.toPlainText(includeSemanticsLabels: false);
        for (var i = 0; i < plain.length; i++) {
          if (plain.codeUnitAt(i) == PlaceholderSpan.placeholderCodeUnit) {
            continue;
          }
          text.writeCharCode(plain.codeUnitAt(i));
          at.add((object, i));
        }
      }
      object.visitChildren(visit);
    }

    visit(child);
    final pattern = RegExp(
      [
        for (final part in words.text.trim().split(RegExp(r'\s+')))
          RegExp.escape(part),
      ].join(r'\s*'),
    );
    Match? nearest;
    for (final match in pattern.allMatches(text.toString())) {
      if (match.end == match.start) continue;
      if (nearest == null ||
          (match.start - words.start).abs() <
              (nearest.start - words.start).abs()) {
        nearest = match;
      }
    }
    if (nearest == null) return const [];
    final rects = <Rect>[];
    var from = nearest.start;
    while (from < nearest.end) {
      final (paragraph, first) = at[from];
      var to = from;
      while (to + 1 < nearest.end && at[to + 1].$1 == paragraph) {
        to++;
      }
      final transform = paragraph.getTransformTo(this);
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: first, extentOffset: at[to].$2 + 1),
      )) {
        rects.add(MatrixUtils.transformRect(transform, box.toRect()));
      }
      from = to + 1;
    }
    return rects;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shown > 0) {
      final ground = Paint()
        ..color = _ground.withValues(alpha: _ground.a * _shown);
      final line = Paint()..color = _line.withValues(alpha: _line.a * _shown);
      for (final rect in marked) {
        final box = rect.shift(offset);
        context.canvas
          ..drawRect(box, ground)
          ..drawRect(
            Rect.fromLTRB(
              box.left,
              box.bottom - lineWidth,
              box.right,
              box.bottom,
            ),
            line,
          );
      }
    }
    super.paint(context, offset);
  }
}
