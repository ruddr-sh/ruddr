import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Empty room at the far end of a scroll view, after the slivers before it,
/// that makes what it scrolls at least [extent] longer than its window: a
/// thread with history older than what it draws scrolls up whatever it
/// holds, and its scrollbar shows there's more (L104). It takes none once
/// what's before it is that long.
class RoomAbove extends LeafRenderObjectWidget {
  const RoomAbove({super.key, required this.extent});

  /// How much longer than its window the scroll view is at the least.
  final double extent;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRoomAbove(extent);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderRoomAbove).extent = extent;
  }
}

class _RenderRoomAbove extends RenderSliver {
  _RenderRoomAbove(this._extent);

  double _extent;
  set extent(double value) {
    if (value == _extent) return;
    _extent = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final extent = math.max(
      0.0,
      constraints.viewportMainAxisExtent +
          _extent -
          constraints.precedingScrollExtent,
    );
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: calculatePaintOffset(constraints, from: 0, to: extent),
      maxPaintExtent: extent,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: extent),
    );
  }
}
