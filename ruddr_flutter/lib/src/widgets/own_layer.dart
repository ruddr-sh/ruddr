import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'whole_pixels.dart';

/// [child] in a layer of its own, as a [RepaintBoundary] gives it, so that it
/// paints alone as it changes, and stays painted as what's around it does
/// (A507), and that keeps to the screen's whole pixels as it moves.
///
/// What lands on them as it paints ([onScreenPixels]), as an avatar does,
/// reads where it stands in the window then. A layer that only moves paints
/// none of what it holds, which would stand between two pixels from then on,
/// softer. So while it moves by other than whole pixels, as under a strip
/// that slides down, it's drawn with what's around it, in the same frame, as
/// it would be with no layer; and once a frame draws it where it stood, it
/// has its layer again. On the phone, where nothing lands on them
/// ([screenRatioOf]), it keeps its layer throughout.
class OwnLayer extends StatelessWidget {
  const OwnLayer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ratio = screenRatioOf(context);
    return _Place(
      ratio: ratio,
      child: _Layer(ratio: ratio, child: child),
    );
  }
}

/// Where a box starts between the screen's pixels, and how far it's zoomed:
/// what [onScreenPixels] reads of its place, whichever pixel that is.
@immutable
class _Phase {
  const _Phase(this.x, this.y, this.scale);

  /// [object]'s on a screen that draws [ratio] pixels a point of the window.
  factory _Phase.of(RenderObject object, double ratio) {
    final toWindow = object.getTransformTo(null);
    final at = MatrixUtils.transformPoint(toWindow, Offset.zero) * ratio;
    return _Phase(at.dx % 1, at.dy % 1, toWindow.getMaxScaleOnAxis());
  }

  final double x;
  final double y;
  final double scale;

  /// Whether what's drawn at [other] lands on the same pixels here.
  bool sameAs(_Phase other) =>
      _near(x, other.x) &&
      _near(y, other.y) &&
      (scale - other.scale).abs() < _least;

  /// Less than this of a pixel moves nothing.
  static const _least = 1e-4;

  /// Whether [a] and [b] are one, on a pixel's circle: 0 is as near .9999 as
  /// 0.0001 is.
  static bool _near(double a, double b) {
    final apart = (a - b).abs();
    return !(apart >= _least && 1 - apart >= _least);
  }
}

/// The layer itself, which knows where between the pixels it was painted.
class _Layer extends SingleChildRenderObjectWidget {
  const _Layer({required this.ratio, required super.child});

  final double? ratio;

  @override
  _RenderLayer createRenderObject(BuildContext context) => _RenderLayer(ratio);

  @override
  void updateRenderObject(BuildContext context, _RenderLayer renderObject) =>
      renderObject.ratio = ratio;
}

class _RenderLayer extends RenderRepaintBoundary {
  _RenderLayer(this._ratio);

  double? _ratio;
  set ratio(double? value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsPaint();
  }

  /// Where it was painted last; null before it was, and once it's to be
  /// painted again wherever it stands.
  _Phase? painted;

  @override
  void paint(PaintingContext context, Offset offset) {
    painted = switch (_ratio) {
      final ratio? => _Phase.of(this, ratio),
      null => null,
    };
    super.paint(context, offset);
  }
}

/// Holds the [_Layer], and is painted with what's around it, as it moves
/// among it: there it draws the layer as it stands, or, once that was painted
/// elsewhere between the pixels, what the layer holds.
class _Place extends SingleChildRenderObjectWidget {
  const _Place({required this.ratio, required super.child});

  final double? ratio;

  @override
  _RenderPlace createRenderObject(BuildContext context) => _RenderPlace(ratio);

  @override
  void updateRenderObject(BuildContext context, _RenderPlace renderObject) =>
      renderObject.ratio = ratio;
}

class _RenderPlace extends RenderProxyBox {
  _RenderPlace(this._ratio);

  double? _ratio;
  set ratio(double? value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsPaint();
  }

  /// Whether its layer is asked to be painted once this frame is over.
  var _asked = false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer = child as _RenderLayer?;
    if (layer == null) return;
    final held = layer.child;
    final painted = layer.painted;
    final ratio = _ratio;
    if (held == null ||
        painted == null ||
        ratio == null ||
        painted.sameAs(_Phase.of(layer, ratio))) {
      return super.paint(context, offset);
    }
    context.paintChild(held, offset);
    if (_asked) return;
    _asked = true;
    // Nothing can be marked while the window paints.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _asked = false;
      if (!attached || child != layer) return;
      // It's painted where it stands in the next frame, moved again or not.
      layer
        ..painted = null
        ..markNeedsPaint();
      markNeedsPaint();
    });
  }
}
