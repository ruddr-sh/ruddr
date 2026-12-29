import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/quoted_words.dart';
import 'as_written.dart' show RenderAsWritten;

/// [child], with [words] in what it draws marked (design page 73's `.mkw`):
/// [ground] under them, and a line in [line] along their foot, painted
/// under their letters, as the selection is, at [shown] of their strength.
/// The words are found in its text as a selection in it counts it: its
/// selectable paragraphs' own text, in their order, joined with nothing
/// between, the words' runs of whitespace standing for any run or none, as
/// a copy parts what a selection holds; the time nearest where they
/// [QuotedWords.start] is the one marked, or the [time]th of them, as for
/// words whose start counts another text. Words it doesn't hold mark
/// nothing.
class MarkedWords extends SingleChildRenderObjectWidget {
  const MarkedWords({
    super.key,
    required this.words,
    this.time,
    required this.ground,
    required this.line,
    this.shown = 1,
    required super.child,
  });

  final QuotedWords? words;

  /// Which time of [words] it marks, from 0; null for the one nearest where
  /// they start.
  final int? time;
  final Color ground;
  final Color line;
  final double shown;

  @override
  RenderMarkedWords createRenderObject(BuildContext context) =>
      RenderMarkedWords(
        words: words,
        time: time,
        ground: ground,
        line: line,
        shown: shown,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderMarkedWords renderObject,
  ) => renderObject
    ..words = words
    ..time = time
    ..ground = ground
    ..line = line
    ..shown = shown;
}

/// What lays [MarkedWords] out and paints it.
class RenderMarkedWords extends RenderProxyBox {
  RenderMarkedWords({
    required this._words,
    this._time,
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

  int? _time;
  set time(int? value) {
    if (value == _time) return;
    _time = value;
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
  List<Rect> get marked => switch ((_words, child)) {
    (final words?, _?) => wordsIn(this, words, time: _time),
    _ => const [],
  };

  /// [root]'s selectable paragraphs' own text, in their order, joined with
  /// nothing between, and where each of its characters stands in it: what a
  /// selection counts, a chip's own words where it stands among theirs, and
  /// for one that shows its words another way ([AsWritten]), those, all of it
  /// standing for them.
  static (String, List<(RenderParagraph, int)>) _drawnIn(RenderObject root) {
    final text = <int>[];
    final at = <(RenderParagraph, int)>[];
    void visit(RenderObject object) {
      if (object is RenderAsWritten) {
        final from = at.length;
        object.visitChildren(visit);
        if (at.length == from) return;
        final (first, last) = (at[from], at.last);
        final words = object.words.codeUnits;
        text.replaceRange(from, at.length, words);
        at.replaceRange(from, at.length, [
          for (var i = 1; i < words.length; i++) first,
          last,
        ]);
        return;
      }
      if (object is! RenderParagraph || object.registrar == null) {
        return object.visitChildren(visit);
      }
      final among = <RenderObject>[];
      object.visitChildren(among.add);
      final chips = among.iterator;
      final plain = object.text.toPlainText(includeSemanticsLabels: false);
      for (var i = 0; i < plain.length; i++) {
        if (plain.codeUnitAt(i) == PlaceholderSpan.placeholderCodeUnit) {
          if (chips.moveNext()) visit(chips.current);
          continue;
        }
        text.add(plain.codeUnitAt(i));
        at.add((object, i));
      }
    }

    root.visitChildren(visit);
    return (String.fromCharCodes(text), at);
  }

  /// Each time [words] stand in [text], in their order, the words' runs of
  /// whitespace standing for any run or none.
  static List<Match> _timesIn(String text, String words) {
    final pattern = RegExp(
      [
        for (final part in words.trim().split(RegExp(r'\s+')))
          RegExp.escape(part),
      ].join(r'\s*'),
    );
    return [
      for (final match in pattern.allMatches(text))
        if (match.end > match.start) match,
    ];
  }

  /// Which time of [words] in what [root] draws starts nearest where they
  /// do, from 0: the same time of them in the text [root] was drawn from,
  /// whose own places differ, as an issue's Markdown's (A429); null where
  /// it holds none of them.
  static int? timeIn(RenderObject root, QuotedWords words) => nearestOf([
    for (final match in _timesIn(_drawnIn(root).$1, words.text)) match.start,
  ], words.start);

  /// Which of [starts] is nearest [start], from 0; null for none.
  static int? nearestOf(List<int> starts, int start) {
    int? nearest;
    for (final (index, each) in starts.indexed) {
      if (nearest == null ||
          (each - start).abs() < (starts[nearest] - start).abs()) {
        nearest = index;
      }
    }
    return nearest;
  }

  /// Where [words] stand in what [root] draws, a box for each line of
  /// them, in [root]'s own place, found as [MarkedWords] finds them: in its
  /// selectable paragraphs' own text, the [time]th of them, the last where
  /// it holds fewer, or with none the time nearest where they
  /// [QuotedWords.start]; none where it holds none of them. As an issue's
  /// margin finds a note's words to stand level with (A429).
  static List<Rect> wordsIn(RenderObject root, QuotedWords words, {int? time}) {
    final (text, at) = _drawnIn(root);
    final times = _timesIn(text, words.text);
    if (times.isEmpty) return const [];
    final nearest =
        times[time == null
            ? nearestOf([for (final match in times) match.start], words.start)!
            : math.min(time, times.length - 1)];
    final rects = <Rect>[];
    var from = nearest.start;
    while (from < nearest.end) {
      final (paragraph, first) = at[from];
      var to = from;
      while (to + 1 < nearest.end && at[to + 1].$1 == paragraph) {
        to++;
      }
      final transform = paragraph.getTransformTo(root);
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
