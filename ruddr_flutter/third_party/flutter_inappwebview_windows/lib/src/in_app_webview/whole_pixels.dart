import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// Ruddr (L65): where the texture lands on the screen. See FORK.md.

/// [child] painted from the whole pixel of the screen nearest its own top
/// left, a screen of [ratio] pixels a point, so that each of the texture's
/// pixels lands on one of the screen's wherever the view stands.
///
/// Flutter draws the texture by nearest neighbour, at one of its pixels a
/// screen's pixel. From a fraction of a pixel, each screen pixel's centre
/// falls that fraction across one of the texture's; from half a pixel, on
/// the line between two, where rounding picks either, so that the page
/// draws with rows and columns doubled and dropped. Its box stays where it
/// is laid out: only what it paints moves, by less than half a pixel.
class OnWholePixels extends SingleChildRenderObjectWidget {
  const OnWholePixels({super.key, required this.ratio, super.child});

  /// The screen's pixels a point, under no zoom.
  final double ratio;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderOnWholePixels(ratio);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderOnWholePixels renderObject,
  ) {
    renderObject.ratio = ratio;
  }
}

class RenderOnWholePixels extends RenderProxyBox {
  RenderOnWholePixels(this._ratio);

  double _ratio;
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsPaint();
  }

  /// How far [child] is painted from this box's top left, in its points.
  Offset _shift = Offset.zero;

  /// How far this box's top left is from the screen's nearest whole pixel,
  /// back to it, in its own points; none under a turn or an uneven scale,
  /// which no whole pixel squares with.
  Offset _shiftToWholePixels() {
    final transform = getTransformTo(null);
    final scale = transform.entry(0, 0);
    if (scale <= 0 ||
        transform.entry(1, 1) != scale ||
        transform.entry(0, 1) != 0 ||
        transform.entry(1, 0) != 0) {
      return Offset.zero;
    }
    final at = MatrixUtils.transformPoint(transform, Offset.zero) * _ratio;
    final pixels = scale * _ratio;
    return Offset(
      (at.dx.roundToDouble() - at.dx) / pixels,
      (at.dy.roundToDouble() - at.dy) / pixels,
    );
  }

  /// Where it lands is read as it paints: what moves the view in layout
  /// paints it again, as long as no repaint boundary between the two keeps
  /// its layer and moves that alone.
  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    _shift = _shiftToWholePixels();
    context.paintChild(child, offset + _shift);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(_shift.dx, _shift.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _shift,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}
