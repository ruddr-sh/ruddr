import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:ruddr_client/find_words.dart';

import '../model/chat_find.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'written_words.dart' show RenderWrittenWords;

/// What a Find lights in what's under it (A550; design page 129): the words
/// it looks for in each [FoundWords], and the thing you're on, whose first
/// match is the stronger.
class FoundScope extends InheritedWidget {
  const FoundScope({
    super.key,
    this.words,
    this.on,
    this.onId,
    required super.child,
  });

  /// What it looks for; null while none does.
  final FindWords? words;

  /// What you're on; null for none.
  final FoundItem? on;

  /// The same by its id alone, for a Find that looks in what is no message, as
  /// the number of a line of a check's log (A750).
  final String? onId;

  static FoundScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FoundScope>();

  /// What you're on in the Find around [context].
  static FoundItem? onOf(BuildContext context) => _of(context)?.on;

  @override
  bool updateShouldNotify(FoundScope oldWidget) =>
      words != oldWidget.words || on != oldWidget.on || onId != oldWidget.onId;
}

/// [child], what a Find looks through of the thing [item], as a message's
/// words or a decision's question, with the words looked for lit where it
/// draws them (the page's `mark`): each on the accent's soft ground, and the
/// first of the thing you're on on the accent itself (`mark.now`), as small
/// changes of state do. A match is one run of words in one paragraph, a
/// table's cell or a block of code, whose lines go on in rows of their own
/// ([RenderWrittenWords]), whatever the words before it are: past the first
/// [skips] characters of each, which aren't the thing's own.
class FoundWords extends StatelessWidget {
  const FoundWords({
    super.key,
    required String this.item,
    this.whole,
    this.skips = 0,
    required this.child,
  }) : words = null;

  /// [child] with [words] lit in it, whatever Find is around it, as in a row
  /// of what one found.
  const FoundWords.of(
    FindWords this.words, {
    super.key,
    this.skips = 0,
    required this.child,
  }) : item = null,
       whole = null;

  final FindWords? words;
  final String? item;

  /// All that the thing says, asked while a Find looks for something, where it finds
  /// only one that holds every word it looks for, as a line of a check's log (A750):
  /// none of its words is lit in one that doesn't. Null for a thing whose words are
  /// lit as they are.
  final String Function()? whole;
  final int skips;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = words == null ? FoundScope._of(context) : null;
    final looked = words ?? scope?.words;
    final whole = this.whole;
    return _Lit(
      words: whole == null || (looked?.heldBy(whole()) ?? false)
          ? looked
          : null,
      on: item != null && (scope?.on?.itemId ?? scope?.onId) == item,
      skips: skips,
      duration: Motion.of(context).short,
      palette: Palette.of(context),
      child: child,
    );
  }
}

/// [FoundWords] as it fades in what it lights.
class _Lit extends StatefulWidget {
  const _Lit({
    required this.words,
    required this.on,
    required this.skips,
    required this.duration,
    required this.palette,
    required this.child,
  });

  final FindWords? words;
  final bool on;
  final int skips;
  final Duration duration;
  final Palette palette;
  final Widget child;

  @override
  State<_Lit> createState() => _LitState();
}

class _LitState extends State<_Lit> {
  /// What it lit last, kept as it fades out.
  FindWords? _last;

  @override
  Widget build(BuildContext context) {
    final words = widget.words;
    final lit = words != null && !words.isEmpty;
    if (lit) _last = words;
    return TweenAnimationBuilder<Offset>(
      tween: Tween(end: Offset(lit ? 1 : 0, lit && widget.on ? 1 : 0)),
      duration: widget.duration,
      curve: Motion.curve,
      builder: (context, shown, child) => _FoundWords(
        words: shown.dx == 0 ? null : _last,
        on: widget.on,
        skips: widget.skips,
        soft: widget.palette.accentSoft,
        strong: widget.palette.accent,
        onStrong: widget.palette.onAccent,
        shown: shown.dx,
        stronger: shown.dy,
        child: child,
      ),
      child: widget.child,
    );
  }
}

class _FoundWords extends SingleChildRenderObjectWidget {
  const _FoundWords({
    required this.words,
    required this.on,
    required this.skips,
    required this.soft,
    required this.strong,
    required this.onStrong,
    required this.shown,
    required this.stronger,
    required super.child,
  });

  final FindWords? words;
  final bool on;
  final int skips;
  final Color soft;
  final Color strong;
  final Color onStrong;
  final double shown;
  final double stronger;

  @override
  RenderFoundWords createRenderObject(BuildContext context) =>
      RenderFoundWords().._takes(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderFoundWords renderObject,
  ) => renderObject.._takes(this);
}

/// A match a [FoundWords] draws: its characters in the paragraph that draws
/// them, or in each of those that do, as the rows a long line of code goes on
/// in, and a box for each line of them, in the [RenderFoundWords]' own place.
typedef FoundMatch = ({
  List<({RenderParagraph paragraph, int start, int end})> pieces,
  List<Rect> boxes,
});

/// What lights a [FoundWords]' matches: over what it draws, whose own
/// grounds, as a code block's, would hide what's under them.
class RenderFoundWords extends RenderProxyBox {
  _FoundWords? _as;

  void _takes(_FoundWords as) {
    final was = _as;
    _as = as;
    if (was == null ||
        was.words != as.words ||
        was.on != as.on ||
        was.skips != as.skips ||
        was.soft != as.soft ||
        was.strong != as.strong ||
        was.shown != as.shown ||
        was.stronger != as.stronger) {
      markNeedsPaint();
    }
  }

  /// How far past its words a match's ground goes (the page's `mark`).
  static const _aside = 1.5;
  static const _over = 1.0;

  /// What it lights now, in the order it draws them, their boxes [cut] where
  /// what's between cuts them, as a wide block of code its lines: not while
  /// what holds it lays out, when what's between can't say yet.
  List<FoundMatch> matchesIn({bool cut = true}) {
    final as = _as;
    final words = as?.words;
    if (as == null || words == null) return const [];
    final found = <FoundMatch>[];
    // Those in [text], which [paragraphs] draw, each from where it says on.
    void find(
      String text,
      List<({RenderParagraph paragraph, int from, int to})> paragraphs,
    ) {
      for (final mark in words.marksIn(text)) {
        if (mark.start < as.skips) continue;
        final pieces = [
          for (final (:paragraph, :from, :to) in paragraphs)
            if (from < mark.end && to > mark.start)
              (
                paragraph: paragraph,
                start: math.max(mark.start, from) - from,
                end: math.min(mark.end, to) - from,
              ),
        ];
        final boxes = [
          for (final (:paragraph, :start, :end) in pieces)
            ..._boxesOf(paragraph, start, end, cut: cut),
        ];
        if (boxes.isNotEmpty) found.add((pieces: pieces, boxes: boxes));
      }
    }

    void visit(RenderObject object) {
      if (object is RenderWrittenWords) {
        return find(object.text, [
          for (final (:paragraph, :from) in object.paragraphs)
            if (paragraph.hasSize)
              (
                paragraph: paragraph,
                from: from,
                to: from + _wordsOf(paragraph).length,
              ),
        ]);
      }
      if (object is RenderParagraph && object.hasSize) {
        final text = _wordsOf(object);
        find(text, [(paragraph: object, from: 0, to: text.length)]);
      }
      _eachIn(object, visit);
    }

    if (child case final child?) visit(child);
    return found;
  }

  /// [paragraph]'s words, a widget among them standing for one character, as
  /// its boxes count it.
  static String _wordsOf(RenderParagraph paragraph) =>
      paragraph.text.toPlainText(includeSemanticsLabels: false);

  /// Visits each child of [object] that shows, as a screen reader's are, and
  /// those one is told of in other words, as a line that says it whole.
  static void _eachIn(RenderObject object, RenderObjectVisitor visit) =>
      switch (object) {
        RenderExcludeSemantics() ||
        RenderSemanticsAnnotations() => object.visitChildren(visit),
        _ => object.visitChildrenForSemantics(visit),
      };

  /// Where characters [start] to [end] of [paragraph] show in this, a box
  /// for each line.
  List<Rect> _boxesOf(
    RenderParagraph paragraph,
    int start,
    int end, {
    bool cut = true,
  }) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: end),
    );
    if (boxes.isEmpty) return const [];
    final to = paragraph.getTransformTo(this);
    var room = Rect.largest;
    for (RenderObject at = paragraph; cut && at != this; at = at.parent!) {
      if (at.parent?.describeApproximatePaintClip(at) case final clip?) {
        room = room.intersect(
          MatrixUtils.transformRect(at.parent!.getTransformTo(this), clip),
        );
      }
    }
    return [
      for (final box in boxes)
        if (MatrixUtils.transformRect(to, box.toRect()).intersect(room)
            case final Rect shown when shown.width > 0 && shown.height > 0)
          shown,
    ];
  }

  /// The first match of the thing you're on that [root] draws, as a box in
  /// [root]'s own place, as [root] lays out too; null while it draws none.
  static Rect? strongIn(RenderObject root) {
    Rect? found;
    void visit(RenderObject object) {
      if (found != null) return;
      if (object is RenderFoundWords && (object._as?.on ?? false)) {
        if (object.matchesIn(cut: false).firstOrNull case final match?) {
          found = MatrixUtils.transformRect(
            object.getTransformTo(root),
            match.boxes.reduce((all, each) => all.expandToInclude(each)),
          );
          return;
        }
      }
      _eachIn(object, visit);
    }

    visit(root);
    return found;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final as = _as;
    if (as == null || as.shown == 0) return;
    for (final (at, match) in matchesIn().indexed) {
      final stronger = at == 0 ? as.stronger : 0.0;
      _light(context.canvas, offset, match, as.soft, as.shown * (1 - stronger));
      if (stronger == 0) continue;
      _light(context.canvas, offset, match, as.strong, stronger);
      _write(context.canvas, offset, match, as.onStrong, stronger);
    }
  }

  static void _light(
    Canvas canvas,
    Offset offset,
    FoundMatch match,
    Color ground,
    double shown,
  ) {
    if (shown == 0) return;
    final paint = Paint()..color = ground.withValues(alpha: ground.a * shown);
    for (final box in match.boxes) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            box.left - _aside,
            box.top - _over,
            box.right + _aside,
            box.bottom + _over,
          ).shift(offset),
          const Radius.circular(Radii.foundMark),
        ),
        paint,
      );
    }
  }

  /// Writes [match]'s words again in [ink] over its ground, each line's in
  /// its box, as they stand in their paragraph, and as large as that's drawn: a
  /// line of code is smaller than what it's laid out as.
  void _write(
    Canvas canvas,
    Offset offset,
    FoundMatch match,
    Color ink,
    double shown,
  ) {
    for (final (:paragraph, :start, :end) in match.pieces) {
      _writePiece(canvas, offset, paragraph, start, end, ink, shown);
    }
  }

  void _writePiece(
    Canvas canvas,
    Offset offset,
    RenderParagraph paragraph,
    int start,
    int end,
    Color ink,
    double shown,
  ) {
    final text = _wordsOf(paragraph);
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..transform(paragraph.getTransformTo(this).storage);
    var from = start;
    while (from < end) {
      // As far as one line and one type go.
      final (style, until) = _typeAt(paragraph.text, from);
      final line = _boxesOf(paragraph, from, from + 1).firstOrNull;
      var to = from + 1;
      while (to < math.min(end, until)) {
        final next = _boxesOf(paragraph, to, to + 1).firstOrNull;
        if (line == null || next == null || next.top > line.bottom) break;
        to++;
      }
      if (line != null) {
        final words = TextPainter(
          text: TextSpan(
            text: text.substring(from, to),
            style: style.copyWith(color: ink.withValues(alpha: shown)),
          ),
          textDirection: paragraph.textDirection,
          textScaler: paragraph.textScaler,
          locale: paragraph.locale,
          textHeightBehavior: paragraph.textHeightBehavior,
        )..layout();
        final own = words.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: to - from),
        );
        final stands = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: from, extentOffset: from + 1),
        );
        if ((own.firstOrNull, stands.firstOrNull) case (
          final box?,
          final at?,
        )) {
          words.paint(canvas, Offset(at.left - box.left, at.top - box.top));
        }
        words.dispose();
      }
      from = to;
    }
    canvas.restore();
  }

  /// The type of the character at [at] in [span], all it takes from those
  /// around it in it, and where the words in that type end.
  static (TextStyle, int) _typeAt(InlineSpan span, int at) {
    var next = 0;
    (TextStyle, int)? found;
    void visit(InlineSpan span, TextStyle around) {
      if (found != null) return;
      final style = around.merge(span.style);
      if (span is! TextSpan) {
        next++;
        return;
      }
      final until = next + (span.text?.length ?? 0);
      if (at < until) {
        found = (style, until);
        return;
      }
      next = until;
      span.children?.forEach((child) => visit(child, style));
    }

    visit(span, const TextStyle());
    return found ?? (const TextStyle(), at + 1);
  }
}
