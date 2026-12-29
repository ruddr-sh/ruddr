import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'cross_fade.dart';
import 'glide_size.dart';
import 'pointer_gate.dart';

/// Another view in the place of the last (motion.md, *Another view fades
/// in*): the view that comes fades in as it moves [rise] of its height, up
/// from below for a positive one, going forward, and down from above for a
/// negative one, going back; the one that goes only fades. Each keeps its
/// shape, so neither is built anew as the other comes, and each needs a key
/// of its own.
///
/// [expand]ed, both fill the room it's given. Else it takes the size of the
/// view that comes, gliding there from the last one's, and the one that
/// goes is cut to that room as it glides, so that it shows for as long as
/// its room does (A424); each is laid out in the room it's given, so that a
/// view whose list scrolls in what's left of it, as Machine's does, scrolls
/// there as it goes too (L211). Its size glides down from its top, each view
/// as wide as it; or with [axis] across, to its end, each as wide as
/// itself, as the button under a decision's box. It cuts what its views draw
/// past it only while one of them moves, coming or going: at rest, and as a
/// view comes [atOnce], what a view draws past its edges, as a row's ground
/// reaching past its words, stands whole (A354).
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
/// Android's Back at once, which the view that comes takes (A225). It takes
/// no click nor tap as it goes, and a press under way in it comes to
/// nothing ([TapsWhileShown]).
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
    this.axis = Axis.vertical,
    this.moves,
    this.duration,
    this.atOnce = false,
    required this.child,
  });

  final double rise;
  final bool expand;

  /// The way its size glides, not [expand]ed: down from its top, or across
  /// to its end.
  final Axis axis;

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
    final ViewSwap(:child, :rise, :expand, :axis, :moves, :duration, :atOnce) =
        widget;
    final swap = AnimatedSwitcher(
      duration: duration ?? Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => expand
          ? Stack(fit: StackFit.expand, children: [...previous, ?current])
          : Swapping(axis: axis, children: [...previous, ?current]),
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
        return SwapMoves(
          animation: animation,
          child: SwapView(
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
            alignment: switch (axis) {
              Axis.vertical => Alignment.topCenter,
              Axis.horizontal => Alignment.centerRight,
            },
            glidesOn: child.key,
            child: swap,
          );
  }
}

/// [child], which takes the last one's place under its own key as a small
/// change of state does (motion.md): a [ViewSwap] that only fades, over
/// [Motion.short], its room gliding along [axis] with it, as the R's menu
/// turns from one face to the next and a decision's answers change under its
/// box. As reduced motion turns on or off it is built anew, at rest, as
/// [CrossFade] is, so that the next takes the time motion gives it now in
/// both: one built before would still fade out over its own time.
class SwapInPlace extends StatelessWidget {
  const SwapInPlace({
    super.key,
    this.axis = Axis.vertical,
    required this.child,
  });

  final Axis axis;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context).short;
    return ViewSwap(
      key: ValueKey(duration),
      rise: 0,
      expand: false,
      axis: axis,
      duration: duration,
      child: child,
    );
  }
}

/// A view of a [ViewSwap], or of a `KeptSwitcher` that isn't expanded, that
/// tells the [Swapping] it stands in whether it moves: whether its
/// [animation], as it comes or goes, runs.
class SwapMoves extends SingleChildRenderObjectWidget {
  const SwapMoves({super.key, required this.animation, required super.child});

  final Animation<double> animation;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMoves(animation);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMoves).animation = animation;
}

class _RenderMoves extends RenderProxyBox {
  _RenderMoves(this._animation);

  Animation<double> _animation;

  set animation(Animation<double> value) {
    if (identical(value, _animation)) return;
    if (attached) {
      _animation.removeStatusListener(_moved);
      value.addStatusListener(_moved);
    }
    _animation = value;
    _moved(value.status);
  }

  /// Whether the view moves, coming or going.
  bool get moving => _animation.isAnimating;

  /// The swap cuts while one of its views moves, and only then.
  void _moved(AnimationStatus _) => parent?.markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addStatusListener(_moved);
  }

  @override
  void detach() {
    _animation.removeStatusListener(_moved);
    super.detach();
  }
}

/// A view of a [ViewSwap], or of a `KeptSwitcher` that isn't expanded, which
/// tells what's in it whether it [going]s, or the view it's in does
/// ([ViewSwap.goingOf]). As it goes it takes no click or tap, and screen
/// readers read the view that replaces it.
class SwapView extends StatelessWidget {
  const SwapView({super.key, required this.going, required this.child});

  final bool going;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Going(
    going: going || ViewSwap.goingOf(context),
    child: ExcludeSemantics(
      excluding: going,
      child: TapsWhileShown(shown: !going, child: child),
    ),
  );
}

class _Going extends InheritedWidget {
  const _Going({required this.going, required super.child});

  final bool going;

  @override
  bool updateShouldNotify(_Going oldWidget) => going != oldWidget.going;
}

/// The views of a [ViewSwap], or of a `KeptSwitcher`, that isn't expanded,
/// the one that comes last, each in its [SwapMoves]: it takes the size of
/// that one, each laid out in the room it's given, the ones that go as wide
/// as it, or with [axis] across, as wide as themselves, at its end; and
/// while one of them moves it cuts what goes past the room its [GlideSize]
/// shows of it. One that [fills] is at least as tall as the room asks, as a
/// sheet's whose foot stays at the sheet's own does; else it takes the
/// height it needs.
class Swapping extends MultiChildRenderObjectWidget {
  const Swapping({
    super.key,
    this.axis = Axis.vertical,
    this.fills = false,
    required super.children,
  });

  final Axis axis;
  final bool fills;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSwapping(axis, fills);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSwapping)
        ..axis = axis
        ..fills = fills;
}

class _SwappingData extends ContainerBoxParentData<RenderBox> {}

class _RenderSwapping extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SwappingData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SwappingData> {
  _RenderSwapping(this._axis, this._fills);

  Axis _axis;
  set axis(Axis value) {
    if (value == _axis) return;
    _axis = value;
    markNeedsLayout();
  }

  bool _fills;
  set fills(bool value) {
    if (value == _fills) return;
    _fills = value;
    markNeedsLayout();
  }

  /// The room each view is laid out in, of [room].
  BoxConstraints _roomIn(BoxConstraints room) => _fills
      ? room.loosen().copyWith(minHeight: room.minHeight)
      : room.loosen();

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SwappingData) child.parentData = _SwappingData();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => switch (lastChild) {
    final coming? => constraints.constrain(
      coming.getDryLayout(_roomIn(constraints)),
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
    coming.layout(_roomIn(constraints), parentUsesSize: true);
    size = constraints.constrain(coming.size);
    final across = _axis == Axis.horizontal;
    final going = across
        ? constraints.loosen()
        : BoxConstraints(
            minWidth: size.width,
            maxWidth: size.width,
            maxHeight: constraints.maxHeight,
          );
    for (var view = firstChild; view != coming; view = childAfter(view)) {
      view!.layout(going, parentUsesSize: across);
      if (across) {
        (view.parentData! as _SwappingData).offset = Alignment.centerRight
            .alongOffset(size - view.size as Offset);
      }
    }
    (coming.parentData! as _SwappingData).offset = Offset.zero;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  /// Whether it cuts what its views draw past [_room]: while one of them
  /// moves, as one that rises in draws below it, or one that goes draws
  /// what's laid out for it, as tall as it was, past it. A view that stands
  /// draws past its edges only what it means to, as a row's ground reaching
  /// past its words (design page 66's `.wn.hv`), and one that has gone at
  /// once draws nothing; the GlideSize around the swap cuts what its gliding
  /// size leaves out.
  bool get _cuts {
    for (var view = firstChild; view != null; view = childAfter(view)) {
      if (view is _RenderMoves && view.moving) return true;
    }
    return false;
  }

  /// The room it shows its views in: its own size, or while that glides, as
  /// much as the glide shows of it, which the view that goes shares.
  Rect get _room => GlideSize.roomOf(this);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_cuts) {
      _clip.layer = null;
      defaultPaint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      _room,
      defaultPaint,
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _cuts ? _room : null;

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
