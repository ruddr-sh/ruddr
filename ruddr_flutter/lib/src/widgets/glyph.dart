import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

import '../theme/palette.dart';
import 'whole_pixels.dart';

/// One of the shell page's icons: the marks of its `<symbol>`, on the same
/// 16-unit grid.
@immutable
class GlyphData {
  const GlyphData(this.marks, {this.onPixels = false});

  final List<GlyphMark> marks;

  /// Whether it draws on whole pixels of the screen, at any scale, as
  /// Windows draws its caption buttons' glyphs, rather than where its marks
  /// fall: its corner on one, each stroke along a row or a column of them on
  /// the whole pixels nearest it, as thick as the whole pixels it covers, one
  /// at least, a line's ends out to the pixels they reach into, and what lies
  /// between moved with them.
  final bool onPixels;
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
  static final _routes = Expando<List<_Step>>();

  @override
  Path get path => _paths[this] ??= _pathOf(_steps, (point) => point);

  /// Its path's steps, to points in the glyph's own units.
  List<_Step> get _steps => _routes[this] ??= _parse(data);

  static List<_Step> _parse(String data) {
    final steps = _Steps();
    writeSvgPathDataToPath(data, steps);
    return steps.steps;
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

  /// `#i-min`, on the screen's pixels: one row of them at 100%, as Windows'
  /// own.
  static const minimize = GlyphData([
    PathMark('M3.5 8h9', stroke: 1.1),
  ], onPixels: true);

  /// `#i-max`, on the screen's pixels: its square on whole rows and columns
  /// of them, one pixel thick at 100%, as Windows' own.
  static const maximize = GlyphData([
    RectMark(3.5, 3.5, 9, 9, radius: 1.2, stroke: 1.1),
  ], onPixels: true);

  /// Windows' Restore down, which no page draws: two of [maximize]'s
  /// squares, smaller, the one behind showing above and right of the one in
  /// front, the two filling [maximize]'s square, on the screen's pixels as
  /// [maximize] is.
  static const restore = GlyphData([
    RectMark(3.5, 5.5, 7, 7, radius: 1.2, stroke: 1.1),
    PathMark(
      'M5.5 5.5V4.7A1.2 1.2 0 0 1 6.7 3.5H11.3A1.2 1.2 0 0 1 12.5 4.7'
      'V9.3A1.2 1.2 0 0 1 11.3 10.5H10.5',
      stroke: 1.1,
    ),
  ], onPixels: true);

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

  /// Delete, a can under its lid. No page draws one, so it is drawn as the
  /// set's are, on their grid, for a note's Delete (shell.md, *An item's
  /// actions are icons*).
  static const trash = GlyphData([
    PathMark('M2.6 4.4h10.8', stroke: 1.4, cap: StrokeCap.round),
    PathMark(
      'M6.2 4.4V3c0-.44.36-.8.8-.8h2c.44 0 .8.36.8.8v1.4'
      'M4.1 4.4l.7 8.5c.05.62.57 1.1 1.2 1.1h4c.63 0 1.15-.48 1.2-1.1l.7-8.5',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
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

  /// `#i-decide`: a project's Decisions.
  static const decide = GlyphData([
    PathMark(
      'M8 2.3L13.7 8 8 13.7 2.3 8z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    CircleMark(8, 8, 1.3),
  ]);

  /// `#i-search`: Find.
  static const search = GlyphData([
    CircleMark(7, 7, 4.2, stroke: 1.5),
    PathMark('M10.2 10.2l3.3 3.3', stroke: 1.5, cap: StrokeCap.round),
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

  /// `#i-state`: where things stand, a list of three lines (the quiet
  /// page).
  static const state = GlyphData([
    CircleMark(3, 4.5, 1.2),
    CircleMark(3, 8, 1.2),
    CircleMark(3, 11.5, 1.2),
    PathMark('M6 4.5h7.5M6 8h7.5M6 11.5h5', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// `#i-user`: you, as your notes in a decision's thread are led.
  static const user = GlyphData([
    CircleMark(8, 5.6, 2.8),
    PathMark('M2.8 14a5.2 5.2 0 0 1 10.4 0z'),
  ]);

  /// `#i-cpu`: the machine's CPU, a chip and its pins.
  static const cpu = GlyphData([
    RectMark(4, 4, 8, 8, radius: 1.6, stroke: 1.35),
    RectMark(6.6, 6.6, 2.8, 2.8, radius: .5),
    PathMark(
      'M6.4 1.8V4M9.6 1.8V4M6.4 12v2.2M9.6 12v2.2M1.8 6.4H4M1.8 9.6H4'
      'M12 6.4h2.2M12 9.6h2.2',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-ram`: the machine's RAM, a memory stick.
  static const ram = GlyphData([
    RectMark(1.8, 4.4, 12.4, 6.6, radius: 1.2, stroke: 1.35),
    PathMark(
      'M4.6 6.8v2M7 6.8v2M9.4 6.8v2M11.6 6.8v2M4.2 11v1.8M8 11v1.8'
      'M11.8 11v1.8',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-disk`: the machine's disk, a drive and its light.
  static const disk = GlyphData([
    RectMark(1.8, 3.6, 12.4, 8.8, radius: 2, stroke: 1.35),
    PathMark('M1.8 8.8h12.4', stroke: 1.3),
    CircleMark(11.4, 10.6, .9),
  ]);

  /// `#i-claude`: Claude's mark, as the status bar leads its remaining.
  static const claude = GlyphData([
    PathMark(
      'M8 1.6v4M8 10.4v4M1.6 8h4M10.4 8h4M3.5 3.5l2.8 2.8M9.7 9.7l2.8 2.8'
      'M12.5 3.5L9.7 6.3M6.3 9.7l-2.8 2.8',
      stroke: 1.7,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-codex`: Codex's mark, as the status bar leads its remaining.
  static const codex = GlyphData([
    PathMark(
      'M8 1.9l5.3 3.05v6.1L8 14.1l-5.3-3.05v-6.1z',
      stroke: 1.4,
      join: StrokeJoin.round,
    ),
    CircleMark(8, 8, 1.6),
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
    if (!data.onPixels) {
      return SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _GlyphPainter(data, color, ground, accent ?? ground),
        ),
      );
    }
    final screen = View.of(context).devicePixelRatio;
    return SizedBox.square(
      dimension: size,
      child: _OnScreenPixels(
        screenRatio: screen,
        child: CustomPaint(
          painter: _GlyphPainter(
            data,
            color,
            ground,
            accent ?? ground,
            pixels: MediaQuery.maybeDevicePixelRatioOf(context) ?? screen,
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.data, this.color, this.ground, this.accent, {this.pixels});

  final GlyphData data;
  final Color color;
  final Color ground;
  final Color accent;

  /// The screen's pixels a point, where it draws on them, or null.
  final double? pixels;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 16;
    final onPixels = switch (pixels) {
      final pixels? => _OnPixels(data, pixels * unit),
      null => null,
    };
    canvas.scale(unit);
    for (final mark in data.marks) {
      final stroke = mark.stroke;
      final paint = Paint()
        ..color = switch (mark) {
          GlyphMark(accent: true) => accent,
          GlyphMark(ground: true) => ground,
          _ => color,
        }
        ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = onPixels?.strokeOf(mark) ?? stroke ?? 0
        ..strokeCap = mark.cap
        ..strokeJoin = mark.join;
      canvas.drawPath(onPixels?.pathOf(mark) ?? mark.path, paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.data != data ||
      old.color != color ||
      old.ground != ground ||
      old.accent != accent ||
      old.pixels != pixels;
}

/// Where the marks of a glyph drawn on the screen's pixels
/// ([GlyphData.onPixels]) land, on a screen of [ratio] pixels a unit, from a
/// corner on one of them.
class _OnPixels {
  _OnPixels(GlyphData data, this.ratio) : _x = _Axis(ratio), _y = _Axis(ratio) {
    for (final mark in data.marks) {
      final pixels = _pixelsOf(mark);
      if (pixels == null) continue;
      switch (mark) {
        case RectMark(:final x, :final y, :final width, :final height):
          _x
            ..stroke(x, pixels)
            ..stroke(x + width, pixels);
          _y
            ..stroke(y, pixels)
            ..stroke(y + height, pixels);
        case PathMark():
          _lines(mark._steps, pixels);
        case CircleMark():
          break;
      }
    }
  }

  /// The screen's pixels a unit.
  final double ratio;

  /// Where the glyph's columns and its rows land.
  final _Axis _x, _y;

  /// [mark]'s stroke's width: as thick as the whole pixels it covers, one at
  /// least. Null for a fill.
  double? strokeOf(GlyphMark mark) => switch (_pixelsOf(mark)) {
    final pixels? => pixels / ratio,
    null => null,
  };

  /// [mark]'s path, on the screen's pixels.
  Path pathOf(GlyphMark mark) => switch (mark) {
    RectMark(:final x, :final y, :final width, :final height, :final radius) =>
      Path()..addRRect(
        RRect.fromLTRBR(
          _x(x),
          _y(y),
          _x(x + width),
          _y(y + height),
          Radius.circular(radius),
        ),
      ),
    PathMark() => _pathOf(
      mark._steps,
      (point) => Offset(_x(point.dx), _y(point.dy)),
    ),
    CircleMark(:final cx, :final cy, :final r) =>
      Path()
        ..addOval(Rect.fromCircle(center: Offset(_x(cx), _y(cy)), radius: r)),
  };

  /// How many of the screen's pixels [mark]'s stroke covers, one at least.
  int? _pixelsOf(GlyphMark mark) => switch (mark.stroke) {
    final stroke? => math.max(1, _Axis.floor(stroke * ratio).toInt()),
    null => null,
  };

  /// Each straight line of [steps] along a row or a column, [pixels] thick,
  /// on whole pixels, and each end of an open run of them out to the pixels
  /// it reaches into.
  void _lines(List<_Step> steps, int pixels) {
    var at = Offset.zero, start = Offset.zero;
    // An open run's first and last steps, from where they start to where
    // they stop, if straight.
    (Offset, Offset)? first, last;
    var opened = false;
    void ends() {
      if (first case (final from, final to)) _end(from, to);
      if (last case (final from, final to)) _end(to, from);
      first = last = null;
      opened = false;
    }

    for (final (go, points) in steps) {
      switch (go) {
        case _Go.move:
          ends();
          at = start = points.last;
        case _Go.line:
          final to = points.last;
          if (_same(to.dx, at.dx)) _x.stroke(to.dx, pixels);
          if (_same(to.dy, at.dy)) _y.stroke(to.dy, pixels);
          if (!opened) first = (at, to);
          last = (at, to);
          opened = true;
          at = to;
        case _Go.curve:
          if (!opened) first = null;
          last = null;
          opened = true;
          at = points.last;
        case _Go.close:
          // A closed run has no ends.
          first = last = null;
          opened = false;
          at = start;
      }
    }
    ends();
  }

  /// The end at [tip] of a straight line that runs to [toward], out to the
  /// pixel it reaches into, if it runs along a row or a column.
  void _end(Offset tip, Offset toward) {
    if (_same(tip.dy, toward.dy) && !_same(tip.dx, toward.dx)) {
      _x.end(tip.dx, upper: tip.dx > toward.dx);
    } else if (_same(tip.dx, toward.dx) && !_same(tip.dy, toward.dy)) {
      _y.end(tip.dy, upper: tip.dy > toward.dy);
    }
  }

  /// Whether [a] and [b] are one place, as an SVG arc, worked out in single
  /// precision, ends a hair from where it was drawn to.
  static bool _same(double a, double b) => (a - b).abs() < 1e-4;
}

/// Where a glyph's marks land along one axis of the screen's pixels: each
/// stroke across it on the whole pixels nearest it, each end of a line out
/// to the pixel it reaches into, and what lies between them moved in
/// proportion.
class _Axis {
  _Axis(this.ratio);

  /// The screen's pixels a unit.
  final double ratio;

  /// Where each stroke's middle lands, by where it was drawn.
  final _strokes = <double, double>{};

  /// Where each line's end lands, by where it was drawn.
  final _ends = <double, double>{};

  /// Where each drawn place lands, in order: a stroke's middle where it is
  /// also a line's end.
  late final _landings = [
    for (final MapEntry(:key, :value) in {..._ends, ..._strokes}.entries)
      (key, value),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  /// A stroke [pixels] thick, its middle at [at], on the whole pixels
  /// nearest it.
  void stroke(double at, int pixels) => _strokes.putIfAbsent(
    at,
    () => (round(at * ratio - pixels / 2) + pixels / 2) / ratio,
  );

  /// A line's end at [at], out to the pixel it reaches into: the line runs
  /// below it when [upper].
  void end(double at, {required bool upper}) => _ends.putIfAbsent(
    at,
    () => (upper ? ceil(at * ratio) : floor(at * ratio)) / ratio,
  );

  /// Where [at] lands.
  double call(double at) {
    if (_landings.isEmpty) return at;
    var (from, to) = _landings.first;
    if (at <= from) return at + to - from;
    for (final (nextFrom, nextTo) in _landings.skip(1)) {
      if (at <= nextFrom) {
        return to + (at - from) * (nextTo - to) / (nextFrom - from);
      }
      (from, to) = (nextFrom, nextTo);
    }
    return at + to - from;
  }

  /// How far from a whole pixel a place still counts as on it, as the
  /// desktop's zoom and its undoing leave the screen's pixels a point a hair
  /// off a whole number.
  static const _hair = 1e-6;

  /// [pixels] to the nearest whole pixel, a half up.
  static double round(double pixels) => (pixels + .5 + _hair).floorToDouble();

  static double floor(double pixels) => (pixels + _hair).floorToDouble();

  static double ceil(double pixels) => (pixels - _hair).ceilToDouble();
}

/// What it holds, moved to the nearest whole pixel of a screen that draws
/// [screenRatio] pixels a point of the window, from where it stands, as it
/// paints.
class _OnScreenPixels extends SingleChildRenderObjectWidget {
  const _OnScreenPixels({required this.screenRatio, super.child});

  final double screenRatio;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOnScreenPixels(screenRatio);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOnScreenPixels renderObject,
  ) {
    renderObject.screenRatio = screenRatio;
  }
}

class _RenderOnScreenPixels extends RenderProxyBox {
  _RenderOnScreenPixels(this._screenRatio);

  double _screenRatio;
  set screenRatio(double value) {
    if (value == _screenRatio) return;
    _screenRatio = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child case final child?) {
      context.paintChild(
        child,
        offset + onScreenPixels(this, Offset.zero, _screenRatio),
      );
    }
  }
}

/// How a path goes on: to a point, along a line or a curve to its last
/// point, or back to where it started.
enum _Go { move, line, curve, close }

/// One step of a path, to points in the glyph's own units.
typedef _Step = (_Go, List<Offset>);

/// [steps] as a path, each point of them where [place] puts it.
Path _pathOf(List<_Step> steps, Offset Function(Offset point) place) {
  final path = Path();
  for (final (go, points) in steps) {
    final placed = [for (final point in points) place(point)];
    switch (go) {
      case _Go.move:
        path.moveTo(placed[0].dx, placed[0].dy);
      case _Go.line:
        path.lineTo(placed[0].dx, placed[0].dy);
      case _Go.curve:
        path.cubicTo(
          placed[0].dx,
          placed[0].dy,
          placed[1].dx,
          placed[1].dy,
          placed[2].dx,
          placed[2].dy,
        );
      case _Go.close:
        path.close();
    }
  }
  return path;
}

/// A path's steps, as an SVG path's data reads.
class _Steps implements PathProxy {
  final steps = <_Step>[];

  @override
  void moveTo(double x, double y) => steps.add((_Go.move, [Offset(x, y)]));

  @override
  void lineTo(double x, double y) => steps.add((_Go.line, [Offset(x, y)]));

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => steps.add((_Go.curve, [Offset(x1, y1), Offset(x2, y2), Offset(x3, y3)]));

  @override
  void close() => steps.add((_Go.close, const []));
}
