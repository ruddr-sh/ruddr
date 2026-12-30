import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The ground [sliver]'s cards stand on: a click on it, between them and beside
/// them, does [onTap], and one on a card is the card's alone, whatever that
/// does with it. With no [onTap], it takes none. What's left of the view under
/// a short list is no part of it.
class SliverGround extends SingleChildRenderObjectWidget {
  const SliverGround({super.key, required this.onTap, required Widget sliver})
    : super(child: sliver);

  final VoidCallback? onTap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverGround(onTap);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSliverGround).onTap = onTap;
}

class _RenderSliverGround extends RenderProxySliver {
  _RenderSliverGround(this.onTap);

  VoidCallback? onTap;

  late final _tap = TapGestureRecognizer(debugOwner: this)
    ..onTap = () => onTap?.call();

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  bool hitTest(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    if (mainAxisPosition < 0 ||
        mainAxisPosition >= geometry!.hitTestExtent ||
        crossAxisPosition < 0 ||
        crossAxisPosition >= constraints.crossAxisExtent) {
      return false;
    }
    if (hitTestChildren(
      result,
      mainAxisPosition: mainAxisPosition,
      crossAxisPosition: crossAxisPosition,
    )) {
      return true;
    }
    if (onTap == null) return false;
    result.add(
      SliverHitTestEntry(
        this,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      ),
    );
    return true;
  }

  @override
  void handleEvent(PointerEvent event, SliverHitTestEntry entry) {
    if (event is PointerDownEvent) _tap.addPointer(event);
  }
}
