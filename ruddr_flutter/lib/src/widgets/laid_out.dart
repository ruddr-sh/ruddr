import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child], telling [onLaidOut] its size each time it is laid out, for a
/// parent that reads the sizes of its parts after they lay out: a chat's
/// head, the phone's page sheet, and the status bar's agents, which fold
/// once they don't fit beside its right end (L365).
class LaidOut extends SingleChildRenderObjectWidget {
  const LaidOut({super.key, required this.onLaidOut, super.child});

  final ValueChanged<Size> onLaidOut;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLaidOut(onLaidOut);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLaidOut).onLaidOut = onLaidOut;
  }
}

class _RenderLaidOut extends RenderProxyBox {
  _RenderLaidOut(this.onLaidOut);

  ValueChanged<Size> onLaidOut;

  @override
  void performLayout() {
    super.performLayout();
    onLaidOut(size);
  }
}
