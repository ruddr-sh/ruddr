import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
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
///
/// A swap [atOnce] stands the view that comes whole from its first frame,
/// and the one that goes gone with it, as another figure's rows take
/// Providers' place (providers-split/p1 A); the swap's size still glides.
///
/// What's in the view that goes knows it goes ([goingOf]): its ‹ lets go of
/// Android's Back at once, which the view that comes takes (A225).
///
/// A view that comes going forward or back, in a swap that isn't
/// [expand]ed, comes at the top of what scrolls around it, as a panel's or
/// a sheet's scroll, which the views share: the scroll stands at its top
/// from the first frame the swap draws, reduced motion's one frame too, and
/// the view that goes stands where it stood as it fades (A225).
class ViewSwap extends StatefulWidget {
  const ViewSwap({
    super.key,
    required this.rise,
    this.expand = true,
    this.moves,
    this.duration,
    this.atOnce = false,
    required this.child,
  });

  final double rise;
  final bool expand;
  final bool atOnce;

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

  /// Whether [context] is in a view that goes, fading as another comes in
  /// its place, in this swap or one around it.
  static bool goingOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Going>()?.going ?? false;

  @override
  State<ViewSwap> createState() => _ViewSwapState();
}

class _ViewSwapState extends State<ViewSwap> {
  /// How far down what scrolls around the swap stood as the last view
  /// went, which the views that go stay up by as it starts again at its
  /// top.
  var _went = 0.0;

  @override
  void didUpdateWidget(ViewSwap old) {
    super.didUpdateWidget(old);
    if (old.child.key == widget.child.key) return;
    _went = 0;
    if (widget.expand || widget.rise == 0) return;
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (position == null || !position.hasPixels) return;
    // What the scroll was doing for the view that goes, as a fling's coast,
    // stops for the one that comes, once this frame is drawn, where nothing
    // has moved it yet: it would carry on from the top (A225).
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !position.isScrollingNotifier.value) return;
      position.jumpTo(position.pixels);
    });
    final went = position.pixels - position.minScrollExtent;
    if (went <= 0) return;
    _went = went;
    // A correction, as a viewport's own in its layout, made before what
    // scrolls lays out the views and draws them in this frame: a jump would
    // tell its listeners in the middle of a build. What scrolls tells them
    // once laid out, as after a viewport's correction.
    position.correctBy(-went);
  }

  @override
  Widget build(BuildContext context) {
    final ViewSwap(:child, :rise, :expand, :moves, :duration, :atOnce) = widget;
    final swap = AnimatedSwitcher(
      duration: duration ?? Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => expand
          ? Stack(fit: StackFit.expand, children: [...previous, ?current])
          : _Swapping(children: [...previous, ?current]),
      // The view that comes moves too; the one that goes only fades. Each
      // knows whether it goes, and the one that goes stands where it stood,
      // however it moves.
      transitionBuilder: (view, running) {
        final coming = view.key == child.key;
        // At once, the same views moved to their ends, so that neither is
        // built anew as the swap stops running.
        final animation = !atOnce
            ? running
            : coming
            ? kAlwaysCompleteAnimation
            : kAlwaysDismissedAnimation;
        return _View(
          going: !coming,
          child: Transform.translate(
            offset: Offset(0, coming ? 0 : -_went),
            child:
                moves?.call(view, animation, coming: coming) ??
                FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset(0, coming ? rise : 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: view,
                  ),
                ),
          ),
        );
      },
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

/// A view of a [ViewSwap], which tells what's in it whether it [going]s,
/// or the view it's in does.
class _View extends StatelessWidget {
  const _View({required this.going, required this.child});

  final bool going;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _Going(going: going || ViewSwap.goingOf(context), child: child);
}

class _Going extends InheritedWidget {
  const _Going({required this.going, required super.child});

  final bool going;

  @override
  bool updateShouldNotify(_Going oldWidget) => going != oldWidget.going;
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
