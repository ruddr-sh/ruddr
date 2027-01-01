import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'whole_pixels.dart' show lineOnWholePixels;

/// The line a row hangs from: down from above it, then along to it, with a
/// rounded corner, as a member's from its chat's in the Overview's tree and in
/// Bring in's list, and an issue's from its pull request's in Code's Work.
/// Where it has a [ratio], on whole pixels of the screen, as [PixelBorder]
/// draws a box's sides and corners. It turns at the foot of its room, or at
/// [turn], from where it goes on down to the foot, to the next one that hangs
/// from the same.
class HangLine extends CustomPainter {
  const HangLine({
    required this.color,
    required this.ratio,
    this.bend = 4,
    this.stroke = 1,
    this.turn,
  });

  final Color color;

  /// The screen's pixels a point, where its line lands on whole pixels of
  /// the screen (lineRatioOf).
  final double? ratio;

  /// How far its elbow bends: a line's curve, no box's corner; 0 for one that
  /// goes straight down, and along to nothing.
  final double bend;

  /// How wide it is.
  final double stroke;

  /// How far down it turns, where it goes on past that; its foot for null.
  final double? turn;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = turn ?? size.height;
    if (ratio case final ratio?) {
      _paintOnPixels(canvas, size, foot, ratio);
      return;
    }
    final half = stroke / 2;
    final path = Path()
      ..moveTo(half, 0)
      ..lineTo(half, foot - bend);
    if (bend > 0) {
      path
        ..arcToPoint(
          Offset(half + bend, foot - half),
          radius: Radius.circular(bend),
          clockwise: false,
        )
        ..lineTo(size.width, foot - half);
    }
    if (turn != null) {
      path
        ..moveTo(half, foot - bend)
        ..lineTo(half, size.height);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  /// Down and along not smoothed, whole pixels of a screen that draws
  /// [ratio] pixels a point thick, so that the rasterizer fills whole pixels
  /// in the line's full colour, and the corner smoothed between them, within
  /// its own square.
  void _paintOnPixels(Canvas canvas, Size size, double foot, double ratio) {
    final thick = lineOnWholePixels(stroke, ratio);
    final sharp = Paint()
      ..color = color
      ..isAntiAlias = false;
    canvas.drawRect(
      Rect.fromLTRB(0, 0, thick, turn == null ? foot - bend : size.height),
      sharp,
    );
    if (bend == 0) return;
    canvas.drawRect(Rect.fromLTRB(bend, foot - thick, size.width, foot), sharp);
    // Where it goes on down, the corner starts beside the line, never over it.
    final corner = Rect.fromLTRB(
      turn == null ? 0 : thick,
      foot - bend,
      bend,
      foot,
    );
    canvas
      ..save()
      ..clipRect(corner, doAntiAlias: false)
      ..drawPath(
        Path()
          ..moveTo(thick / 2, corner.top)
          ..arcToPoint(
            Offset(corner.right, foot - thick / 2),
            radius: Radius.circular(math.max(0, bend - thick / 2)),
            clockwise: false,
          ),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = thick,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(HangLine oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.ratio != ratio ||
      oldDelegate.bend != bend ||
      oldDelegate.stroke != stroke ||
      oldDelegate.turn != turn;
}
