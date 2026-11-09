import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// A scroll controller whose mouse wheel glides: each notch scrolls its step
/// with a short ease, as a browser's does, where Flutter moves all of it in
/// one frame (chat.md, *Fixes you asked for*, 2). A notch that comes while
/// the last one glides adds its step to where that one ends. A trackpad's
/// scroll comes as a drag, and follows the fingers as it did.
class WheelGlideController extends ScrollController {
  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _WheelGlidePosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
  }
}

class _WheelGlidePosition extends ScrollPositionWithSingleContext {
  _WheelGlidePosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  @override
  void pointerScroll(double delta) {
    final glide = Motion.of(context.storageContext).short;
    if (delta == 0 || glide == Duration.zero) return super.pointerScroll(delta);
    final from = switch (activity) {
      final _Glide gliding => gliding.to,
      _ => pixels,
    };
    final to = clampDouble(from + delta, minScrollExtent, maxScrollExtent);
    if (to == from) return;
    updateUserScrollDirection(
      delta < 0 ? ScrollDirection.forward : ScrollDirection.reverse,
    );
    beginActivity(
      _Glide(this, from: pixels, to: to, duration: glide, vsync: context.vsync),
    );
  }
}

/// A notch's glide to [to]. Unlike `animateTo`'s, it lets the pointer
/// through, so a click as it glides acts at once (motion.md, *Building it*).
class _Glide extends DrivenScrollActivity {
  _Glide(
    super.delegate, {
    required super.from,
    required this.to,
    required super.duration,
    required super.vsync,
  }) : super(to: to, curve: Motion.curve);

  /// Where the glide ends.
  final double to;

  @override
  bool get shouldIgnorePointer => false;
}
