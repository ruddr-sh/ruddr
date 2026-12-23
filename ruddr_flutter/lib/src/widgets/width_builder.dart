import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What [builder] builds for the width it's given, as [LayoutBuilder] builds
/// for its constraints, built again only as that width changes: a height
/// that changes, as at each step of the phone's keyboard, lays it out again
/// and builds none of it (A178). As [LayoutBuilder], it builds again too as
/// its parent builds it anew, or as what [builder] reads changes.
class WidthBuilder extends AbstractLayoutBuilder<double> {
  const WidthBuilder({super.key, this.restsAt, required this.builder});

  /// The width [builder] builds for in a room so wide, where that's
  /// another, as the one a panel that moves rests at: each width on the way
  /// there builds nothing. Null for the room's own.
  final double Function(double width)? restsAt;

  @override
  final Widget Function(BuildContext context, double width) builder;

  @override
  RenderAbstractLayoutBuilderMixin<double, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderWidthBuilder(restsAt);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderWidthBuilder).restsAt = restsAt;
}

/// Lays its child out as [LayoutBuilder]'s box does, its child built by the
/// width alone.
class _RenderWidthBuilder extends RenderBuiltAsLaidOut<double> {
  _RenderWidthBuilder(this.restsAt);

  /// [WidthBuilder.restsAt], read as it lays out: its widget, built anew,
  /// has it lay out again.
  double Function(double width)? restsAt;

  @override
  double get layoutInfo =>
      restsAt?.call(constraints.maxWidth) ?? constraints.maxWidth;
}

/// Lays its child out as [LayoutBuilder]'s box does, its child built by what
/// of its room [layoutInfo] tells, and again only as that changes.
abstract class RenderBuiltAsLaidOut<T> extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<T, RenderBox> {
  @override
  double computeMinIntrinsicWidth(double height) => _noIntrinsics();

  @override
  double computeMaxIntrinsicWidth(double height) => _noIntrinsics();

  @override
  double computeMinIntrinsicHeight(double width) => _noIntrinsics();

  @override
  double computeMaxIntrinsicHeight(double width) => _noIntrinsics();

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(
      debugCannotComputeDryLayout(
        reason:
            'Its child is built at layout, by the room it is given, so a '
            'dry layout would build it.',
      ),
    );
    return Size.zero;
  }

  @override
  void performLayout() {
    runLayoutCallback();
    final child = this.child;
    if (child == null) {
      size = constraints.biggest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(child.size);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      child?.getDistanceToActualBaseline(baseline) ??
      super.computeDistanceToActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child?.hitTest(result, position: position) ?? false;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child case final child?) context.paintChild(child, offset);
  }

  /// None: its child is built at layout, as [LayoutBuilder]'s is.
  double _noIntrinsics() {
    assert(() {
      if (!RenderObject.debugCheckingIntrinsics) {
        throw FlutterError(
          '$runtimeType does not support returning intrinsic dimensions: its '
          'child is built at layout.',
        );
      }
      return true;
    }());
    return 0;
  }
}
