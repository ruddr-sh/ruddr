import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The folder a run writes its captures to, from
/// `flutter test --dart-define=CAPTURES_DIR=<folder>`, relative to this
/// package. A run without it takes every capture and writes none.
const capturesDir = String.fromEnvironment('CAPTURES_DIR');

/// The size of the design pages' desktop drawings.
const desktopDrawing = Size(1280, 800);

/// A desktop window wider than the drawing by the room a chat's head keeps
/// for the Code door, its icon and widest count with its gap, 65 as the
/// head measures it (A131's room for every kind of door; A156's answer A):
/// where a head that kept one line beside the side panel before the Code
/// door keeps it still.
const desktopWithCodeRoom = Size(1280 + 65, 800);

/// Sizes the test's window as a desktop drawing, at one pixel per point, until
/// the test ends.
void setDesktopDrawingSize(WidgetTester tester) {
  tester.view.physicalSize = desktopDrawing;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Paints the test's window as the app paints it, and writes it as
/// `<CAPTURES_DIR>/<name>.png` when the run names a captures folder: only
/// then is it encoded as a PNG, which costs several times its paint (A216).
///
/// Returns the size of the capture, in pixels.
Future<Size> captureWindow(WidgetTester tester, String name) async {
  final capture = await _paint(
    tester,
    (image) async => (
      size: Size(image.width.toDouble(), image.height.toDouble()),
      png: capturesDir.isEmpty
          ? null
          : await image.toByteData(format: ui.ImageByteFormat.png),
    ),
  );
  if (capture.png case final png?) {
    File('$capturesDir/$name.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png.buffer.asUint8List());
  }
  return capture.size;
}

/// Paints the test's window as the app paints it, as [captureWindow] does,
/// and returns its pixels.
Future<PaintedWindow> paintWindow(WidgetTester tester) => _paint(
  tester,
  (image) async => PaintedWindow._(
    (await image.toByteData())!,
    image.width,
    tester.view.devicePixelRatio,
  ),
);

/// The test's window as it was painted, by its pixels.
class PaintedWindow {
  PaintedWindow._(this._rgba, this._width, this._ratio);

  final ByteData _rgba;
  final int _width;
  final double _ratio;

  /// The colour of the pixel at [point], in the window's points.
  Color at(Offset point) {
    final pixel =
        ((point.dy * _ratio).floor() * _width + (point.dx * _ratio).floor()) *
        4;
    return Color.fromARGB(
      _rgba.getUint8(pixel + 3),
      _rgba.getUint8(pixel),
      _rgba.getUint8(pixel + 1),
      _rgba.getUint8(pixel + 2),
    );
  }
}

/// Paints the test's window as the app paints it, its shadows blurred, and
/// returns what [read] reads from the image.
Future<T> _paint<T>(
  WidgetTester tester,
  Future<T> Function(ui.Image image) read,
) async {
  final view = tester.binding.renderViews.single;
  // Tests paint shadows without their blur; a capture paints them blurred.
  final shadowsWereOff = debugDisableShadows;
  debugDisableShadows = false;
  try {
    _repaint(view);
    await tester.pump();
    final painted = await tester.runAsync(() async {
      final image = await (view.debugLayer! as OffsetLayer).toImage(
        view.paintBounds,
      );
      try {
        return await read(image);
      } finally {
        image.dispose();
      }
    });
    return painted as T;
  } finally {
    debugDisableShadows = shadowsWereOff;
    _repaint(view);
    await tester.pump();
  }
}

void _repaint(RenderObject object) {
  object.markNeedsPaint();
  object.visitChildren(_repaint);
}
