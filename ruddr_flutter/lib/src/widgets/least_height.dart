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
