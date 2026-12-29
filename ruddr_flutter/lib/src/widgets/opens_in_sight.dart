import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// A list that opens on what's in sight (A601): its first frame builds that
/// alone, and what it keeps built past the view's ends, for a scroll to find
/// there, comes in the frame after.
mixin OpensInSight on RenderSliver {
  /// Whether its first frame is drawn.
  var _opened = false;

  /// Whether it opens with what it keeps past the view's ends too.
  bool get opensWhole => false;

  /// Those it's laid out in; as it opens, with no room past the view's ends.
  @override
  SliverConstraints get constraints {
    final constraints = super.constraints;
    if (_opened || opensWhole) return constraints;
    return constraints.copyWith(
      cacheOrigin: 0,
      remainingCacheExtent: constraints.remainingPaintExtent,
    );
  }

  /// Its first frame laid out, it's laid out again once that's drawn.
  void fillAfterOpening() {
    if (_opened || opensWhole) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_opened) return;
      _opened = true;
      if (attached) markNeedsLayout();
    });
  }
}
