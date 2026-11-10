import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

import '../theme/palette.dart';

/// One of the shell page's icons: the marks of its `<symbol>`, on the same
/// 16-unit grid.
@immutable
class GlyphData {
  const GlyphData(this.marks);

  final List<GlyphMark> marks;
}

/// One mark of a glyph: a path, a rectangle or a circle, stroked when it has
/// a stroke width and filled otherwise.
@immutable
sealed class GlyphMark {
  const GlyphMark({
    this.stroke,
    this.cap = StrokeCap.butt,
    this.join = StrokeJoin.miter,
    this.ground = false,
    this.accent = false,
  });

  /// The stroke's width, or null to fill.
  final double? stroke;
  final StrokeCap cap;
  final StrokeJoin join;

  /// Whether it is painted in the ground's colour, as the r of the app's mark
  /// is, rather than in the glyph's.
  final bool ground;

  /// Whether it is painted in the accent's colour, as the dot of the app's
  /// mark is: the colour [Glyph.accent] gives, or the ground's.
  final bool accent;

  Path get path;
}

/// An SVG path, from its `d` attribute.
final class PathMark extends GlyphMark {
  const PathMark(
    this.data, {
    super.stroke,
    super.cap,
    super.join,
    super.ground,
  });

  final String data;

  static final _paths = Expando<Path>();

  @override
  Path get path => _paths[this] ??= _parse(data);

  static Path _parse(String data) {
    final builder = _PathBuilder();
    writeSvgPathDataToPath(data, builder);
    return builder.path;
  }
}

/// An SVG `<rect>`, with its corner radius.
final class RectMark extends GlyphMark {
  const RectMark(
    this.x,
    this.y,
    this.width,
    this.height, {
    this.radius = 0,
    super.stroke,
  });

  final double x, y, width, height, radius;

  @override
  Path get path => Path()
    ..addRRect(
      RRect.fromLTRBR(x, y, x + width, y + height, Radius.circular(radius)),
    );
}

/// An SVG `<circle>`.
final class CircleMark extends GlyphMark {
  const CircleMark(
    this.cx,
    this.cy,
    this.r, {
    super.stroke,
    super.ground,
    super.accent,
  });

  final double cx, cy, r;

  @override
  Path get path =>
      Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
}

/// The shell page's icons, as its `<symbol>`s draw them.
abstract final class Glyphs {
  /// The app's mark (`#i-mark`): Ruddr's r in a rounded square, its arm
  /// ending in a dot. The dot takes the colour of the r, and the accent while
  /// something waits on you (brand.md). Drawn for 16 px: the stem stands on
  /// whole pixels.
  static const mark = GlyphData([
    RectMark(1, 1, 14, 14, radius: 4),
    PathMark(
      'M5 12V8.4C5 6.3 6.3 5 8.4 5H9',
      stroke: 2,
      cap: StrokeCap.round,
      ground: true,
    ),
    CircleMark(10.6, 5, 1.85, accent: true),
  ]);

  /// `#i-min`.
  static const minimize = GlyphData([PathMark('M3.5 8h9', stroke: 1.1)]);

  /// `#i-max`.
  static const maximize = GlyphData([
    RectMark(3.5, 3.5, 9, 9, radius: 1.2, stroke: 1.1),
  ]);

  /// Windows' Restore down, which no page draws: two of [maximize]'s
  /// squares, smaller, the one behind showing above and right of the one in
  /// front, the two filling [maximize]'s square.
  static const restore = GlyphData([
    RectMark(3.5, 5.5, 7, 7, radius: 1.2, stroke: 1.1),
    PathMark(
      'M5.5 5.5V4.7A1.2 1.2 0 0 1 6.7 3.5H11.3A1.2 1.2 0 0 1 12.5 4.7'
      'V9.3A1.2 1.2 0 0 1 11.3 10.5H10.5',
      stroke: 1.1,
    ),
  ]);

  /// `#i-close`.
  static const close = GlyphData([PathMark('M4 4l8 8M12 4l-8 8', stroke: 1.1)]);

  /// `#i-plus`: a new chat.
  static const plus = GlyphData([
    PathMark('M8 3.5v9M3.5 8h9', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-send`: Send, a paper plane (the chat page's).
  static const send = GlyphData([
    PathMark(
      'M14.3 1.7L9.7 14.3 7.2 8.8 1.7 6.3zM14.3 1.7L7.2 8.8',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-check`: the choice made.
  static const check = GlyphData([
    PathMark(
      'M3.6 8.4l2.9 2.9 5.9-6.3',
      stroke: 1.8,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-copy`: Copy, a sheet over another.
  static const copy = GlyphData([
    RectMark(5.5, 5.5, 8, 8, radius: 1.6, stroke: 1.35),
    PathMark(
      'M10.5 3.6v-.2a1.4 1.4 0 0 0-1.4-1.4H3.9a1.4 1.4 0 0 0-1.4 1.4v5.2'
      'a1.4 1.4 0 0 0 1.4 1.4h.2',
      stroke: 1.35,
    ),
  ]);

  /// `#i-chevd`: what opens downward.
  static const chevronDown = GlyphData([
    PathMark(
      'M4 6l4 4 4-4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chevdd`: a jump down, as to the thread's latest, where one chevron
  /// would read as a step.
  static const chevronsDown = GlyphData([
    PathMark(
      'M4 3.5l4 4 4-4M4 7.5l4 4 4-4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chevuu`: a jump up, as back to your previous message.
  static const chevronsUp = GlyphData([
    PathMark(
      'M4 8.5l4-4 4 4M4 12.5l4-4 4 4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chevr`: what opens.
  static const chevronRight = GlyphData([
    PathMark(
      'M6 4l4 4-4 4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-in`: a message's way in, from another agent.
  static const messageIn = GlyphData([
    PathMark(
      'M13 8H3.5M7.5 4L3.5 8l4 4',
      stroke: 2.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-out`: a message's way out, to another agent.
  static const messageOut = GlyphData([
    PathMark(
      'M3 8h9.5M8.5 4l4 4-4 4',
      stroke: 2.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-branch`: a branch, as a worktree has one.
  static const branch = GlyphData([
    CircleMark(5, 3.6, 1.6, stroke: 1.3),
    CircleMark(5, 12.4, 1.6, stroke: 1.3),
    CircleMark(11, 5.6, 1.6, stroke: 1.3),
    PathMark('M5 5.2v5.6M11 7.2c0 2.6-6 1.4-6 3.6', stroke: 1.3),
  ]);

  /// `#i-back`: back to where it came from.
  static const back = GlyphData([
    PathMark(
      'M10 3.5L5.5 8l4.5 4.5',
      stroke: 1.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-term`: a terminal.
  static const terminal = GlyphData([
    RectMark(2, 3, 12, 10, radius: 1.6, stroke: 1.3),
    PathMark(
      'M4.8 6.4l2 1.6-2 1.6M8.6 10h2.8',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-compact`: context squeezed toward its middle.
  static const compact = GlyphData([
    PathMark(
      'M8 1.8v4.4M5.6 3.9L8 6.2l2.4-2.3M8 14.2V9.8M5.6 12.1L8 9.8l2.4 2.3M3 8h10',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-pause`: Pause, and a pause's line.
  static const pause = GlyphData([
    PathMark('M5.5 3.5v9M10.5 3.5v9', stroke: 1.8, cap: StrokeCap.round),
  ]);

  /// Resume, and a resume's line: a play triangle, in the line `#i-pause`
  /// and `#i-alert` are drawn in, which the page has no symbol for.
  static const resume = GlyphData([
    PathMark('M5.75 3.5v9l7-4.5z', stroke: 1.6, join: StrokeJoin.round),
  ]);

  /// `#i-alert`.
  static const alert = GlyphData([
    PathMark('M8 2.6l5.8 10.2H2.2z', stroke: 1.4, join: StrokeJoin.round),
    PathMark('M8 6.6v3M8 11.3v.1', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-grid`: a project's Overview.
  static const grid = GlyphData([
    RectMark(2.5, 2.5, 4.4, 4.4, radius: 1.2, stroke: 1.35),
    RectMark(9.1, 2.5, 4.4, 4.4, radius: 1.2, stroke: 1.35),
    RectMark(2.5, 9.1, 4.4, 4.4, radius: 1.2, stroke: 1.35),
    RectMark(9.1, 9.1, 4.4, 4.4, radius: 1.2, stroke: 1.35),
  ]);

  /// `#i-note`.
  static const note = GlyphData([
    PathMark('M4 2.5h5.5L12 5v8.5H4z', stroke: 1.4, join: StrokeJoin.round),
    PathMark('M6 8h4M6 10.5h4', stroke: 1.2, cap: StrokeCap.round),
  ]);

  /// `#i-web`.
  static const web = GlyphData([
    CircleMark(8, 8, 5.8, stroke: 1.4),
    PathMark(
      'M2.4 8h11.2M8 2.2c-2.2 2.4-2.2 9.2 0 11.6M8 2.2c2.2 2.4 2.2 9.2 0 11.6',
      stroke: 1.2,
    ),
  ]);

  /// `#i-x`: closes a panel.
  static const x = GlyphData([
    PathMark('M4.5 4.5l7 7M11.5 4.5l-7 7', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-expand`: gives a panel the whole window.
  static const expand = GlyphData([
    PathMark(
      'M9.6 2.8h3.6v3.6M13.2 2.8L9.4 6.6M6.4 13.2H2.8V9.6M2.8 13.2l3.8-3.8',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-collapse`: docks a panel given the whole window again.
  static const collapse = GlyphData([
    PathMark(
      'M13.2 2.8L9.6 6.4M9.6 3.4v3h3M2.8 13.2l3.6-3.6M6.4 12.6v-3h-3',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-start`: what an agent goes on with.
  static const start = GlyphData([
    PathMark('M5.2 3.6l6.6 4.4-6.6 4.4z', stroke: 1.4, join: StrokeJoin.round),
  ]);

  /// `#i-sun`: the light theme.
  static const sun = GlyphData([
    CircleMark(8, 8, 2.7, stroke: 1.4),
    PathMark(
      'M8 1.8v1.5M8 12.7v1.5M1.8 8h1.5M12.7 8h1.5M3.6 3.6l1.1 1.1'
      'M11.3 11.3l1.1 1.1M12.4 3.6l-1.1 1.1M4.7 11.3l-1.1 1.1',
      stroke: 1.4,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-moon`: the dark theme.
  static const moon = GlyphData([
    PathMark(
      'M13 9.7A5.3 5.3 0 0 1 6.3 3a5.3 5.3 0 1 0 6.7 6.7z',
      stroke: 1.4,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-code`: a reference to a file's lines.
  static const code = GlyphData([
    PathMark(
      'M5.6 4.4L2 8l3.6 3.6M10.4 4.4L14 8l-3.6 3.6',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-commit`: a commit.
  static const commit = GlyphData([
    CircleMark(8, 8, 2.5, stroke: 1.4),
    PathMark('M1.6 8h3.9M10.5 8h3.9', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// `#i-msg`: words of yours on their way, as a note's line in a chat.
  static const message = GlyphData([
    PathMark(
      'M2.5 8h9M8.2 4.6L11.6 8l-3.4 3.4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-hist`: a version, as a patch made one.
  static const history = GlyphData([
    PathMark(
      'M3.1 8.2a4.9 4.9 0 1 0 1.5-3.7M3 2.6v2.8h2.8',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
    PathMark(
      'M8 5.3v2.9l2 1.3',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-pin`: what a note is pinned to.
  static const pin = GlyphData([
    PathMark(
      'M5.8 2.4h4.4l-.7 4.1 2.3 2.4H4.2l2.3-2.4zM8 8.9v4.7',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-user`: you, as your notes in a decision's thread are led.
  static const user = GlyphData([
    CircleMark(8, 5.6, 2.8),
    PathMark('M2.8 14a5.2 5.2 0 0 1 10.4 0z'),
  ]);
}

/// Draws [data] at [size], in [color] or, as CSS's `currentColor`, in the
/// colour of the text around it.
class Glyph extends StatelessWidget {
  const Glyph(
    this.data, {
    super.key,
    this.size = 16,
    this.color,
    this.ground,
    this.accent,
  });

  final GlyphData data;
  final double size;
  final Color? color;

  /// The colour of the marks painted in the ground's colour.
  final Color? ground;

  /// The colour of the marks painted in the accent's colour, or the ground's
  /// when none is given.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ??
        DefaultTextStyle.of(context).style.color ??
        Palette.of(context).ink;
    final ground = this.ground ?? color;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _GlyphPainter(data, color, ground, accent ?? ground),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.data, this.color, this.ground, this.accent);

  final GlyphData data;
  final Color color;
  final Color ground;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16);
    for (final mark in data.marks) {
      final stroke = mark.stroke;
      final paint = Paint()
        ..color = switch (mark) {
          GlyphMark(accent: true) => accent,
          GlyphMark(ground: true) => ground,
          _ => color,
        }
        ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = stroke ?? 0
        ..strokeCap = mark.cap
        ..strokeJoin = mark.join;
      canvas.drawPath(mark.path, paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.data != data ||
      old.color != color ||
      old.ground != ground ||
      old.accent != accent;
}

class _PathBuilder implements PathProxy {
  final path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}
