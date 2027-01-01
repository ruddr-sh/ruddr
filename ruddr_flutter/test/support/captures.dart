import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart';
import 'package:test_api/hooks.dart' show TestHandle;

/// The folder a run writes its captures to, from
/// `flutter test --dart-define=CAPTURES_DIR=<folder>`, relative to this
/// package. A run without it takes every capture and writes none.
const capturesDir = String.fromEnvironment('CAPTURES_DIR');

/// The folder this run writes its captures to: [capturesDir], unless a
/// test of the captures themselves names another, and none when empty.
String capturesFolder = capturesDir;

/// Writes [png] as `<name>.png` in [capturesFolder], and beside it
/// `<name>.json`, where it came from: the commit the run's checkout stands
/// at and whether its tree had changes, the full name of the test that drew
/// it, its [size] in logical pixels with the [pixelRatio] it was drawn at,
/// and its [theme], `light` or `dark`. `ruddr page capture` keeps the
/// record, and `ruddr page check` draws its As built at that size and
/// theme (fidelity/p1 A; L302, S299). Writes nothing when the run names no
/// folder.
void writeCapture(
  String name,
  List<int> png, {
  required Size size,
  required double pixelRatio,
  required Brightness theme,
}) {
  if (capturesFolder.isEmpty) return;
  File('$capturesFolder/$name.png')
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(png);
  File('$capturesFolder/$name.json').writeAsStringSync(
    jsonEncode({
      'commit': _checkout.commit,
      'changed': _checkout.changed,
      'test': TestHandle.current.name,
      'width': size.width,
      'height': size.height,
      'pixelRatio': pixelRatio,
      'theme': theme.name,
    }),
  );
}

/// The commit the run's checkout stands at, and whether its tree had
/// changes, untracked files among them, read once a run.
final ({String commit, bool changed}) _checkout = (
  commit: _git(['rev-parse', 'HEAD']).trim(),
  changed: _git(['status', '--porcelain']).isNotEmpty,
);

String _git(List<String> arguments) {
  final run = Process.runSync('git', arguments);
  if (run.exitCode != 0) {
    throw StateError('A capture needs its checkout: ${run.stderr}');
  }
  return run.stdout as String;
}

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
/// [writeCapture] does when the run names a captures folder: only then is
/// it encoded as a PNG, which costs several times its paint (A216).
///
/// Returns the size of the capture, in pixels.
Future<Size> captureWindow(WidgetTester tester, String name) async {
  final capture = await _paint(
    tester,
    (image) async => (
      size: Size(image.width.toDouble(), image.height.toDouble()),
      png: capturesFolder.isEmpty
          ? null
          : await image.toByteData(format: ui.ImageByteFormat.png),
    ),
  );
  if (capture.png case final png?) {
    // In the app's own points: a desktop's window draws them 10% bigger
    // (`Shell.zoom`), so a drawing in the kit's sizes is shot at that ratio.
    final ratio = tester.view.devicePixelRatio * _zoomOf(tester);
    writeCapture(
      name,
      png.buffer.asUint8List(),
      size: tester.view.physicalSize / ratio,
      pixelRatio: ratio,
      theme: _themeOf(tester),
    );
  }
  return capture.size;
}

/// Paints the part of the test's window that [finder]'s one widget
/// covers, out to whole pixels, as the app paints it, and writes it as
/// [writeCapture] does when the run names a captures folder, encoded only
/// then (A216): a surface alone, as a design page's kit draws it (L305).
///
/// Returns the size of the capture, in pixels.
Future<Size> captureElement(WidgetTester tester, Finder finder, String name) =>
    _captureWithin(
      tester,
      windowRectOf(tester, finder),
      Zoom.factorOf(tester.element(finder)),
      name,
    );

/// Where [finder]'s one widget stands in the window: a box's own rect, or,
/// for a list that scrolls in slivers, as the list of chats, where its rows
/// draw.
Rect windowRectOf(WidgetTester tester, Finder finder) =>
    switch (tester.renderObject(finder)) {
      final RenderSliver list => MatrixUtils.transformRect(
        list.getTransformTo(null),
        Rect.fromLTWH(
          0,
          0,
          list.constraints.crossAxisExtent,
          list.geometry!.paintExtent,
        ),
      ),
      _ => tester.getRect(finder),
    };

/// Paints the part of the test's window that [area] covers, in the
/// window's points, out to whole pixels, as [captureElement] paints a
/// widget's: a stage of a design page that no one widget spans, as the
/// chat and its side panel beside it (design page 73's).
///
/// Returns the size of the capture, in pixels.
Future<Size> captureArea(WidgetTester tester, Rect area, String name) =>
    _captureWithin(tester, area, _zoomOf(tester), name);

/// Paints [rect] of the test's window, in its points, the app drawing
/// them [zoom] times their size, as [captureElement] says.
Future<Size> _captureWithin(
  WidgetTester tester,
  Rect rect,
  double zoom,
  String name,
) async {
  final device = tester.view.devicePixelRatio;
  // Out to whole pixels, an edge a rounding error past one kept on it, as
  // 220.00000000000003 under a zoom of 1.1.
  double outward(double edge, {required bool up}) {
    final nearest = edge.roundToDouble();
    if ((edge - nearest).abs() < 1e-6) return nearest;
    return up ? edge.ceilToDouble() : edge.floorToDouble();
  }

  final pixels = Rect.fromLTRB(
    outward(rect.left * device, up: false),
    outward(rect.top * device, up: false),
    outward(rect.right * device, up: true),
    outward(rect.bottom * device, up: true),
  );
  // In the surface's own points, as its zoom draws them (`Shell.zoom`).
  final ratio = device * zoom;
  final png = await _paint(
    tester,
    (image) async => capturesFolder.isEmpty
        ? null
        : await image.toByteData(format: ui.ImageByteFormat.png),
    within: pixels,
  );
  if (png != null) {
    writeCapture(
      name,
      png.buffer.asUint8List(),
      size: pixels.size / ratio,
      pixelRatio: ratio,
      theme: _themeOf(tester),
    );
  }
  return pixels.size;
}

/// How many times their size the app draws its points in the window: its
/// outermost [Zoom]'s factor, the desktop's `Shell.zoom`; 1 under none.
double _zoomOf(WidgetTester tester) =>
    tester.widgetList<Zoom>(find.byType(Zoom)).firstOrNull?.factor ?? 1;

/// The theme the window is painted in: the brightness of its outermost
/// [Theme], the app's; with none, Flutter's own fallback theme's, as
/// [Theme.of] gives.
Brightness _themeOf(WidgetTester tester) {
  final themes = find.byType(Theme, skipOffstage: false).evaluate();
  return themes.isEmpty
      ? ThemeData.fallback().brightness
      : (themes.first.widget as Theme).data.brightness;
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

  /// Whether every pixel stands opaque, nothing under the window showing
  /// through.
  bool get opaque {
    for (var alpha = 3; alpha < _rgba.lengthInBytes; alpha += 4) {
      if (_rgba.getUint8(alpha) != 255) return false;
    }
    return true;
  }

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

  /// The colour of each of the screen's pixels in [area], in the window's
  /// points, row by row, from its top left one.
  List<Color> within(Rect area) {
    Color pixel(int x, int y) {
      final at = (y * _width + x) * 4;
      return Color.fromARGB(
        _rgba.getUint8(at + 3),
        _rgba.getUint8(at),
        _rgba.getUint8(at + 1),
        _rgba.getUint8(at + 2),
      );
    }

    return [
      for (var y = (area.top * _ratio).floor(); y < area.bottom * _ratio; y++)
        for (var x = (area.left * _ratio).floor(); x < area.right * _ratio; x++)
          pixel(x, y),
    ];
  }
}

/// How far apart [one] and [other] are, pixel by pixel, in the largest of
/// their four channels' differences, in levels from 0 to 255: 0 when every
/// pixel is the same.
int pixelsApart(List<Color> one, List<Color> other) {
  if (one.length != other.length) return 255;
  var apart = 0;
  for (var i = 0; i < one.length; i++) {
    for (final (a, b) in [
      (one[i].a, other[i].a),
      (one[i].r, other[i].r),
      (one[i].g, other[i].g),
      (one[i].b, other[i].b),
    ]) {
      apart = math.max(apart, ((a - b).abs() * 255).round());
    }
  }
  return apart;
}

/// The test's window as its layers stand, read with no paint of its own:
/// what its frames left there, as a layer kept from an earlier frame, which
/// [paintWindow], painting everything again first, makes anew.
Future<PaintedWindow> windowAsItStands(WidgetTester tester) async {
  final view = tester.binding.renderViews.single;
  final read = await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      view.paintBounds,
    );
    try {
      return PaintedWindow._(
        (await image.toByteData())!,
        image.width,
        tester.view.devicePixelRatio,
      );
    } finally {
      image.dispose();
    }
  });
  return read!;
}

/// Paints the test's window as the app paints it, its shadows blurred, the
/// part [within], in pixels, when given, and returns what [read] reads from
/// the image.
Future<T> _paint<T>(
  WidgetTester tester,
  Future<T> Function(ui.Image image) read, {
  Rect? within,
}) async {
  final view = tester.binding.renderViews.single;
  // Tests paint shadows without their blur; a capture paints them blurred.
  final shadowsWereOff = debugDisableShadows;
  debugDisableShadows = false;
  try {
    _repaint(view);
    await tester.pump();
    final painted = await tester.runAsync(() async {
      final image = await (view.debugLayer! as OffsetLayer).toImage(
        within ?? view.paintBounds,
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
