import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child] at least [least] tall. Given less room, as over a keyboard that
/// leaves little, it keeps that height, held at [alignment]'s edge, and what
/// goes past the room goes out of sight: nothing in it overflows.
class LeastHeight extends SingleChildRenderObjectWidget {
  const LeastHeight({
    super.key,
    required this.least,
    this.alignment = Alignment.bottomCenter,
    required Widget super.child,
  });

  /// How tall [child] stays at the least.
  final double least;

  /// Where [child] is held when it is taller than the room: on its foot, as
  /// what stands on the keyboard is, or by its top.
  final Alignment alignment;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLeastHeight(least, alignment: alignment);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLeastHeight)
      ..least = least
      ..alignment = alignment;
  }
}

class _RenderLeastHeight extends RenderAligningShiftedBox {
  _RenderLeastHeight(this._least, {required super.alignment})
    : super(textDirection: null);

  double get least => _least;
  double _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();

  /// The room [child] is given: what this is given, or [least] when that is
  /// less.
  BoxConstraints _inner(BoxConstraints constraints) =>
      constraints.copyWith(maxHeight: math.max(constraints.maxHeight, least));

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_inner(constraints)));

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(_inner(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
    alignChild();
  }

  /// Whether [child] goes past the room, so that what does is clipped.
  bool get _past => child!.size.height > size.height;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_past) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _past ? Offset.zero & size : null;

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// [top] over [body] over [foot], all the room tall, [body] taking what the
/// other two leave. Given less room than [top] and [foot] take, [body] gives
/// way first, to nothing, and then [top] goes out of sight above, [foot]
/// standing on the room's foot: nothing in it overflows (L122). [top] is as
/// tall as it is, [foot] as tall as it is up to the room, which a box in it
/// takes its lines from, and [body] as tall as it is given.
class GiveWay extends CustomMultiChildLayout {
  GiveWay({
    super.key,
    required Widget top,
    required Widget body,
    required Widget foot,
  }) : super(
         delegate: _GiveWayLayout(),
         children: [
           LayoutId(id: _Part.top, child: top),
           LayoutId(id: _Part.body, child: body),
           LayoutId(id: _Part.foot, child: foot),
         ],
       );

  @override
  RenderCustomMultiChildLayoutBox createRenderObject(BuildContext context) =>
      _RenderGiveWay(delegate: delegate as _GiveWayLayout);
}

enum _Part { top, body, foot }

class _GiveWayLayout extends MultiChildLayoutDelegate {
  /// How far [GiveWay.top] went out of sight as last laid out.
  double shift = 0;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints.tightFor(width: size.width);
    final top = layoutChild(_Part.top, loose).height;
    final foot = layoutChild(
      _Part.foot,
      loose.copyWith(maxHeight: size.height),
    ).height;
    final body = math.max(0.0, size.height - top - foot);
    layoutChild(_Part.body, BoxConstraints.tight(Size(size.width, body)));
    shift = math.max(0.0, top + foot - size.height);
    positionChild(_Part.top, Offset(0, -shift));
    positionChild(_Part.body, Offset(0, top - shift));
    positionChild(_Part.foot, Offset(0, size.height - foot));
  }

  /// Each build brings a new one, which keeps how far the last layout went
  /// until the next.
  @override
  bool shouldRelayout(_GiveWayLayout oldDelegate) {
    shift = oldDelegate.shift;
    return false;
  }
}

/// Clips what went out of sight above, and only then.
class _RenderGiveWay extends RenderCustomMultiChildLayoutBox {
  _RenderGiveWay({required _GiveWayLayout super.delegate});

  final _clip = LayerHandle<ClipRectLayer>();

  bool get _past => (delegate as _GiveWayLayout).shift > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_past) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      (Offset.zero & size).contains(position) &&
      super.hitTestChildren(result, position: position);

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _past ? Offset.zero & size : null;

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
