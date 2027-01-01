import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A dashed line across the middle of its box, as a browser draws a dashed
/// border [width] thick (`border-top: 1px dashed`, Pair a phone's Public
/// line): as thick as the whole pixels of the screen it covers, one at least,
/// with dashes at both ends and the gaps between them evened out.
class DashedLine extends CustomPainter {
  DashedLine({required this.color, required this.ratio, required this.width});

  final Color color;

  /// The screen's pixels a point.
  final double ratio;

  /// How thick a browser's border it draws, in points.
  final double width;

  static const _dash = 3.0;
  static const _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    final thick = math.max(1, (width * ratio).floorToDouble()) / ratio;
    final top = (size.height - thick) / 2;
    final dashes = math.max(1, ((size.width + _gap) / (_dash + _gap)).round());
    final gap = dashes == 1
        ? 0.0
        : math.max(0.0, (size.width - dashes * _dash) / (dashes - 1));
    // Not smoothed, so the rasterizer fills whole pixels of the screen in the
    // line's full colour wherever it sits, as a browser snaps a border. Its
    // place moves with a scroll and the heights above it, so snapping within
    // it can't reach that: a smoothed line between two rows of pixels draws
    // across both, paler.
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var i = 0; i < dashes; i++) {
      final left = i * (_dash + gap);
      if (left >= size.width) break;
      canvas.drawRect(
        Rect.fromLTWH(left, top, math.min(_dash, size.width - left), thick),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(DashedLine oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.ratio != ratio ||
      oldDelegate.width != width;
}
