import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../model/phone_platform.dart' show isPhone;

/// What [painter] draws, kept as an image of the screen's own pixels for as
/// long as it draws the same there, so that a frame draws that one image
/// again, with no layer of its own, whatever layers [painter] cuts its
/// drawing with (A428). Under a web view, whose page is a texture, each
/// frame draws what stands over it again, and a layer took the phone's
/// raster a second pass a frame.
///
/// The image is made again once [painter] repaints, or another one draws
/// otherwise ([CustomPainter.shouldRepaint]), as [CustomPaint] paints again;
/// once its box lays out at another size; and once its box comes to stand
/// at another scale of the screen's pixels, or at another fraction of a
/// pixel, as a working avatar does as it rises. A scale that an ancestor's
/// layer turns without painting it again, as a float that grows from its
/// corner under the window's zoom does, is looked at again as the frame it
/// painted in and the next are drawn, and while it keeps turning, its
/// image made anew at the scale it then stands at, so that it rests as
/// sharp as its drawing painted itself. It is made where its box
/// stands, to the fraction, and drawn on the screen's whole pixels, one
/// image's pixel on each of the screen's, so that it shows what [painter]
/// draws there, to the pixel. What moves it without painting it again, as
/// a list's scroll moves the rows it has painted, draws it on the nearest
/// whole pixel, as sharp.
///
/// While it's [moving], an image would be drawn once and thrown away: on the
/// desktop [painter] draws itself instead, and on the phone, where the image
/// is what spares a page's scroll its layers, each step makes its own, with
/// no look at its scale in between, as the next step takes the scale it then
/// stands at (A623).
///
/// It sizes as a [CustomPaint] with no child does, and takes taps as
/// [painter]'s [CustomPainter.hitTest] has it.
class KeptPaint extends LeafRenderObjectWidget {
  const KeptPaint({
    super.key,
    required this.painter,
    this.reach = 0,
    this.moving = false,
  });

  final CustomPainter painter;

  /// How far [painter] draws past its box on each side, in points, which
  /// its image keeps too, as a quiet avatar's dashed ring does.
  final double reach;

  /// Whether [painter] draws otherwise at each step of a loop, as a working
  /// avatar's face does.
  final bool moving;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderKeptPaint(painter: painter, reach: reach, moving: moving);

  @override
  void updateRenderObject(BuildContext context, RenderKeptPaint renderObject) {
    renderObject
      ..painter = painter
      ..reach = reach
      ..moving = moving;
  }
}

/// [KeptPaint]'s box.
class RenderKeptPaint extends RenderBox {
  RenderKeptPaint({
    required this._painter,
    required this._reach,
    required this._moving,
  });

  CustomPainter _painter;

  /// What it draws; one that draws otherwise than the last makes its image
  /// again.
  CustomPainter get painter => _painter;
  set painter(CustomPainter value) {
    if (identical(value, _painter)) return;
    final old = _painter;
    _painter = value;
    if (attached) {
      old.removeListener(_drawAgain);
      value.addListener(_drawAgain);
    }
    if (value.runtimeType != old.runtimeType || value.shouldRepaint(old)) {
      _drawAgain();
    }
  }

  double _reach;
  set reach(double value) {
    if (value == _reach) return;
    _reach = value;
    _drawAgain();
  }

  bool _moving;
  set moving(bool value) {
    if (value == _moving) return;
    _moving = value;
    _drawAgain();
  }

  /// What [painter] drew, and what it was drawn for: the screen's pixels a
  /// point of its box, how far into a pixel its drawing began, reach
  /// included, and its box's size.
  ui.Image? _image;
  ({double scale, Offset into, Size size})? _drawnFor;

  /// Whether [painter] draws otherwise than its image.
  var _stale = true;

  void _drawAgain() {
    _stale = true;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _painter.addListener(_drawAgain);
  }

  @override
  void detach() {
    _painter.removeListener(_drawAgain);
    super.detach();
  }

  @override
  void dispose() {
    _image?.dispose();
    _image = null;
    super.dispose();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(Size.zero);

  @override
  bool hitTestSelf(Offset position) => _painter.hitTest(position) ?? true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_moving && !isPhone(defaultTargetPlatform)) {
      _drawItself(context.canvas, offset);
      return;
    }
    final ratio = _ratio;
    final toWindow = getTransformTo(null);
    final scale = _scaleOn(toWindow) * ratio;
    if (!scale.isFinite || scale <= 0 || size.isEmpty) return;
    final reach = Offset(_reach, _reach);
    // Where its drawing begins on the screen, in its pixels.
    final begins = MatrixUtils.transformPoint(toWindow, -reach) * ratio;
    final into = Offset(
      begins.dx - begins.dx.floorToDouble(),
      begins.dy - begins.dy.floorToDouble(),
    );
    final drawnFor = (scale: scale, into: into, size: size);
    if (_stale || _image == null || drawnFor != _drawnFor) {
      _make(drawnFor);
    }
    final image = _image!;
    context.canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      offset - reach - into / scale &
          Size(image.width / scale, image.height / scale),
      Paint()..filterQuality = FilterQuality.none,
    );
    if (!_moving) _watchScale();
  }

  /// Has [painter] draw at [offset] with no image, and lets go of the one
  /// from before it moved.
  void _drawItself(Canvas canvas, Offset offset) {
    _image?.dispose();
    _image = null;
    _drawnFor = null;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _painter.paint(canvas, size);
    canvas.restore();
  }

  /// The screen's pixels a point of the window.
  double get _ratio {
    final root = owner?.rootNode;
    return root is RenderView ? root.configuration.devicePixelRatio : 1.0;
  }

  /// The scale of the screen's points [toWindow] gives its box, in x or y,
  /// whichever more. Its z, which a float growing from its corner, or the
  /// window's zoom, keeps at 1, tells nothing of what the screen shows.
  static double _scaleOn(Matrix4 toWindow) {
    final m = toWindow.storage;
    return math.max(
      math.sqrt(m[0] * m[0] + m[1] * m[1] + m[2] * m[2]),
      math.sqrt(m[4] * m[4] + m[5] * m[5] + m[6] * m[6]),
    );
  }

  /// Whether a frame's end looks again at the scale its box stands at
  /// ([_watchScale]), and how many have found it at its image's since it
  /// last painted.
  var _watching = false;
  var _stillFor = 0;

  /// Looks again at the scale its box stands at as this frame and the next
  /// are drawn: an ancestor's layer can turn it with no paint of its own,
  /// as a float growing from its corner does over a repaint boundary, which
  /// keeps what it painted. Once its box stands at another scale than its
  /// image was made at, it paints again, which makes its image anew and
  /// looks again; once two frames have found it at its image's, it looks no
  /// more.
  void _watchScale() {
    _stillFor = 0;
    if (_watching) return;
    _watching = true;
    _lookAtScale();
  }

  void _lookAtScale() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final drawnFor = _drawnFor;
      if (!attached || drawnFor == null) {
        _watching = false;
      } else if (_scaleOn(getTransformTo(null)) * _ratio != drawnFor.scale) {
        _watching = false;
        markNeedsPaint();
      } else if (++_stillFor < 2) {
        _lookAtScale();
      } else {
        _watching = false;
      }
    }, debugLabel: 'KeptPaint.watchScale');
  }

  /// Draws [painter] into its image as its box stands on the screen, as
  /// [drawnFor] has it.
  void _make(({double scale, Offset into, Size size}) drawnFor) {
    final (:scale, :into, :size) = drawnFor;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..translate(into.dx, into.dy)
      ..scale(scale)
      ..translate(_reach, _reach);
    _painter.paint(canvas, size);
    final picture = recorder.endRecording();
    _image?.dispose();
    _image = picture.toImageSync(
      ((size.width + 2 * _reach) * scale + into.dx).ceil(),
      ((size.height + 2 * _reach) * scale + into.dy).ceil(),
    );
    picture.dispose();
    _drawnFor = drawnFor;
    _stale = false;
  }
}
