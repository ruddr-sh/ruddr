import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A page whose whole window is [light] in the light, and [dark] in the
/// dark, as `prefers-color-scheme` says.
String pageIn({required String light, required String dark}) =>
    '''<!doctype html>
<title>Pictured</title>
<style>
  html { background: $light; }
  @media (prefers-color-scheme: dark) { html { background: $dark; } }
</style>
''';

/// The bytes [data] holds.
Uint8List bytesOf(ByteData data) =>
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

/// [webp]'s width and height.
(int, int) sizeOf(Uint8List webp) {
  final image = img.decodeWebP(webp)!;
  return (image.width, image.height);
}

/// The colour [webp] shows at its middle: the nearest of white, black,
/// yellow and blue.
String colourOf(Uint8List webp) {
  final image = img.decodeWebP(webp)!;
  return _nearest(image.getPixel(image.width ~/ 2, image.height ~/ 2));
}

/// The colour [webp] shows at its top left corner, where a page's ground
/// shows through its margin: the nearest of white, black, yellow and blue.
String groundOf(Uint8List webp) =>
    _nearest(img.decodeWebP(webp)!.getPixel(2, 2));

String _nearest(img.Pixel pixel) {
  const named = {
    'white': (255, 255, 255),
    'black': (0, 0, 0),
    'yellow': (255, 255, 0),
    'blue': (0, 0, 255),
  };
  int distance((int, int, int) colour) {
    final (r, g, b) = colour;
    return (pixel.r - r).abs().toInt() +
        (pixel.g - g).abs().toInt() +
        (pixel.b - b).abs().toInt();
  }

  return named.entries
      .reduce((a, b) => distance(a.value) <= distance(b.value) ? a : b)
      .key;
}

/// [png]'s width and height.
(int, int) pngSizeOf(Uint8List png) {
  final image = img.decodePng(png)!;
  return (image.width, image.height);
}

/// The colour [png] shows at its pixel [x], [y]: the nearest of white,
/// black, red, green, blue and yellow.
String pngColourAt(Uint8List png, int x, int y) {
  final pixel = img.decodePng(png)!.getPixel(x, y);
  const named = {
    'white': (255, 255, 255),
    'black': (0, 0, 0),
    'red': (255, 0, 0),
    'green': (0, 255, 0),
    'blue': (0, 0, 255),
    'yellow': (255, 255, 0),
  };
  int distance((int, int, int) colour) {
    final (r, g, b) = colour;
    return (pixel.r - r).abs().toInt() +
        (pixel.g - g).abs().toInt() +
        (pixel.b - b).abs().toInt();
  }

  return named.entries
      .reduce((a, b) => distance(a.value) <= distance(b.value) ? a : b)
      .key;
}
