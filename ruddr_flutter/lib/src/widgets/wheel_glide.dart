import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import 'selection_lines.dart';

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

/// A [WheelGlideController] of the hook's widget's own, disposed with it.
WheelGlideController useWheelGlideController() {
  final scroll = useMemoized(WheelGlideController.new);
  useEffect(() => scroll.dispose, [scroll]);
  return scroll;
}

/// A [SingleChildScrollView] whose wheel glides, as the chat's thread does
/// (L132): on [controller], which should be a [WheelGlideController], or
/// with none on one of its own. Every list, panel and sheet the wheel
/// scrolls scrolls in one. In a selection, what it holds is copied as the
/// thread's is, a line break between its lines ([SelectionLines]; L144).
class GlideScrollView extends HookWidget {
  const GlideScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.padding,
    this.controller,
    this.physics,
    this.child,
  });

  final Axis scrollDirection;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final own = useWheelGlideController();
    final child = this.child;
    return SingleChildScrollView(
      scrollDirection: scrollDirection,
      padding: padding,
      controller: controller ?? own,
      physics: physics,
      child: child != null && SelectionContainer.maybeOf(context) != null
          ? SelectionLines(child: child)
          : child,
    );
  }
}

/// Where a scroll whose wheel glides is: a notch's step glides there with a
/// short ease, or with the system's animations off lands at once, as
/// Flutter's own does.
mixin WheelGlidePosition on ScrollPositionWithSingleContext {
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

class _WheelGlidePosition extends ScrollPositionWithSingleContext
    with WheelGlidePosition {
  _WheelGlidePosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });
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

/// Keeps [child] in sight in the scrolls it is in once [kept] turns on, as
/// the keys move a list's row there (@'s list, New project's folders that
/// complete a path): after that frame, the least scroll that shows it
/// whole, at either end.
class KeptInSight extends StatefulWidget {
  const KeptInSight({super.key, required this.kept, required this.child});

  final bool kept;
  final Widget child;

  @override
  State<KeptInSight> createState() => _KeptInSightState();
}

class _KeptInSightState extends State<KeptInSight> {
  @override
  void didUpdateWidget(KeptInSight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.kept && !oldWidget.kept) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final policy in [
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ]) {
          Scrollable.ensureVisible(context, alignmentPolicy: policy);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
