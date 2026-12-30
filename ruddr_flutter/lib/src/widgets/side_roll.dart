import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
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
/// you roll it away. A fade marks each side that's cut ([EdgeFades]), as
/// far in as [EdgeFades.reach], or as what stands past that side when that's
/// less, so that it follows the roll and never pops in.
///
/// [GlideScrollView] scrolls it; what it adds, the wheel's turn across it,
/// its rest at its end and its fades, are a row's alone: a list's wheel
/// scrolls it along, and a table's leaves the page to scroll.
class SideRoll extends HookWidget {
  const SideRoll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scroll = useWheelGlideController(opensAtEnd: true);
    final cut = useState((left: 0.0, right: 0.0));
    final wanted = useRef(cut.value);

    // How far each side's fade reaches as [metrics] stand, out of the frame
    // that laid them out when they come in the middle of one, as a
    // scroll's notification can.
    bool heard(ScrollMetrics metrics, int depth) {
      if (depth != 0 || metrics.axis != Axis.horizontal) return false;
      final laid = metrics.hasContentDimensions;
      final before = laid
          ? math.min(EdgeFades.reach, metrics.extentBefore)
          : 0.0;
      final after = laid ? math.min(EdgeFades.reach, metrics.extentAfter) : 0.0;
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
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) =>
            heard(notification.metrics, notification.depth),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (notification) =>
              heard(notification.metrics, notification.depth),
          child: EdgeFades(
            left: cut.value.left,
            right: cut.value.right,
            child: GlideScrollView(
              scrollDirection: Axis.horizontal,
              controller: scroll,
              // At its end, it stays there as what it holds or its room
              // changes, one too short to roll keeping it as it grows
              // past its room; one rolled away stays where it was rolled.
              physics: const FootPhysics(_opensAtEnd),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] fading out toward its left and its right, [left] and [right]
/// in from each: none where 0 (round 5's `.crumbs.mfl` and `.mfr`).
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
  Widget build(BuildContext context) => ShaderMask(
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
