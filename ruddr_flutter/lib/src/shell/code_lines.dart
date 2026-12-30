import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueNotifier, listEquals, precisionErrorTolerance;
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart' show Radii;
import '../widgets/follows_foot.dart' show atFoot;
import '../widgets/glyph.dart';
import '../widgets/selection_lines.dart';
import '../widgets/wide_block.dart';
import '../widgets/width_builder.dart';
import '../widgets/written_words.dart';
import 'code_wrap.dart';
import 'copy_button.dart';

// Lines of code outside a code view: a message's, a note's, a thread's and a
// decision's, and a suggested change's (scroll.md, *What's wider than its
// room*; design page 152).

/// Whether [code] is drawn with letters, as a tree or a box is: it holds one
/// of Unicode's box-drawing characters or its blocks, U+2500 to U+259F, which
/// stand as drawn only while each line is whole.
bool isDrawnWithLetters(String code) =>
    code.codeUnits.any((unit) => unit >= 0x2500 && unit <= 0x259F);

/// The type lines of code stand in: [style], each as tall as its [strut] with
/// one.
typedef CodeType = ({TextStyle style, StrutStyle? strut});

/// [lines] of code, part of a [WrittenWords]' text from [from] on: each as wide
/// as its letters where there's room, and, where they [wrap], one that's longer
/// going on in rows under itself, as the review's code does ([CodeWrap]), each
/// [hangs] letters past its line's own indent. Whole, they're as wide as the
/// longest, whatever the room.
///
/// Given the number of its first, [firstNumber], each line's stands before it,
/// at its first row, no part of what's written.
class CodeLines extends StatelessWidget {
  const CodeLines({
    super.key,
    required this.lines,
    required this.type,
    this.wrap = true,
    this.hangs = 0,
    this.from = 0,
    this.firstNumber,
    this.numbers,
  });

  final List<TextSpan> lines;
  final CodeType type;
  final bool wrap;
  final int hangs;
  final int from;
  final int? firstNumber;

  /// The numbers' type.
  final TextStyle? numbers;

  /// How wide the numbers stand at the least, and the room after them, in it.
  static const _numbersLeast = 26.0, _numbersAfter = 6.0;

  /// The room [lines] numbered from [first] on in [style] take before them.
  static double _numbersWidth(
    int first,
    int lines,
    TextStyle? style,
    TextScaler scaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: '${first + lines - 1}', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = painter.width + _numbersAfter;
    painter.dispose();
    return math.max(_numbersLeast, width);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = DefaultTextStyle.of(context).style.merge(type.style);
    final before = switch (firstNumber) {
      final first? => _numbersWidth(first, lines.length, numbers, scaler),
      null => 0.0,
    };
    final texts = [for (final line in lines) line.toPlainText()];
    return _Rows(
      texts: texts,
      type: CodeWrap(
        wraps: false,
        width: double.infinity,
        advance: codeAdvanceOf(style, scaler),
        style: style,
        scaler: scaler,
        hangs: hangs,
      ),
      strut: type.strut,
      wrap: wrap,
      before: before,
      builder: (context, shape) => _drawn(context, texts, shape, before),
    );
  }

  /// The lines as [shape] has them: each that goes on, its rows in texts of
  /// their own, and those of one row each in one text for each run of them;
  /// numbered, each by itself, after its number.
  Widget _drawn(
    BuildContext context,
    List<String> texts,
    _Shape shape,
    double before,
  ) {
    final parts = <Widget>[];
    var at = from;
    for (var line = 0; line < texts.length;) {
      final rows = shape.rows[line];
      var end = line + 1;
      if (firstNumber == null && rows.count == 1) {
        while (end < texts.length && shape.rows[end].count == 1) {
          end++;
        }
      }
      final length = texts
          .getRange(line, end)
          .fold(end - line - 1, (sum, text) => sum + text.length);
      parts.add(
        _numbered(
          line,
          before,
          WrittenPart(
            from: at,
            length: length,
            child: rows.count == 1
                ? _text(_joined(line, end))
                : _rowsOf(context, line, texts[line], rows),
          ),
        ),
      );
      at += length + 1;
      line = end;
    }
    // One thing to a screen reader, however many texts its rows take.
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: parts,
      ),
    );
  }

  /// The line at [line], [text], in its [rows], one line to a selection.
  Widget _rowsOf(BuildContext context, int line, String text, CodeRows rows) {
    final drawn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var row = 0; row < rows.count; row++)
          Padding(
            padding: EdgeInsets.only(left: row == 0 ? 0 : rows.hang),
            child: _text(codeSliceOf(lines[line], rows.rangeOf(row, text))),
          ),
      ],
    );
    return SelectionContainer.maybeOf(context) == null
        ? drawn
        : SelectionLines(whole: true, child: drawn);
  }

  /// [child], the line at [line], after its number, where they're numbered.
  Widget _numbered(int line, double before, Widget child) =>
      switch (firstNumber) {
        null => child,
        final first => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectionContainer.disabled(
              child: SizedBox(
                width: before,
                child: Text('${first + line}', style: numbers, softWrap: false),
              ),
            ),
            Flexible(child: child),
          ],
        ),
      };

  /// The lines from [first] up to [end], a line break between them.
  TextSpan _joined(int first, int end) => end - first == 1
      ? lines[first]
      : TextSpan(
          children: [
            for (var at = first; at < end; at++) ...[
              if (at > first) const TextSpan(text: '\n'),
              lines[at],
            ],
          ],
        );

  Widget _text(TextSpan span) => Text.rich(
    TextSpan(style: type.style, children: [span]),
    softWrap: false,
    // A row can end in the space it's cut after, which draws nothing.
    overflow: TextOverflow.visible,
    strutStyle: type.strut,
  );
}

/// How lines stand in their room: each one's rows.
@immutable
class _Shape {
  const _Shape(this.rows);

  final List<CodeRows> rows;

  /// Whether any goes on in rows under itself.
  bool get goesOn => rows.any((rows) => rows.count > 1);

  /// How many rows they take.
  int get count => rows.fold(0, (sum, rows) => sum + rows.count);

  @override
  bool operator ==(Object other) =>
      other is _Shape && listEquals(other.rows, rows);

  @override
  int get hashCode => Object.hashAll(rows);
}

/// Builds lines by their [_Shape] in the room they're laid out in, again only
/// as that changes, as [WidthBuilder] does by the width. It tells how wide and
/// how tall they'd stand without building any: your bubble asks, to be as wide
/// as its longest line.
class _Rows extends AbstractLayoutBuilder<_Shape> {
  const _Rows({
    required this.texts,
    required this.type,
    required this.strut,
    required this.wrap,
    required this.before,
    required this.builder,
  });

  final List<String> texts;
  final CodeWrap type;
  final StrutStyle? strut;
  final bool wrap;
  final double before;

  @override
  final Widget Function(BuildContext context, _Shape shape) builder;

  @override
  RenderAbstractLayoutBuilderMixin<_Shape, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderRows(this);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderRows).takes(this);
}

class _RenderRows extends RenderBuiltAsLaidOut<_Shape> {
  _RenderRows(this._as);

  _Rows _as;

  void takes(_Rows as) {
    final was = _as;
    _as = as;
    if (listEquals(was.texts, as.texts) &&
        was.type == as.type &&
        was.strut == as.strut &&
        was.wrap == as.wrap &&
        was.before == as.before) {
      return;
    }
    _whole = null;
    _at = null;
    _tall = null;
    markNeedsLayout();
  }

  /// The lines each in one row, and how wide the longest is.
  (_Shape, double)? _whole;
  (_Shape, double) get _unwrapped => _whole ??= () {
    final shape = _Shape([
      for (final text in _as.texts) lineRowsOf(text, _as.type),
    ]);
    return (
      shape,
      shape.rows.fold(0.0, (most, rows) => math.max(most, rows.width)),
    );
  }();

  /// How they stood in the room last asked of.
  (double, _Shape)? _at;

  _Shape _shapeIn(double width) {
    if (_at case (final at, final shape) when at == width) return shape;
    final (whole, longest) = _unwrapped;
    final fits = longest + _as.before <= width + precisionErrorTolerance;
    final shape = !_as.wrap || fits ? whole : _wrappedIn(width);
    _at = (width, shape);
    return shape;
  }

  _Shape _wrappedIn(double width) {
    final wrapped = _as.type.wrappedAt(math.max(0, width - _as.before));
    return _Shape([for (final text in _as.texts) lineRowsOf(text, wrapped)]);
  }

  /// How much taller they stand wrapped in a room [width] wide than whole.
  double wrappedBy(double width) =>
      (_wrappedIn(width).count - _as.texts.length) * _rowTall;

  /// How tall a row stands.
  double? _tall;
  double get _rowTall => _tall ??= () {
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: _as.type.style),
      textDirection: TextDirection.ltr,
      textScaler: _as.type.scaler,
      strutStyle: _as.strut,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }();

  @override
  _Shape get layoutInfo => _shapeIn(constraints.maxWidth);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _as.wrap ? _as.before : computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => _unwrapped.$2 + _as.before;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _shapeIn(width).count * _rowTall;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizeIn(
    constraints,
    _shapeIn(constraints.maxWidth),
    Size(
      computeMaxIntrinsicWidth(double.infinity),
      computeMinIntrinsicHeight(constraints.maxWidth),
    ),
  );

  /// Lines that go on fill their room; others are as wide as the longest.
  static Size _sizeIn(BoxConstraints constraints, _Shape shape, Size drawn) =>
      constraints.constrain(
        Size(shape.goesOn ? constraints.maxWidth : drawn.width, drawn.height),
      );

  @override
  void performLayout() {
    runLayoutCallback();
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    size = _sizeIn(constraints, layoutInfo, child.size);
  }
}

/// A block of code, [lines], with Copy inside its top right corner, for them
/// as they were written, and Wrap beside it where one is wider than the block
/// (page 152's `.wtl`), on the block's [ground], so that a line running under
/// them passes under that. They show with the message's own Copy
/// ([CopyShown]), and wherever the block is, while the pointer is on it.
///
/// Its lines wrap, and Wrap, pressed, puts them back whole, and back: for this
/// block alone, and not kept. One drawn with letters ([isDrawnWithLetters])
/// starts whole. Its first line stays where it stands as Wrap turns, up a
/// chat's thread too, whose list keeps what's under it instead; at the thread's
/// foot, the foot stays, as for whatever opens there.
class CodeBlock extends StatefulWidget {
  const CodeBlock({
    super.key,
    required this.lines,
    required this.type,
    required this.ground,
    this.padding = EdgeInsets.zero,
    this.fills = false,
    this.firstNumber,
    this.numbers,
  });

  final List<TextSpan> lines;
  final CodeType type;
  final Color ground;
  final EdgeInsets padding;

  /// Whether it's as wide as its room however short its lines
  /// ([WideBlock.fills]).
  final bool fills;

  /// The number of its first line, and the numbers' type
  /// ([CodeLines.firstNumber]).
  final int? firstNumber;
  final TextStyle? numbers;

  /// How many letters past its line's own indent a row that goes on stands,
  /// so that it never reads as a line of its own.
  static const hangs = 2;

  /// How far its buttons sit inside its corner, and the room their ground
  /// keeps apart (page 152's `.wtl`).
  static const _inset = 3.0, _apart = 1.0, _side = 24.0;

  /// The room its lines keep after them, past its padding, for Copy alone and
  /// for Wrap beside it.
  static const _copyRoom = 26.0, _bothRoom = 44.0;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  /// Whether its lines wrap, once you said; as it starts for null.
  bool? _wraps;

  /// Whether a line of it is wider than it.
  final _wider = ValueNotifier(false);

  /// Whether the pointer is on it.
  var _over = false;

  final _lines = GlobalKey();

  @override
  void dispose() {
    _wider.dispose();
    super.dispose();
  }

  /// Has its lines wrap, or stand whole.
  void _turn({required bool wraps}) {
    final rows = _lines.currentContext?.findRenderObject();
    final width = context.size?.width;
    if (rows is _RenderRows && width != null) {
      // How much taller it stands wrapped: by its rows, and by the room under
      // them in place of its bar's lane.
      final taller =
          rows.wrappedBy(
            width - widget.padding.horizontal - CodeBlock._bothRoom,
          ) +
          widget.padding.bottom -
          WideBlock.lane;
      _keepsTop(wraps ? taller : -taller);
    }
    setState(() => _wraps = wraps);
  }

  /// Keeps its first line where it stands as it grows [by], in a chat's thread
  /// scrolled up: a view scrolled from its foot keeps what's under a piece that
  /// grows, and moves what's over it. Before the frame lays that out, so that
  /// nothing shows out of its place.
  void _keepsTop(double by) {
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (position == null ||
        position.axisDirection != AxisDirection.up ||
        position.isScrollingNotifier.value ||
        atFoot(position)) {
      return;
    }
    position.correctBy(by);
  }

  void _hover(bool over) {
    if (over != _over) setState(() => _over = over);
  }

  @override
  Widget build(BuildContext context) {
    final code = [
      for (final line in widget.lines) line.toPlainText(),
    ].join('\n');
    final wraps = _wraps ?? !isDrawnWithLetters(code);
    final shown = CopyShown.of(context) || _over;
    return MouseRegion(
      onEnter: (_) => _hover(true),
      onExit: (_) => _hover(false),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          WideBlock(
            padding: widget.padding,
            after: CodeBlock._copyRoom,
            afterWide: CodeBlock._bothRoom,
            fills: widget.fills,
            lines: false,
            wider: _wider,
            child: WrittenWords(
              text: code,
              child: CodeLines(
                key: _lines,
                lines: widget.lines,
                type: widget.type,
                wrap: wraps,
                hangs: CodeBlock.hangs,
                firstNumber: widget.firstNumber,
                numbers: widget.numbers,
              ),
            ),
          ),
          // Its ground goes on under Copy's round corners, so that a long line
          // shows nothing of itself between them.
          Positioned(
            top: CodeBlock._inset,
            right:
                CodeBlock._inset +
                CodeBlock._side -
                Radii.control(CodeBlock._side),
            child: ValueListenableBuilder(
              valueListenable: _wider,
              builder: (context, wider, _) => wider
                  ? CopyButton.action(
                      glyph: Glyphs.wrap,
                      label: CodeWrapButton.label,
                      onPressed: () => _turn(wraps: !wraps),
                      pressed: wraps,
                      shown: shown,
                      ground: widget.ground,
                      groundPast:
                          CodeBlock._apart + Radii.control(CodeBlock._side),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          Positioned(
            top: CodeBlock._inset,
            right: 0,
            child: CopyButton(
              text: code,
              label: 'Copy the code',
              shown: shown,
              ground: widget.ground,
              groundPast: CodeBlock._inset,
            ),
          ),
        ],
      ),
    );
  }
}
