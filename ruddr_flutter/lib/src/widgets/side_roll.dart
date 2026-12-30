import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/rendering.dart' show RenderShaderMask;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import 'follows_foot.dart' show FootPhysics;
import 'wheel_glide.dart';

/// Whether a row's roll keeps its end once it doesn't fill its room: it
/// always does, as it opens there.
bool _opensAtEnd() => true;

/// A row that can be wider than its room, [child], rolled sideways in it,
/// as the path over the code is (A272; review.md, *Round 5*, *The path*):
/// the mouse's wheel over it rolls it, as a wheel turned sideways and a
/// touchpad's drag do, on a [GlideScrollView], so that its wheel glides as
/// every scroll's does and its start comes within a click. At rest it
/// stands at its end, which stays in sight as what it holds changes, until
/// you roll it away; or, off [opensAtEnd], at its start, as a row of tabs
/// does (scroll.md, *What's wider than its room*). It has no bar: a fade
/// marks each side that's cut ([CutFades]).
///
/// [GlideScrollView] scrolls it; what it adds, the wheel's turn across it,
/// its rest at its end and its fades, are a row's alone: a list's wheel
/// scrolls it along, and a table's leaves the page to scroll.
class SideRoll extends HookWidget {
  const SideRoll({super.key, this.opensAtEnd = true, required this.child});

  /// Whether it stands at its end at rest, as a path does, whose end is the
  /// file you're in; else at its start.
  final bool opensAtEnd;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scroll = useWheelGlideController(opensAtEnd: opensAtEnd);

    // The wheel's turn rolls it sideways, gliding as a notch does, while it
    // has somewhere to roll; a turn sideways, or one Shift turns, is its
    // scroll's own, which hears it first.
    WheelTaker? rolled() {
      if (!scroll.hasClients) return null;
      final position = scroll.position;
      return WheelTaker(
        scroll,
        hears: (notch) =>
            notch.scrollDelta.dy != 0 &&
            notch.scrollDelta.dx == 0 &&
            position.maxScrollExtent > position.minScrollExtent,
        turns: (notch) =>
            clampDouble(
              position.pixels + notch.scrollDelta.dy,
              position.minScrollExtent,
              position.maxScrollExtent,
            ) !=
            position.pixels,
        onTurn: (notch, _) => position.pointerScroll(notch.scrollDelta.dy),
      );
    }

    return ScrollMark(
      taker: rolled,
      child: CutFades(
        child: GlideScrollView(
          scrollDirection: Axis.horizontal,
          controller: scroll,
          // At its end, it stays there as what it holds or its room
          // changes, one too short to roll keeping it as it grows
          // past its room; one rolled away stays where it was rolled.
          physics: opensAtEnd ? const FootPhysics(_opensAtEnd) : null,
          child: child,
        ),
      ),
    );
  }
}

/// [child], a scroll across, fading out toward each side that's cut
/// ([EdgeFades]): as far in as [reach], or as what stands past that side when
/// that's less, so that the fade follows the scroll and never pops in.
class CutFades extends HookWidget {
  const CutFades({
    super.key,
    this.reach = EdgeFades.reach,
    required this.child,
  });

  final double reach;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cut = useState((left: 0.0, right: 0.0));
    final wanted = useRef(cut.value);

    // How far each side's fade reaches as [metrics] stand, out of the frame
    // that laid them out when they come in the middle of one, as a
    // scroll's notification can.
    bool heard(ScrollMetrics metrics, int depth) {
      if (depth != 0 || metrics.axis != Axis.horizontal) return false;
      final laid = metrics.hasContentDimensions;
      final before = laid ? math.min(reach, metrics.extentBefore) : 0.0;
      final after = laid ? math.min(reach, metrics.extentAfter) : 0.0;
      // Its start at the left in a row read from the left, else at its
      // right.
      final now = axisDirectionIsReversed(metrics.axisDirection)
          ? (left: after, right: before)
          : (left: before, right: after);
      wanted.value = now;
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) cut.value = wanted.value;
        });
      } else {
        cut.value = now;
      }
      return false;
    }

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) =>
          heard(notification.metrics, notification.depth),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) =>
            heard(notification.metrics, notification.depth),
        child: EdgeFades(
          left: cut.value.left,
          right: cut.value.right,
          child: child,
        ),
      ),
    );
  }
}

/// [child] fading out toward its left and its right, [left] and [right]
/// in from each: none where 0 (round 5's `.crumbs.mfl` and `.mfr`), and with
/// neither, drawn as it is, with nothing over it to fade.
class EdgeFades extends StatelessWidget {
  const EdgeFades({
    super.key,
    this.left = 0,
    this.right = 0,
    required this.child,
  });

  final double left;
  final double right;
  final Widget child;

  /// How far in a fade reaches from a side that's cut (round 5's 32).
  static const reach = 32.0;

  @override
  Widget build(BuildContext context) => _CutMask(
    cut: left > 0 || right > 0,
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) {
      const clear = Color(0x00000000);
      const whole = Color(0xFF000000);
      final width = bounds.width;
      final cutLeft = left > 0 && width > 0;
      final cutRight = right > 0 && width > 0;
      return LinearGradient(
        colors: [
          cutLeft ? clear : whole,
          whole,
          whole,
          cutRight ? clear : whole,
        ],
        stops: [
          0,
          cutLeft ? math.min(.5, left / width) : 0,
          cutRight ? math.max(.5, 1 - right / width) : 1,
          1,
        ],
      ).createShader(bounds);
    },
    child: child,
  );
}

/// [ShaderMask] while something of its child is [cut], and nothing else: a
/// thread holds a block for each table and each piece of code in it, and few
/// of them are wider than their room.
class _CutMask extends ShaderMask {
  const _CutMask({
    required this.cut,
    required super.shaderCallback,
    required super.blendMode,
    required super.child,
  });

  final bool cut;

  @override
  RenderShaderMask createRenderObject(BuildContext context) => _RenderCutMask(
    cut: cut,
    shaderCallback: shaderCallback,
    blendMode: blendMode,
  );

  @override
  void updateRenderObject(BuildContext context, RenderShaderMask renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderCutMask).cut = cut;
  }
}

class _RenderCutMask extends RenderShaderMask {
  _RenderCutMask({
    required this._cut,
    required super.shaderCallback,
    required super.blendMode,
  });

  bool _cut;
  set cut(bool value) {
    if (value == _cut) return;
    _cut = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _cut && super.alwaysNeedsCompositing;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_cut) return super.paint(context, offset);
    layer = null;
    if (child case final child?) context.paintChild(child, offset);
  }
}
