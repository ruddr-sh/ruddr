import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/quoted_words.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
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
    this.at,
    required this.ground,
    required this.line,
    this.shown = 1,
    required super.child,
  });

  final QuotedWords? words;

  /// Which time of [words] it marks, from 0; null for the one nearest where
  /// they start.
  final int? time;

  /// Where they stand in its text, for one that knows, as a review's page,
  /// whose words that went stand among them: in place of looking for [words].
  final List<Stretch>? at;
  final Color ground;
  final Color line;
  final double shown;

  @override
  RenderMarkedWords createRenderObject(BuildContext context) =>
      RenderMarkedWords(
        words: words,
        time: time,
        at: at,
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
    ..at = at
    ..ground = ground
    ..line = line
    ..shown = shown;
}

/// [child] with words marked in it ([MarkedWords]) while there are [words] to
/// mark, or [at] these places: the mark fades in and out as a small change of
/// state does (motion.md), standing at once in what is drawn with it already.
/// One that wraps its words only once it has some to mark says so ([comes]), and
/// they fade in then.
class WordsMarked extends HookWidget {
  const WordsMarked({
    super.key,
    this.words,
    this.time,
    this.at,
    this.comes = false,
    required this.child,
  });

  final QuotedWords? words;
  final int? time;
  final List<Stretch>? at;
  final bool comes;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final marks = words != null || at != null;
    // What it marked last, which it keeps as the mark fades out.
    final last = useRef<(QuotedWords?, int?, List<Stretch>?)?>(null);
    if (marks) last.value = (words, time, at);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: comes ? 0 : null, end: marks ? 1 : 0),
      duration: Motion.of(context).short,
      curve: Motion.curve,
      builder: (context, shown, child) => MarkedWords(
        words: last.value?.$1,
        time: last.value?.$2,
        at: last.value?.$3,
        ground: palette.accentSoft,
        line: palette.accent,
        shown: shown,
        child: child,
      ),
      child: child,
    );
  }
}

/// What lays [MarkedWords] out and paints it.
class RenderMarkedWords extends RenderProxyBox {
  RenderMarkedWords({
    required this._words,
    this._time,
    this._at,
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

  List<Stretch>? _at;
  set at(List<Stretch>? value) {
    if (listEquals(value, _at)) return;
    _at = value;
    markNeedsPaint();
  }

  /// Where the words stand in it, a box for each line of them, in its own
  /// place; none while it holds none of them.
  List<Rect> get marked => switch ((_at, _words, child)) {
    (final at?, _, _?) => [
      for (final stretch in at) ..._boxesOf(this, _drawnIn(this).$2, stretch),
    ],
    (_, final words?, _?) => wordsIn(this, words, time: _time),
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

  /// Which time of [words] in what [root] draws starts nearest where they
  /// do, from 0: the same time of them in the text [root] was drawn from,
  /// whose own places differ, as an issue's Markdown's (A429); null where
  /// it holds none of them.
  static int? timeIn(RenderObject root, QuotedWords words) =>
      QuotedWords.nearestOf([
        for (final time in words.timesIn(_drawnIn(root).$1)) time.from,
      ], words.start);

  /// Whether [words], selected in what [root] draws, take in [others] where
  /// those stand in it now, the [time]th of them, as [wordsIn] finds them;
  /// never where it holds them no more (A704).
  static bool takeIn(
    RenderObject root,
    QuotedWords words,
    QuotedWords others, {
    int? time,
  }) {
    final text = _drawnIn(root).$1;
    return switch ((
      _foundIn(text, words, null),
      _foundIn(text, others, time),
    )) {
      (final all?, final part?) => all.from <= part.from && all.to >= part.to,
      _ => false,
    };
  }

  /// Where [text] holds [words], the [time]th of them, as [wordsIn] says; null
  /// where it holds none.
  static Stretch? _foundIn(String text, QuotedWords words, int? time) {
    final times = words.timesIn(text);
    return times.isEmpty
        ? null
        : times[time == null
              ? QuotedWords.nearestOf([
                  for (final time in times) time.from,
                ], words.start)!
              : math.min(time, times.length - 1)];
  }

  /// Where [words] stand in what [root] draws, a box for each line of
  /// them, in [root]'s own place, found as [MarkedWords] finds them: in its
  /// selectable paragraphs' own text, the [time]th of them, the last where
  /// it holds fewer, or with none the time nearest where they
  /// [QuotedWords.start]; none where it holds none of them. As an issue's
  /// margin finds a note's words to stand level with (A429).
  static List<Rect> wordsIn(RenderObject root, QuotedWords words, {int? time}) {
    final (text, at) = _drawnIn(root);
    final found = _foundIn(text, words, time);
    return found == null ? const [] : _boxesOf(root, at, found);
  }

  /// A box for each line of [stretch] of what [root] draws, whose characters
  /// stand [at] these places of its paragraphs, in [root]'s own place.
  static List<Rect> _boxesOf(
    RenderObject root,
    List<(RenderParagraph, int)> at,
    Stretch stretch,
  ) {
    final end = math.min(stretch.to, at.length);
    final rects = <Rect>[];
    var from = stretch.from;
    while (from < end) {
      final (paragraph, first) = at[from];
      var to = from;
      while (to + 1 < end && at[to + 1].$1 == paragraph) {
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
