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
  });

  /// The stroke's width, or null to fill.
  final double? stroke;
  final StrokeCap cap;
  final StrokeJoin join;

  /// Whether it is painted in the ground's colour, as the dots of the app's
  /// mark are, rather than in the glyph's.
  final bool ground;

  Path get path;
}

/// An SVG path, from its `d` attribute.
final class PathMark extends GlyphMark {
  const PathMark(this.data, {super.stroke, super.cap, super.join});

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
  const CircleMark(this.cx, this.cy, this.r, {super.stroke, super.ground});

  final double cx, cy, r;

  @override
  Path get path =>
      Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
}

/// The shell page's icons, as its `<symbol>`s draw them.
abstract final class Glyphs {
  /// The app's mark (`#i-mark`): three dots in a rounded square.
  static const mark = GlyphData([
    RectMark(1, 1, 14, 14, radius: 4),
    CircleMark(5.3, 10.3, 1.7, ground: true),
    CircleMark(10.7, 10.3, 1.7, ground: true),
    CircleMark(8, 5.5, 1.7, ground: true),
  ]);

  /// `#i-min`.
  static const minimize = GlyphData([PathMark('M3.5 8h9', stroke: 1.1)]);

  /// `#i-max`.
  static const maximize = GlyphData([
    RectMark(3.5, 3.5, 9, 9, radius: 1.2, stroke: 1.1),
  ]);

  /// `#i-close`.
  static const close = GlyphData([PathMark('M4 4l8 8M12 4l-8 8', stroke: 1.1)]);
}

/// Draws [data] at [size], in [color] or, as CSS's `currentColor`, in the
/// colour of the text around it.
class Glyph extends StatelessWidget {
  const Glyph(this.data, {super.key, this.size = 16, this.color, this.ground});

  final GlyphData data;
  final double size;
  final Color? color;

  /// The colour of the marks painted in the ground's colour.
  final Color? ground;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ??
        DefaultTextStyle.of(context).style.color ??
        Palette.of(context).ink;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GlyphPainter(data, color, ground ?? color)),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.data, this.color, this.ground);

  final GlyphData data;
  final Color color;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16);
    for (final mark in data.marks) {
      final stroke = mark.stroke;
      final paint = Paint()
        ..color = mark.ground ? ground : color
        ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = stroke ?? 0
        ..strokeCap = mark.cap
        ..strokeJoin = mark.join;
      canvas.drawPath(mark.path, paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.data != data || old.color != color || old.ground != ground;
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
