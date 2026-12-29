import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/form_factor.dart';

/// [child] drawn [factor] times its size, as CSS's `zoom` draws an element:
/// laid out in a box [factor] times smaller than its own, then drawn to fill
/// it, so that its type, rows, icons, spacing and corners all grow alike.
///
/// What it knows of the screen is in its own measure too: the screen's size,
/// the room of the system's bars and of the keyboard, and the screen's pixels
/// a point. So what keeps clear of the bars or stands on the keyboard does so
/// on the screen, at their size, and what's drawn on whole pixels lands on
/// the screen's.
class Zoom extends StatelessWidget {
  const Zoom({super.key, required this.factor, required this.child});

  /// How many times its size [child] is drawn.
  final double factor;

  final Widget child;

  /// How many times its size what [context] is in is drawn, by every [Zoom]
  /// over it: 1 under none. A size of the window's own, in its pixels, is
  /// this many times as many of [context]'s points.
  static double factorOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ZoomScope>()?.factor ?? 1;

  @override
  Widget build(BuildContext context) =>
      _ZoomBox(factor: factor, child: _measuredIn(context, factor, child));

  /// [child] knowing the screen in the measure of what's drawn [factor]
  /// times its size.
  static Widget _measuredIn(BuildContext context, double factor, Widget child) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        size: media.size / factor,
        devicePixelRatio: media.devicePixelRatio * factor,
        padding: media.padding / factor,
        viewPadding: media.viewPadding / factor,
        viewInsets: media.viewInsets / factor,
        systemGestureInsets: media.systemGestureInsets / factor,
      ),
      child: _ZoomScope(factor: factorOf(context) * factor, child: child),
    );
  }
}

/// [child] of what draws itself [factor] times its size, with no [Zoom] of
/// its own: it knows the screen in its own measure, as a [Zoom]'s does.
class InZoom extends StatelessWidget {
  const InZoom({super.key, required this.factor, required this.child});

  final double factor;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Zoom._measuredIn(context, factor, child);
}

/// Whether the window is shorter than a desktop's, as a phone turned
/// sideways is, where a sheet takes the room the keyboard leaves (L122,
/// L647).
bool inShortWindow(BuildContext context) =>
    MediaQuery.sizeOf(context).height * Zoom.factorOf(context) <
    FormFactor.desktopFromHeight;

/// [child] drawn at the window's own size, every [Zoom] over it undone: laid
/// out in as many points as the window's pixels a point give it, and drawn
/// at the screen's pixels, as a browser draws a page at 100% (L56, L189).
class Unzoomed extends StatelessWidget {
  const Unzoomed({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Zoom(factor: 1 / Zoom.factorOf(context), child: child);
}

/// How many times its size everything under it is drawn, by every [Zoom].
class _ZoomScope extends InheritedWidget {
  const _ZoomScope({required this.factor, required super.child});

  final double factor;

  @override
  bool updateShouldNotify(_ZoomScope oldWidget) => factor != oldWidget.factor;
}

class _ZoomBox extends SingleChildRenderObjectWidget {
  const _ZoomBox({required this.factor, super.child});

  final double factor;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderZoom(factor);

  @override
  void updateRenderObject(BuildContext context, _RenderZoom renderObject) {
    renderObject.factor = factor;
  }
}

/// Lays its child out [factor] times smaller than itself, and paints it and
/// takes its touches [factor] times larger.
class _RenderZoom extends RenderProxyBox {
  _RenderZoom(this._factor);

  double _factor;
  set factor(double value) {
    if (value == _factor) return;
    _factor = value;
    markNeedsLayout();
  }

  Matrix4 get _transform => Matrix4.diagonal3Values(_factor, _factor, 1);

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(height / _factor) ?? 0) * _factor;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (child?.getMaxIntrinsicWidth(height / _factor) ?? 0) * _factor;

  @override
  double computeMinIntrinsicHeight(double width) =>
      (child?.getMinIntrinsicHeight(width / _factor) ?? 0) * _factor;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      (child?.getMaxIntrinsicHeight(width / _factor) ?? 0) * _factor;

  @override
  Size computeDryLayout(BoxConstraints constraints) => switch (child) {
    final child? => constraints.constrain(
      child.getDryLayout(constraints / _factor) * _factor,
    ),
    null => constraints.smallest,
  };

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => switch (child?.getDryBaseline(constraints / _factor, baseline)) {
    final distance? => distance * _factor,
    null => null,
  };

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      switch (child?.getDistanceToActualBaseline(baseline)) {
        final distance? => distance * _factor,
        null => null,
      };

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints / _factor, parentUsesSize: true);
    size = constraints.constrain(child.size * _factor);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) {
      layer = null;
      return;
    }
    // At its own size, it draws [child] as it is.
    if (_factor == 1) {
      layer = null;
      context.paintChild(child, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transform);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('factor', _factor));
  }
}
