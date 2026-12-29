import 'dart:io' show ZLibCodec;
import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

/// Pixels to paint a PNG on: rectangles, square or rounded, in colours, as
/// the tests paint their fixtures.
class Pixels {
  Pixels(this.width, this.height) : _rgba = Uint8List(width * height * 4);

  final int width;
  final int height;
  final Uint8List _rgba;

  /// Paints [rect] in [color], its corners rounded by [radius], over what
  /// is there, as its colour's alpha lets it through.
  void fill(Rect rect, Color color, {double radius = 0}) {
    final left = rect.left.floor().clamp(0, width);
    final right = rect.right.ceil().clamp(0, width);
    final top = rect.top.floor().clamp(0, height);
    final bottom = rect.bottom.ceil().clamp(0, height);
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        if (radius > 0 && !_inside(rect, radius, x + .5, y + .5)) continue;
        final at = (y * width + x) * 4;
        final a = color.a;
        _rgba[at] = _mix(_rgba[at], color.r, a);
        _rgba[at + 1] = _mix(_rgba[at + 1], color.g, a);
        _rgba[at + 2] = _mix(_rgba[at + 2], color.b, a);
        _rgba[at + 3] = 255;
      }
    }
  }

  /// Paints [rect] as a lens sees something: its light and its colours move
  /// from place to place, and no two pixels side by side are quite alike.
  void photograph(Rect rect) {
    var noise = 1;
    for (var y = rect.top.floor(); y < rect.bottom; y++) {
      for (var x = rect.left.floor(); x < rect.right; x++) {
        noise = (noise * 1103515245 + 12345) & 0x7FFFFFFF;
        final light = 40 + (y * 120) ~/ height + (noise >> 16) % 12;
        final at = (y * width + x) * 4;
        _rgba[at] = light + (x * 80) ~/ width;
        _rgba[at + 1] = light + 20;
        _rgba[at + 2] = light + 80 - (x * 80) ~/ width;
        _rgba[at + 3] = 255;
      }
    }
  }

  /// The pixels as they are, four bytes each: red, green, blue and alpha.
  Uint8List get rgba => _rgba.asUnmodifiableView();

  static int _mix(int under, double over, double alpha) =>
      (under * (1 - alpha) + over * 255 * alpha).round().clamp(0, 255);

  static bool _inside(Rect rect, double radius, double x, double y) {
    final cx = x.clamp(rect.left + radius, rect.right - radius);
    final cy = y.clamp(rect.top + radius, rect.bottom - radius);
    final dx = x - cx;
    final dy = y - cy;
    return dx * dx + dy * dy <= radius * radius;
  }

  /// The pixels as a PNG's bytes.
  Uint8List get png {
    final rows = BytesBuilder();
    for (var y = 0; y < height; y++) {
      rows
        ..addByte(0)
        ..add(Uint8List.sublistView(_rgba, y * width * 4, (y + 1) * width * 4));
    }
    final header = ByteData(13)
      ..setUint32(0, width)
      ..setUint32(4, height)
      ..setUint8(8, 8)
      ..setUint8(9, 6);
    return (BytesBuilder()
          ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
          ..add(_chunk('IHDR', header.buffer.asUint8List()))
          ..add(_chunk('IDAT', ZLibCodec().encode(rows.takeBytes())))
          ..add(_chunk('IEND', const [])))
        .takeBytes();
  }

  /// The pixels as a BMP's bytes, as Windows' clipboard holds a bitmap and
  /// pasteboard hands it over: 24 bits a pixel, with no alpha, its rows
  /// from the bottom up.
  Uint8List get bmp {
    final row = (width * 3 + 3) & ~3;
    final size = 54 + row * height;
    final data = ByteData(size)
      ..setUint8(0, 0x42)
      ..setUint8(1, 0x4D)
      ..setUint32(2, size, Endian.little)
      ..setUint32(10, 54, Endian.little)
      ..setUint32(14, 40, Endian.little)
      ..setInt32(18, width, Endian.little)
      ..setInt32(22, height, Endian.little)
      ..setUint16(26, 1, Endian.little)
      ..setUint16(28, 24, Endian.little)
      ..setUint32(34, row * height, Endian.little);
    for (var y = 0; y < height; y++) {
      final at = 54 + (height - 1 - y) * row;
      for (var x = 0; x < width; x++) {
        final from = (y * width + x) * 4;
        data
          ..setUint8(at + x * 3, _rgba[from + 2])
          ..setUint8(at + x * 3 + 1, _rgba[from + 1])
          ..setUint8(at + x * 3 + 2, _rgba[from]);
      }
    }
    return data.buffer.asUint8List();
  }

  static Uint8List _chunk(String type, List<int> data) {
    final typed = [...type.codeUnits, ...data];
    final length = ByteData(4)..setUint32(0, data.length);
    final crc = ByteData(4)..setUint32(0, _crc32(typed));
    return (BytesBuilder()
          ..add(length.buffer.asUint8List())
          ..add(typed)
          ..add(crc.buffer.asUint8List()))
        .takeBytes();
  }

  static final _table = [
    for (var n = 0; n < 256; n++)
      List.generate(
        8,
        (_) => 0,
      ).fold<int>(n, (c, _) => c & 1 == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1),
  ];

  static int _crc32(List<int> bytes) {
    var crc = 0xFFFFFFFF;
    for (final byte in bytes) {
      crc = _table[(crc ^ byte) & 0xFF] ^ (crc >> 8);
    }
    return crc ^ 0xFFFFFFFF;
  }
}
