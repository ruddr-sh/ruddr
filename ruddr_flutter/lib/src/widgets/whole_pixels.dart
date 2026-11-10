import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/form_factor.dart';

/// [offset] on the nearest whole pixel of a screen that draws [ratio] pixels
/// a point.
///
/// A box centred by halving the room around it lands on half a pixel at
/// every other width, where its type and lines draw softer than the
/// system's: at one pixel a point, as the desktop draws, Flutter's text has
/// no hinting to make up for it (chat.md, *Fixes you asked for*, 3).
double onWholePixels(double offset, double ratio) =>
    (offset * ratio).roundToDouble() / ratio;

/// [Align], with what it holds on [onWholePixels] of its own box, so that a
/// box it centres starts on a whole pixel wherever it does. On the desktop,
/// it lands on a whole pixel of the screen ([screenRatioOf]), where its own
/// box stands on none once the desktop's zoom makes a point a pixel and a
/// tenth.
class WholePixelAlign extends Align {
  const WholePixelAlign({
    super.key,
    super.alignment,
    super.widthFactor,
    super.heightFactor,
    super.child,
  });

  @override
  RenderPositionedBox createRenderObject(BuildContext context) =>
      _RenderWholePixelAlign(
        alignment: alignment,
        widthFactor: widthFactor,
        heightFactor: heightFactor,
        textDirection: Directionality.maybeOf(context),
        ratio: MediaQuery.devicePixelRatioOf(context),
        screenRatio: screenRatioOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPositionedBox renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderWholePixelAlign)
      ..ratio = MediaQuery.devicePixelRatioOf(context)
      ..screenRatio = screenRatioOf(context);
  }
}

class _RenderWholePixelAlign extends RenderPositionedBox {
  _RenderWholePixelAlign({
    super.alignment,
    super.widthFactor,
    super.heightFactor,
    super.textDirection,
    required this._ratio,
    required this._screenRatio,
  });

  double _ratio;

  /// The screen's pixels a point of its own box.
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsLayout();
  }

  double? _screenRatio;

  /// The screen's pixels a point of the window, where what it holds lands
  /// on the screen's whole pixels.
  set screenRatio(double? value) {
    if (value == _screenRatio) return;
    _screenRatio = value;
    markNeedsPaint();
  }

  /// Where its alignment puts what it holds, before [paint] moves it to the
  /// screen's pixels.
  Offset _aligned = Offset.zero;

  @override
  void alignChild() {
    super.alignChild();
    final placed = child!.parentData! as BoxParentData;
    placed.offset = Offset(
      onWholePixels(placed.offset.dx, _ratio),
      onWholePixels(placed.offset.dy, _ratio),
    );
    _aligned = placed.offset;
  }

  /// Moves what it holds to the nearest whole pixel of the screen, where it
  /// lands on them, from where it stands in the window as it paints. Its
  /// taps follow it there.
  @override
  void paint(PaintingContext context, Offset offset) {
    if ((child, _screenRatio) case (final child?, final screenRatio?)) {
      (child.parentData! as BoxParentData).offset = onScreenPixels(
        this,
        _aligned,
        screenRatio,
      );
    }
    super.paint(context, offset);
  }
}

/// [at], in [object]'s own coordinates, moved to the nearest whole pixel of a
/// screen that draws [screenRatio] pixels a point of the window, from where
/// [object] stands in the window.
Offset onScreenPixels(RenderObject object, Offset at, double screenRatio) {
  final toWindow = object.getTransformTo(null);
  final scale = toWindow.getMaxScaleOnAxis() * screenRatio;
  if (!scale.isFinite || scale == 0) return at;
  final onScreen = MatrixUtils.transformPoint(toWindow, at) * screenRatio;
  return at +
      Offset(
            onScreen.dx.roundToDouble() - onScreen.dx,
            onScreen.dy.roundToDouble() - onScreen.dy,
          ) /
          scale;
}

/// What it holds, widened to the next whole pixel of the screen within the
/// room it has, so that a box as wide as what it holds, started on a whole
/// pixel, ends on one too, as a browser snaps a box's edges: an edge between
/// two pixels draws across both, paler.
class WholePixelWidth extends SingleChildRenderObjectWidget {
  const WholePixelWidth({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWholePixelWidth(ratio: MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderProxyBox renderObject) {
    (renderObject as _RenderWholePixelWidth).ratio =
        MediaQuery.devicePixelRatioOf(context);
  }
}

class _RenderWholePixelWidth extends RenderProxyBox {
  _RenderWholePixelWidth({required this._ratio});

  double _ratio;

  /// The screen's pixels a point.
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsLayout();
  }

  /// [width] out to the next whole pixel, within [constraints].
  double _whole(double width, BoxConstraints constraints) =>
      math.min(constraints.maxWidth, (width * _ratio).ceilToDouble() / _ratio);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final width = _whole(child.getDryLayout(constraints).width, constraints);
    return child.getDryLayout(constraints.tighten(width: width));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    final width = _whole(child.size.width, constraints);
    if (width != child.size.width) {
      child.layout(constraints.tighten(width: width), parentUsesSize: true);
    }
    size = child.size;
  }
}

/// The screen's pixels a point of the window, where what's centred lands on
/// the screen's whole pixels ([WholePixelAlign]): the desktop's, whose zoom
/// makes a point a pixel and a fraction. Null on the phone, whose screen has
/// about three a point, where what's centred keeps to its own box's.
double? screenRatioOf(BuildContext context) => switch (FormFactor.of(context)) {
  FormFactor.desktop => View.of(context).devicePixelRatio,
  FormFactor.phone => null,
};

/// The screen's pixels a point where the window draws its lines on whole
/// pixels of the screen ([PixelBorder], [PixelLine]): the desktop's, where
/// its zoom makes a point a pixel and a fraction, so that a line would stand
/// between two rows of pixels and draw across both, paler. Null on the
/// phone, whose screen has about three a point, where lines draw as they
/// fall.
double? lineRatioOf(BuildContext context) => switch (FormFactor.of(context)) {
  FormFactor.desktop => MediaQuery.devicePixelRatioOf(context),
  FormFactor.phone => null,
};

/// [Border], with its sides on whole pixels of a screen that draws [ratio]
/// pixels a point, as a browser draws a box's border at any zoom: each side
/// as thick as the whole pixels it covers, one at least, filling them in its
/// full colour wherever the box stands, with its rounded corners smoothed
/// between them as [Border] smooths them. A circle, or a line outside its
/// box, draws as [Border] draws it.
@immutable
class PixelBorder extends Border {
  const PixelBorder({
    super.top,
    super.right,
    super.bottom,
    super.left,
    required this.ratio,
  });

  const PixelBorder.fromBorderSide(super.side, {required this.ratio})
    : super.fromBorderSide();

  /// [Border]'s sides, on whole pixels where [lineRatioOf] says so, and as
  /// [Border] draws them elsewhere.
  static Border of(
    BuildContext context, {
    BorderSide top = BorderSide.none,
    BorderSide right = BorderSide.none,
    BorderSide bottom = BorderSide.none,
    BorderSide left = BorderSide.none,
  }) => switch (lineRatioOf(context)) {
    final ratio? => PixelBorder(
      top: top,
      right: right,
      bottom: bottom,
      left: left,
      ratio: ratio,
    ),
    null => Border(top: top, right: right, bottom: bottom, left: left),
  };

  /// [Border.all]'s, on whole pixels where [lineRatioOf] says so, and as
  /// [Border] draws them elsewhere.
  static Border allOf(
    BuildContext context, {
    required Color color,
    double width = 1,
  }) {
    final side = BorderSide(color: color, width: width);
    return switch (lineRatioOf(context)) {
      final ratio? => PixelBorder.fromBorderSide(side, ratio: ratio),
      null => Border.fromBorderSide(side),
    };
  }

  /// The screen's pixels a point.
  final double ratio;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    final drawn = [
      for (final side in [top, right, bottom, left])
        if (side.style != BorderStyle.none) side,
    ];
    if (drawn.isEmpty) return;
    final rounds = borderRadius != null && borderRadius != BorderRadius.zero;
    if (shape != BoxShape.rectangle ||
        drawn.any((side) => side.strokeAlign != BorderSide.strokeAlignInside) ||
        (rounds && !isUniform)) {
      super.paint(
        canvas,
        rect,
        textDirection: textDirection,
        shape: shape,
        borderRadius: borderRadius,
      );
      return;
    }
    final outer = (borderRadius ?? BorderRadius.zero)
        .toRRect(rect)
        .scaleRadii();
    final t = _thick(top), r = _thick(right), b = _thick(bottom);
    final l = _thick(left);
    final tl = _rounding(outer.tlRadius), tr = _rounding(outer.trRadius);
    final br = _rounding(outer.brRadius), bl = _rounding(outer.blRadius);
    // Each side between its corners, not smoothed, so that the rasterizer
    // fills whole pixels of the screen in the side's full colour: the top and
    // the bottom across a square corner, the left and the right under them.
    final sharp = Paint()..isAntiAlias = false;
    void side(BorderSide side, Rect at) {
      if (side.style == BorderStyle.none || at.width <= 0 || at.height <= 0) {
        return;
      }
      canvas.drawRect(at, sharp..color = side.color);
    }

    side(
      top,
      Rect.fromLTRB(
        rect.left + tl.x,
        rect.top,
        rect.right - tr.x,
        rect.top + t,
      ),
    );
    side(
      bottom,
      Rect.fromLTRB(
        rect.left + bl.x,
        rect.bottom - b,
        rect.right - br.x,
        rect.bottom,
      ),
    );
    side(
      left,
      Rect.fromLTRB(
        rect.left,
        rect.top + (tl.y > 0 ? tl.y : t),
        rect.left + l,
        rect.bottom - (bl.y > 0 ? bl.y : b),
      ),
    );
    side(
      right,
      Rect.fromLTRB(
        rect.right - r,
        rect.top + (tr.y > 0 ? tr.y : t),
        rect.right,
        rect.bottom - (br.y > 0 ? br.y : b),
      ),
    );
    if (!rounds) return;
    // Each rounded corner smoothed, within its own square, which ends where
    // its sides start, so that no pixel takes the line's colour twice.
    final inner = RRect.fromLTRBAndCorners(
      rect.left + l,
      rect.top + t,
      rect.right - r,
      rect.bottom - b,
      topLeft: _within(tl, l, t),
      topRight: _within(tr, r, t),
      bottomRight: _within(br, r, b),
      bottomLeft: _within(bl, l, b),
    );
    final smooth = Paint()..color = top.color;
    for (final square in [
      Rect.fromLTWH(rect.left, rect.top, tl.x, tl.y),
      Rect.fromLTWH(rect.right - tr.x, rect.top, tr.x, tr.y),
      Rect.fromLTWH(rect.right - br.x, rect.bottom - br.y, br.x, br.y),
      Rect.fromLTWH(rect.left, rect.bottom - bl.y, bl.x, bl.y),
    ]) {
      if (square.isEmpty) continue;
      canvas
        ..save()
        ..clipRect(square, doAntiAlias: false)
        ..drawDRRect(outer, inner, smooth)
        ..restore();
    }
  }

  /// [side] as thick as the whole pixels of the screen it covers, one at
  /// least, or none.
  double _thick(BorderSide side) => side.style == BorderStyle.none
      ? 0
      : math.max(1, (side.width * ratio).floorToDouble()) / ratio;

  /// [radius], if it rounds its corner.
  static Radius _rounding(Radius radius) =>
      radius.x > 0 && radius.y > 0 ? radius : Radius.zero;

  /// A corner's [radius], inside sides [x] and [y] thick.
  static Radius _within(Radius radius, double x, double y) =>
      Radius.elliptical(math.max(0, radius.x - x), math.max(0, radius.y - y));

  @override
  bool operator ==(Object other) =>
      other is PixelBorder && other.ratio == ratio && super == other;

  @override
  int get hashCode => Object.hash(super.hashCode, ratio);
}

/// A line [color] across its box, a point tall, as the page draws an `hr`:
/// on whole pixels of the screen where [lineRatioOf] says so.
class PixelLine extends StatelessWidget {
  const PixelLine({super.key, required this.color, this.margin});

  final Color color;

  /// The room around it.
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => switch (lineRatioOf(context)) {
    final ratio? => Container(
      height: 1,
      margin: margin,
      decoration: BoxDecoration(
        border: PixelBorder(
          top: BorderSide(color: color),
          ratio: ratio,
        ),
      ),
    ),
    null => Container(height: 1, margin: margin, color: color),
  };
}
