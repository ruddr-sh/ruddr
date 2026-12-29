import 'dart:math' as math;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child] at least [least] tall. Given less room, as over a keyboard that
/// leaves little, it keeps that height, held at [alignment]'s edge, and what
/// goes past the room goes out of sight: nothing in it overflows. Standing on
/// its foot, the room it keeps empty there, [under], gives way before the
/// [keeps] over the room's foot do.
class LeastHeight extends SingleChildRenderObjectWidget {
  const LeastHeight({
    super.key,
    required this.least,
    this.alignment = Alignment.bottomCenter,
    this.keeps,
    this.under = 0,
    required Widget super.child,
  });

  /// How tall [child] stays at the least.
  final double least;

  /// Where [child] is held when it is taller than the room: on its foot, as
  /// what stands on the keyboard is, or by its top.
  final Alignment alignment;

  /// How tall what's to stay in sight on its foot is, [under] in it; all of
  /// [least] when null.
  final double? keeps;

  /// How tall the room it keeps empty at its foot is.
  final double under;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderLeastHeight(
    least,
    alignment: alignment,
    keeps: keeps,
    under: under,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as RenderLeastHeight)
      ..least = least
      ..keeps = keeps
      ..under = under
      ..alignment = alignment;
  }
}

/// Lays out a [LeastHeight].
class RenderLeastHeight extends RenderAligningShiftedBox {
  RenderLeastHeight(
    this._least, {
    required super.alignment,
    this._keeps,
    this._under = 0,
    this._leaves = 0,
  }) : super(textDirection: null);

  /// How much of its room it leaves to what stands over it, once [child] has
  /// its [least].
  double get leaves => _leaves;
  double _leaves;
  set leaves(double value) {
    if (value == _leaves) return;
    _leaves = value;
    markNeedsLayout();
  }

  double? _keeps;
  set keeps(double? value) {
    if (value == _keeps) return;
    _keeps = value;
    markNeedsLayout();
  }

  double _under;
  set under(double value) {
    if (value == _under) return;
    _under = value;
    markNeedsLayout();
  }

  double get least => _least;
  double _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();

  /// How tall its child, just laid out, is to stay at the least: [least],
  /// unless one that measures what's in it says otherwise.
  @protected
  double get measured => _least;

  /// The room [child] is given: what this is given, less what it [leaves], or
  /// [least] when that is less.
  BoxConstraints _inner(BoxConstraints constraints) => constraints.copyWith(
    maxHeight: math.max(constraints.maxHeight - leaves, least),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_inner(constraints)));

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(_inner(constraints), parentUsesSize: true);
    _least = measured;
    // Again only where that changed the room it's given.
    child.layout(_inner(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
    alignChild();
    if (_under == 0) return;
    final short = (_keeps ?? _least) - size.height;
    (child.parentData! as BoxParentData).offset += Offset(
      0,
      clampDouble(short, 0, _under),
    );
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
/// nothing; then a box in [foot] gives way, to the lines the room holds with
/// [top] in sight, one at the least ([FootRoom]; L647); and then [top] goes
/// out of sight above, [foot] standing on the room's foot: nothing in it
/// overflows (L122). [top] is as tall as it is, and [foot] as tall as it is
/// up to the room. It's all the room tall where it [fills] it, and [body] as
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

/// What takes its room from a [GiveWay]'s foot, as a box does its lines: it
/// is laid out again as [overFoot], how tall the top over that foot stands,
/// changes, to leave it in sight where it can.
mixin FootRoom on RenderBox {
  _RenderGiveWay? _way;

  /// How tall what stands over its foot is, which is to stay in sight.
  double get overFoot => _way?._over ?? 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject below = this;
    for (var above = parent; above != null; above = above.parent) {
      if (above is _RenderGiveWay) {
        if (above._isFoot(below)) {
          _way = above.._rooms.add(this);
        }
        break;
      }
      below = above;
    }
  }

  @override
  void detach() {
    _way?._rooms.remove(this);
    _way = null;
    super.detach();
  }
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

  /// How tall [GiveWay.top] was last laid out in a room that ends, 0 in one
  /// that doesn't, and what in [GiveWay.foot] leaves it in sight.
  double _over = 0;
  final _rooms = <FootRoom>{};

  /// Whether [part] is its foot.
  bool _isFoot(RenderObject part) => childForSlot(GiveWayPart.foot) == part;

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
    Size Function(RenderBox child, BoxConstraints constraints) layout, {
    ValueChanged<double>? onTop,
  }) {
    final most = constraints.maxHeight;
    final wide = BoxConstraints.tightFor(width: constraints.maxWidth);
    final top = layout(childForSlot(GiveWayPart.top)!, wide).height;
    onTop?.call(top);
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

  /// Its top takes [top] of its room: what in its foot leaves it in sight is
  /// laid out again with it, in the same layout.
  void _stands(double top) {
    if (top == _over) return;
    _over = top;
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final room in _rooms) {
        room.markNeedsLayout();
      }
    });
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _laid(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final (:size, :top, :body, :foot) = _laid(
      constraints,
      ChildLayoutHelper.layoutChild,
      // With no end to its room, nothing gives way.
      onTop: (top) => _stands(constraints.hasBoundedHeight ? top : 0),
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
