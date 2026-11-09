import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [offset] on the nearest whole pixel of a screen that draws [ratio] pixels
/// a point.
///
/// A box centred by halving the room around it lands on half a pixel at
/// every other width, where its type and lines draw softer than the
/// system's: at one pixel a point, as the desktop draws, Flutter's text has
/// no hinting to make up for it (chat.md, *Fixes you asked for*, 3).
double onWholePixels(double offset, double ratio) =>
    (offset * ratio).roundToDouble() / ratio;

/// [Align], with what it holds on [onWholePixels] of its own box, so that a
/// box it centres starts on a whole pixel wherever it does.
class WholePixelAlign extends Align {
  const WholePixelAlign({
    super.key,
    super.alignment,
    super.widthFactor,
    super.heightFactor,
    super.child,
  });

  @override
  RenderPositionedBox createRenderObject(BuildContext context) =>
      _RenderWholePixelAlign(
        alignment: alignment,
        widthFactor: widthFactor,
        heightFactor: heightFactor,
        textDirection: Directionality.maybeOf(context),
        ratio: MediaQuery.devicePixelRatioOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPositionedBox renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderWholePixelAlign).ratio =
        MediaQuery.devicePixelRatioOf(context);
  }
}

class _RenderWholePixelAlign extends RenderPositionedBox {
  _RenderWholePixelAlign({
    super.alignment,
    super.widthFactor,
    super.heightFactor,
    super.textDirection,
    required this._ratio,
  });

  double _ratio;

  /// The screen's pixels a point.
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsLayout();
  }

  @override
  void alignChild() {
    super.alignChild();
    final placed = child!.parentData! as BoxParentData;
    placed.offset = Offset(
      onWholePixels(placed.offset.dx, _ratio),
      onWholePixels(placed.offset.dy, _ratio),
    );
  }
}

/// What it holds, widened to the next whole pixel of the screen within the
/// room it has, so that a box as wide as what it holds, started on a whole
/// pixel, ends on one too, as a browser snaps a box's edges: an edge between
/// two pixels draws across both, paler.
class WholePixelWidth extends SingleChildRenderObjectWidget {
  const WholePixelWidth({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWholePixelWidth(ratio: MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) {
    (renderObject as _RenderWholePixelWidth).ratio =
        MediaQuery.devicePixelRatioOf(context);
  }
}

class _RenderWholePixelWidth extends RenderProxyBox {
  _RenderWholePixelWidth({required this._ratio});

  double _ratio;

  /// The screen's pixels a point.
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsLayout();
  }

  /// [width] out to the next whole pixel, within [constraints].
  double _whole(double width, BoxConstraints constraints) =>
      math.min(constraints.maxWidth, (width * _ratio).ceilToDouble() / _ratio);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final width = _whole(child.getDryLayout(constraints).width, constraints);
    return child.getDryLayout(constraints.tighten(width: width));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    final width = _whole(child.size.width, constraints);
    if (width != child.size.width) {
      child.layout(constraints.tighten(width: width), parentUsesSize: true);
    }
    size = child.size;
  }
}
