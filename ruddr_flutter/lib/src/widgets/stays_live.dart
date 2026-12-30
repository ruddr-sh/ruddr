import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child], a web view or the camera, which something else draws: Android gives
/// it to the app as a texture, whose next frame a picture of the screen would
/// miss. So a screen it stands in stays live where any other would be a
/// picture of itself ([SnapshotMode.permissive]), as while Android's swipe back
/// moves it (A789). Flutter asks this of a view that the system draws, and not
/// of a texture.
class StaysLive extends SingleChildRenderObjectWidget {
  const StaysLive({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStaysLive();
}

class _RenderStaysLive extends RenderProxyBox {
  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer = this.layer ??= _LiveLayer();
    context.pushLayer(layer, super.paint, offset);
  }
}

class _LiveLayer extends ContainerLayer {
  @override
  bool supportsRasterization() => false;
}
