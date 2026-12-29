import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'follows_foot.dart' show footNear;

/// Empty room [extent] tall at a reversed scroll view's foot, its first
/// sliver, for what stands over that foot, as the tab of what's staged does
/// over a chat's thread. As it grows and shrinks, a view at its foot stays
/// there, what it shows gliding with it; one up the thread stays where it
/// is, what's read keeping its place, down to the foot.
///
/// What stands over the foot is [over] tall: more than [extent] where what's
/// under the view keeps the rest of its room, growing and shrinking as much.
/// What's read keeps its place all the same.
class RoomBelow extends LeafRenderObjectWidget {
  const RoomBelow({super.key, required this.extent, required this.over});

  final double extent;
  final double over;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRoomBelow(extent, over);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderRoomBelow)
      ..extent = extent
      ..over = over;
  }
}

class _RenderRoomBelow extends RenderSliver {
  _RenderRoomBelow(this._extent, this._over);

  double _extent;
  set extent(double value) {
    if (value == _extent) return;
    _extent = value;
    markNeedsLayout();
  }

  double _over;
  set over(double value) {
    if (value == _over) return;
    _over = value;
    markNeedsLayout();
  }

  /// How tall what stands over the foot stood as it was last laid out, null
  /// before it was.
  double? _stood;

  @override
  void performLayout() {
    final grew = _over - (_stood ?? _over);
    _stood = _over;
    if (grew != 0 && constraints.scrollOffset > footNear) {
      geometry = SliverGeometry(
        scrollOffsetCorrection: math.max(grew, -constraints.scrollOffset),
      );
      return;
    }
    geometry = SliverGeometry(
      scrollExtent: _extent,
      paintExtent: calculatePaintOffset(constraints, from: 0, to: _extent),
      maxPaintExtent: _extent,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: _extent),
    );
  }
}
