import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The folder a run writes its captures to, from
/// `flutter test --dart-define=CAPTURES_DIR=<folder>`, relative to this
/// package. A run without it takes every capture and writes none.
const capturesDir = String.fromEnvironment('CAPTURES_DIR');

/// The size of the design pages' desktop drawings.
const desktopDrawing = Size(1280, 800);

/// Sizes the test's window as a desktop drawing, at one pixel per point, until
/// the test ends.
void setDesktopDrawingSize(WidgetTester tester) {
  tester.view.physicalSize = desktopDrawing;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Paints the test's window as the app paints it, and writes it as
/// `<CAPTURES_DIR>/<name>.png` when the run names a captures folder.
///
/// Returns the size of the capture, in pixels.
Future<Size> captureWindow(WidgetTester tester, String name) async {
  final view = tester.binding.renderViews.single;
  // Tests paint shadows without their blur; a capture paints them blurred.
  final shadowsWereOff = debugDisableShadows;
  debugDisableShadows = false;
  try {
    _repaint(view);
    await tester.pump();
    final capture = await tester.runAsync(() async {
      final image = await (view.debugLayer! as OffsetLayer).toImage(
        view.paintBounds,
      );
      try {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        return (
          size: Size(image.width.toDouble(), image.height.toDouble()),
          png: png!,
        );
      } finally {
        image.dispose();
      }
    });
    if (capturesDir.isNotEmpty) {
      File('$capturesDir/$name.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(capture!.png.buffer.asUint8List());
    }
    return capture!.size;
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
