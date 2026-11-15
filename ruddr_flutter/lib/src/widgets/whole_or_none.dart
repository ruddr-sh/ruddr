import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

/// [child], whole or not at all: as wide as it is where it has the room,
/// else none of it, not drawn, touched or read, as a door's name folds to
/// leave its icon alone (navigation.md, *One door per kind*), and a
/// decision's pill to leave its dot (L95). Its least width is none. As it
/// comes to show or not, it tells [onShows], after the frame.
class WholeOrNone extends SingleChildRenderObjectWidget {
  const WholeOrNone({super.key, this.onShows, required Widget super.child});

  final ValueChanged<bool>? onShows;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderWholeOrNone(onShows);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderWholeOrNone renderObject,
  ) => renderObject.onShows = onShows;
}

/// How [WholeOrNone] lays its child out, whole or not at all.
class RenderWholeOrNone extends RenderProxyBox {
  RenderWholeOrNone(this.onShows);

  ValueChanged<bool>? onShows;

  /// Whether its child shows, whole.
  var _shows = true;

  // Folded, it takes nothing.
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final whole = child!.getDryLayout(
      BoxConstraints(maxHeight: constraints.maxHeight),
    );
    return constraints.constrain(
      whole.width <= constraints.maxWidth + precisionErrorTolerance
          ? whole
          : Size(0, whole.height),
    );
  }

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    final shows =
        child.size.width <= constraints.maxWidth + precisionErrorTolerance;
    if (shows != _shows) {
      _shows = shows;
      markNeedsSemanticsUpdate();
      if (onShows case final told?) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (attached && _shows == shows) told(shows);
        });
      }
    }
    size = constraints.constrain(
      shows ? child.size : Size(0, child.size.height),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shows) super.paint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _shows && super.hitTestChildren(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shows) super.visitChildrenForSemantics(visitor);
  }
}

/// [whole], as wide as it is, where it has the room, else [instead]: one
/// of the two, the other not drawn, touched or read, as a door in the
/// phone's doors row turns from its name and count to its icon with the
/// count at its corner (phone.md, *A chat's head, in two rows*), where
/// [WholeOrNone] leaves nothing. Its least width is [instead]'s, and its
/// most [whole]'s. Given a width between the two, as on its way from one
/// to the other, it is that wide, and the two cross-fade there, [whole]
/// showing as much as the width has come to it, cut at its edges; the one
/// that shows more is touched and read.
class WholeOrElse extends MultiChildRenderObjectWidget {
  WholeOrElse({super.key, required Widget whole, required Widget instead})
    : super(children: [whole, instead]);

  @override
  RenderObject createRenderObject(BuildContext context) => RenderWholeOrElse();
}

class _Either extends ContainerBoxParentData<RenderBox> {}

/// How [WholeOrElse] lays its two children out, showing one, or both on its
/// way from one to the other.
class RenderWholeOrElse extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Either>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Either> {
  /// How much of the whole one shows: all of it where it has the room,
  /// none with only the other's, and as much as the width has come to it
  /// between.
  var _whole = 1.0;

  /// Whether the two cross-fade, on its way from one to the other.
  bool get _between => _whole > 0 && _whole < 1;

  RenderBox get _shown => _whole >= .5 ? firstChild! : lastChild!;

  final _cut = LayerHandle<ClipRectLayer>();
  final _wholeFade = LayerHandle<OpacityLayer>();
  final _insteadFade = LayerHandle<OpacityLayer>();

  @override
  bool get alwaysNeedsCompositing => _between;

  @override
  void dispose() {
    _cut.layer = null;
    _wholeFade.layer = null;
    _insteadFade.layer = null;
    super.dispose();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Either) child.parentData = _Either();
  }

  /// How much of the whole one shows, [most] wide, the other [least],
  /// given [room].
  static double _wholeIn(double room, double most, double least) {
    if (room >= most - precisionErrorTolerance) return 1;
    if (room <= least + precisionErrorTolerance) return 0;
    return (room - least) / (most - least);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      lastChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    firstChild!.getMinIntrinsicHeight(width),
    lastChild!.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    firstChild!.getMaxIntrinsicHeight(width),
    lastChild!.getMaxIntrinsicHeight(width),
  );

  /// Its size, given [whole]'s and [instead]'s, and how much of the whole
  /// one shows, [share].
  static Size _sizeOf(Size whole, Size instead, double share) =>
      switch (share) {
        1.0 => whole,
        0.0 => instead,
        _ => Size.lerp(instead, whole, share)!,
      };

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final whole = firstChild!.getDryLayout(
      BoxConstraints(maxHeight: constraints.maxHeight),
    );
    final instead = lastChild!.getDryLayout(constraints.loosen());
    return constraints.constrain(
      _sizeOf(
        whole,
        instead,
        _wholeIn(constraints.maxWidth, whole.width, instead.width),
      ),
    );
  }

  @override
  void performLayout() {
    final whole = firstChild!;
    final instead = lastChild!;
    whole.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    instead.layout(constraints.loosen(), parentUsesSize: true);
    final share = _wholeIn(
      constraints.maxWidth,
      whole.size.width,
      instead.size.width,
    );
    if (share != _whole) {
      if ((share >= .5) != (_whole >= .5)) markNeedsSemanticsUpdate();
      final between = _between;
      _whole = share;
      if (_between != between) markNeedsCompositingBitsUpdate();
      markNeedsPaint();
    }
    size = constraints.constrain(_sizeOf(whole.size, instead.size, share));
    for (final child in [whole, instead]) {
      (child.parentData! as _Either).offset = Offset(
        0,
        (size.height - child.size.height) / 2,
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_between) {
      _cut.layer = null;
      _wholeFade.layer = null;
      _insteadFade.layer = null;
      final shown = _shown;
      context.paintChild(shown, offset + (shown.parentData! as _Either).offset);
      return;
    }
    // On its way, the two cross-fade, cut at its edges.
    void fade(
      PaintingContext context,
      Offset offset,
      RenderBox child,
      LayerHandle<OpacityLayer> handle,
      double opacity,
    ) => handle.layer = context.pushOpacity(
      offset,
      (opacity * 255).round(),
      (context, offset) => context.paintChild(
        child,
        offset + (child.parentData! as _Either).offset,
      ),
      oldLayer: handle.layer,
    );
    _cut.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) {
        fade(context, offset, lastChild!, _insteadFade, 1 - _whole);
        fade(context, offset, firstChild!, _wholeFade, _whole);
      },
      oldLayer: _cut.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final shown = _shown;
    return result.addWithPaintOffset(
      offset: (shown.parentData! as _Either).offset,
      position: position,
      hitTest: (result, transformed) =>
          shown.hitTest(result, position: transformed),
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      visitor(_shown);
}
