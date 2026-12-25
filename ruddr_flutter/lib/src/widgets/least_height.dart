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

/// [top] over [body] over [foot], [body] taking what the other two leave.
/// Given less room than [top] and [foot] take, [body] gives way first, to
/// nothing, and then [top] goes out of sight above, [foot] standing on the
/// room's foot: nothing in it overflows (L122). [top] is as tall as it is,
/// and [foot] as tall as it is up to the room, which a box in it takes its
/// lines from. It's all the room tall where it [fills] it, and [body] as
/// tall as it is given; else as tall as its parts are, up to the room.
class GiveWay
    extends SlottedMultiChildRenderObjectWidget<GiveWayPart, RenderBox> {
  const GiveWay({
    super.key,
    required this.top,
    required this.body,
    required this.foot,
    this.fills = true,
  });

  final Widget top;
  final Widget body;
  final Widget foot;
  final bool fills;

  @override
  Iterable<GiveWayPart> get slots => GiveWayPart.values;

  @override
  Widget childForSlot(GiveWayPart slot) => switch (slot) {
    GiveWayPart.top => top,
    GiveWayPart.body => body,
    GiveWayPart.foot => foot,
  };

  @override
  SlottedContainerRenderObjectMixin<GiveWayPart, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderGiveWay(fills);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderGiveWay).fills = fills;
}

/// The parts of a [GiveWay], from its top down.
enum GiveWayPart { top, body, foot }

class _RenderGiveWay extends RenderBox
    with SlottedContainerRenderObjectMixin<GiveWayPart, RenderBox> {
  _RenderGiveWay(this._fills);

  bool _fills;
  set fills(bool value) {
    if (value == _fills) return;
    _fills = value;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();

  /// Whether [GiveWay.top] went out of sight above, and is clipped there.
  bool _past = false;

  /// From its top down, as it paints them.
  @override
  Iterable<RenderBox> get children => [
    for (final part in GiveWayPart.values) ?childForSlot(part),
  ];

  /// Its size within [constraints], and how tall each part is, each laid out
  /// by [layout].
  ({Size size, double top, double body, double foot}) _laid(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) layout,
  ) {
    final most = constraints.maxHeight;
    final wide = BoxConstraints.tightFor(width: constraints.maxWidth);
    final top = layout(childForSlot(GiveWayPart.top)!, wide).height;
    final foot = layout(
      childForSlot(GiveWayPart.foot)!,
      wide.copyWith(maxHeight: most),
    ).height;
    final left = math.max(0.0, most - top - foot);
    final body = layout(
      childForSlot(GiveWayPart.body)!,
      wide.copyWith(minHeight: _fills ? left : 0, maxHeight: left),
    ).height;
    final size = constraints.constrain(
      Size(constraints.maxWidth, _fills ? most : top + body + foot),
    );
    return (size: size, top: top, body: body, foot: foot);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _laid(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final (:size, :top, :body, :foot) = _laid(
      constraints,
      ChildLayoutHelper.layoutChild,
    );
    this.size = size;
    final shift = math.max(0.0, top + foot - size.height);
    _past = shift > 0;
    void place(GiveWayPart part, double at) =>
        (childForSlot(part)!.parentData! as BoxParentData).offset = Offset(
          0,
          at,
        );
    place(GiveWayPart.top, -shift);
    place(GiveWayPart.body, top - shift);
    place(GiveWayPart.foot, top - shift + body);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_past) {
      _clip.layer = null;
      _paintParts(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      _paintParts,
      oldLayer: _clip.layer,
    );
  }

  void _paintParts(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!(Offset.zero & size).contains(position)) return false;
    for (final child in children.toList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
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
