import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// What the window last drew of a part of it, kept to draw in its place
// again (L195): a kept page's view, back in its chat, paints a few frames
// after it shows, and its shot stands there until it does.

/// What the window drew of a box as it last painted: its pixels, at the
/// screen's, and where they stand in the box, on the screen's whole pixels.
class WindowShot {
  WindowShot._(this.image, this.rect);

  final ui.Image image;

  /// Where [image] stands in the box it was taken of, in the box's points.
  final Rect rect;

  /// Another handle on it, which keeps its pixels until it's let go itself,
  /// whatever lets this one go.
  WindowShot clone() => WindowShot._(image.clone(), rect);

  void dispose() => image.dispose();
}

/// The window, [child], as it can be shot: [WindowShots.shoot] gives what
/// it last drew where a box in it stands.
class WindowShots extends SingleChildRenderObjectWidget {
  const WindowShots({super.key, super.child});

  /// What the window last drew where [box] stands, or the part [within] it,
  /// in the box's points, at the screen's pixels, with everything over it:
  /// none outside a [WindowShots], or before it first painted. Taken at
  /// once, from what is on the screen, so that a box about to go still
  /// holds it.
  static WindowShot? shoot(RenderBox box, {Rect? within}) {
    RenderObject? above = box.parent;
    while (above != null && above is! _RenderWindowShots) {
      above = above.parent;
    }
    return (above as _RenderWindowShots?)?._shoot(box, within);
  }

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWindowShots(View.of(context).devicePixelRatio);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderWindowShots).ratio = View.of(
      context,
    ).devicePixelRatio;
  }
}

class _RenderWindowShots extends RenderRepaintBoundary {
  _RenderWindowShots(this.ratio);

  /// The screen's pixels a point, under no zoom.
  double ratio;

  WindowShot? _shoot(RenderBox box, Rect? within) {
    final drawn = layer;
    if (drawn is! OffsetLayer || !box.attached || !box.hasSize) return null;
    final toBox = box.getTransformTo(this);
    final here = MatrixUtils.transformRect(
      toBox,
      within ?? Offset.zero & box.size,
    );
    // Out to the screen's whole pixels, for each of the shot's to land on
    // one of them.
    final pixels = Rect.fromLTRB(
      (here.left * ratio).floorToDouble(),
      (here.top * ratio).floorToDouble(),
      (here.right * ratio).ceilToDouble(),
      (here.bottom * ratio).ceilToDouble(),
    );
    if (pixels.isEmpty) return null;
    final bounds = Rect.fromLTRB(
      pixels.left / ratio,
      pixels.top / ratio,
      pixels.right / ratio,
      pixels.bottom / ratio,
    );
    final fromBox = Matrix4.tryInvert(toBox);
    if (fromBox == null) return null;
    return WindowShot._(
      drawn.toImageSync(bounds, pixelRatio: ratio),
      MatrixUtils.transformRect(fromBox, bounds),
    );
  }
}

/// Draws [shot] where it was taken, in the box it was taken of, pixel for
/// pixel.
class WindowShotView extends LeafRenderObjectWidget {
  const WindowShotView({super.key, required this.shot});

  final WindowShot shot;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWindowShot(shot);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderWindowShot).shot = shot;
  }
}

class _RenderWindowShot extends RenderBox {
  _RenderWindowShot(this._shot);

  WindowShot _shot;
  set shot(WindowShot value) {
    if (identical(value, _shot)) return;
    _shot = value;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final image = _shot.image;
    context.canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      _shot.rect.shift(offset),
      Paint()..filterQuality = FilterQuality.none,
    );
  }
}
