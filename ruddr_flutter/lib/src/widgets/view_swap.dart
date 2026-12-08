import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'glide_size.dart';

/// Another view in the place of the last (motion.md, *Another view fades
/// in*): the view that comes fades in as it moves [rise] of its height, up
/// from below for a positive one, going forward, and down from above for a
/// negative one, going back; the one that goes only fades. Each keeps its
/// shape, so neither is built anew as the other comes, and each needs a key
/// of its own.
///
/// [expand]ed, both fill the room it's given. Else it takes the size of the
/// view that comes, gliding there from the last one's, and the one that
/// goes is cut to it as it fades; each is laid out in the room it's given,
/// so that a view whose list scrolls in what's left of it, as Machine's
/// does, scrolls there as it goes too (L211).
///
/// A view that [moves] gives its own way of coming or going, in place of
/// the fade and [rise], as a view's face leaves ahead of what it read
/// (loading.md), over [duration] when given, else Motion's medium.
class ViewSwap extends StatelessWidget {
  const ViewSwap({
    super.key,
    required this.rise,
    this.expand = true,
    this.moves,
    this.duration,
    required this.child,
  });

  final double rise;
  final bool expand;

  /// How [view] moves as it comes, [coming], or goes, as [animation] runs
  /// from 0 to 1 as it comes and back as it goes; null for the fade.
  final Widget? Function(
    Widget view,
    Animation<double> animation, {
    required bool coming,
  })?
  moves;

  final Duration? duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final swap = AnimatedSwitcher(
      duration: duration ?? Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => expand
          ? Stack(fit: StackFit.expand, children: [...previous, ?current])
          : _Swapping(children: [...previous, ?current]),
      // The view that comes moves too; the one that goes only fades.
      transitionBuilder: (view, animation) =>
          moves?.call(view, animation, coming: view.key == child.key) ??
          FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: Offset(0, view.key == child.key ? rise : 0),
                end: Offset.zero,
              ).animate(animation),
              child: view,
            ),
          ),
      child: child,
    );
    return expand
        ? swap
        // Only a swap glides its size: what the view does inside it, such
        // as a fold opening, moves as its own motion says.
        : GlideSize(
            alignment: Alignment.topCenter,
            glidesOn: child.key,
            child: swap,
          );
  }
}

/// The views of a [ViewSwap] that isn't expanded, the one that comes last:
/// it takes the size of that one, each laid out in the room it's given, the
/// ones that go as wide as it, and cuts what goes past it.
class _Swapping extends MultiChildRenderObjectWidget {
  const _Swapping({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSwapping();
}

class _SwappingData extends ContainerBoxParentData<RenderBox> {}

class _RenderSwapping extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SwappingData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SwappingData> {
  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SwappingData) child.parentData = _SwappingData();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => switch (lastChild) {
    final coming? => constraints.constrain(
      coming.getDryLayout(constraints.loosen()),
    ),
    null => constraints.smallest,
  };

  @override
  void performLayout() {
    final coming = lastChild;
    if (coming == null) {
      size = constraints.smallest;
      return;
    }
    coming.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(coming.size);
    final going = BoxConstraints(
      minWidth: size.width,
      maxWidth: size.width,
      maxHeight: constraints.maxHeight,
    );
    for (var view = firstChild; view != coming; view = childAfter(view)) {
      view!.layout(going);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      defaultPaint,
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
