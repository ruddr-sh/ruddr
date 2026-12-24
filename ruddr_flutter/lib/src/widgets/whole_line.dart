import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/text_size.dart';
import '../theme/tokens.dart';

/// [child], a line of the app's words, whole where its place holds it whole
/// at 100 %. Where the phone's text is larger ([TextSize]) and leaves the
/// line too little room, it is drawn as much smaller as takes it to fit, a
/// quarter smaller at the most and never smaller than at 100 %; one that
/// can't fit even then stands at the text's own size, cut as [child] cuts
/// itself (A496).
class WholeLine extends StatelessWidget {
  const WholeLine({super.key, required this.child});

  final Widget child;

  /// The least of its own size it is drawn at under [context].
  static double _leastIn(BuildContext context) =>
      math.max(.75, 1 / TextSize.times(context, FontSizes.m));

  /// How big the type of [text] in [style] is, before the text's size grows
  /// it, in a line [room] wide under [context], for a hint, which only its
  /// style sizes; null for the style's own.
  static double? sizeIn(
    BuildContext context,
    String text,
    TextStyle style,
    double room,
  ) {
    if (!TextSize.larger(context)) return null;
    final drawn = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(text: text, style: drawn),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    // A hundredth under, so that its width, measured apart, still fits.
    final fits = room / painter.width * .99;
    painter.dispose();
    if (fits >= 1 || fits < _leastIn(context)) return null;
    final size = drawn.fontSize!;
    // Android grows small type more than large, so the size that is drawn
    // as large as that is found step by step.
    var before = size;
    for (var step = 0; step < 4; step++) {
      before *= scaler.scale(size) * fits / scaler.scale(before);
    }
    return before;
  }

  @override
  Widget build(BuildContext context) => TextSize.larger(context)
      ? _Whole(least: _leastIn(context), child: child)
      : child;
}

class _Whole extends SingleChildRenderObjectWidget {
  const _Whole({required this.least, required Widget super.child});

  final double least;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWhole(least);

  @override
  void updateRenderObject(BuildContext context, _RenderWhole renderObject) =>
      renderObject.least = least;
}

/// Lays its child out as wide as its line is whole, and draws it as much
/// smaller as the room takes, down to [least] of its size.
class _RenderWhole extends RenderProxyBox {
  _RenderWhole(this._least);

  double _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  /// How large its child is drawn, of its own size.
  var _drawn = 1.0;

  /// How large its child is drawn in [constraints], and how wide it is laid
  /// out for it; none where it takes them as they are.
  ({double drawn, double width})? _shrunkIn(BoxConstraints constraints) {
    final room = constraints.maxWidth;
    if (!room.isFinite) return null;
    final whole = child!.getMaxIntrinsicWidth(double.infinity);
    if (whole <= room + precisionErrorTolerance) return null;
    final drawn = room / whole;
    return drawn < _least ? null : (drawn: drawn, width: whole);
  }

  static BoxConstraints _across(double width, BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: constraints.maxHeight,
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      switch (_shrunkIn(constraints)) {
        (drawn: _, :final width) => constraints.constrain(
          Size(
            constraints.maxWidth,
            child!.getDryLayout(_across(width, constraints)).height,
          ),
        ),
        null => child!.getDryLayout(constraints),
      };

  @override
  void performLayout() {
    final child = this.child!;
    switch (_shrunkIn(constraints)) {
      case (:final drawn, :final width):
        _drawn = drawn;
        child.layout(_across(width, constraints), parentUsesSize: true);
        size = constraints.constrain(
          Size(constraints.maxWidth, child.size.height),
        );
      case null:
        _drawn = 1;
        child.layout(constraints, parentUsesSize: true);
        size = child.size;
    }
  }

  /// Where its child is drawn: at its start, midway in its height.
  Matrix4 get _at => Matrix4.translationValues(
    0,
    (size.height - child!.size.height * _drawn) / 2,
    0,
  )..scaleByDouble(_drawn, _drawn, 1, 1);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      switch (child?.getDistanceToActualBaseline(baseline)) {
        final under? =>
          (size.height - child!.size.height * _drawn) / 2 + under * _drawn,
        null => null,
      };

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.multiply(_at);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_drawn == 1) {
      layer = null;
      super.paint(context, offset);
    } else {
      layer = context.pushTransform(
        needsCompositing,
        offset,
        _at,
        super.paint,
        oldLayer: layer as TransformLayer?,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _at,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );
}
