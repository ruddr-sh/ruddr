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
