import 'package:flutter/rendering.dart';

/// A row's stretch of a line that runs down through a list's rows, as a
/// timeline's does: History's line through its marks (A154) and Changes'
/// rail through its builds (A194). Each row draws its own stretch, so that a
/// list that builds only what shows still draws the line whole.
///
/// It runs [width] wide about [x], from [top] down the row to [end] down it,
/// or, with no [end], to the row's foot and [past] beyond it, short of it
/// when less than none. A stretch with no length draws nothing.
class LineThrough extends CustomPainter {
  const LineThrough({
    required this.x,
    required this.width,
    required this.color,
    this.top = 0,
    this.end,
    this.past = 0,
  });

  final double x;
  final double width;
  final Color color;
  final double top;
  final double? end;
  final double past;

  @override
  void paint(Canvas canvas, Size size) {
    final bottom = end ?? size.height + past;
    if (bottom <= top) return;
    canvas.drawRect(
      Rect.fromLTRB(x - width / 2, top, x + width / 2, bottom),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(LineThrough old) =>
      old.x != x ||
      old.width != width ||
      old.color != color ||
      old.top != top ||
      old.end != end ||
      old.past != past;
}
