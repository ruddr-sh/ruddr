import 'dart:typed_data';
import 'dart:ui' show Size;

/// The size [bytes], an image the server takes, says it is, in pixels, from
/// its header: a PNG's, a JPEG's, a GIF's or a WebP's; null for others.
Size? imageSizeOf(Uint8List bytes) {
  Size? sized(int width, int height) => width > 0 && height > 0
      ? Size(width.toDouble(), height.toDouble())
      : null;
  int at(int index) => index < bytes.length ? bytes[index] : 0;
  bool says(String text, int index) {
    for (var i = 0; i < text.length; i++) {
      if (at(index + i) != text.codeUnitAt(i)) return false;
    }
    return true;
  }

  int big(int index) =>
      at(index) << 24 |
      at(index + 1) << 16 |
      at(index + 2) << 8 |
      at(index + 3);

  if (at(0) == 0x89 && says('PNG\r\n\x1A\n', 1) && says('IHDR', 12)) {
    return sized(big(16), big(20));
  }
  if (says('GIF8', 0) && bytes.length >= 10) {
    return sized(at(6) | at(7) << 8, at(8) | at(9) << 8);
  }
  if (says('RIFF', 0) && says('WEBP', 8) && bytes.length >= 30) {
    if (says('VP8 ', 12)) {
      return sized(
        (at(26) | at(27) << 8) & 0x3fff,
        (at(28) | at(29) << 8) & 0x3fff,
      );
    }
    if (says('VP8L', 12)) {
      final bits = at(21) | at(22) << 8 | at(23) << 16 | at(24) << 24;
      return sized((bits & 0x3fff) + 1, (bits >> 14 & 0x3fff) + 1);
    }
    if (says('VP8X', 12)) {
      return sized(
        (at(24) | at(25) << 8 | at(26) << 16) + 1,
        (at(27) | at(28) << 8 | at(29) << 16) + 1,
      );
    }
    return null;
  }
  if (at(0) == 0xFF && at(1) == 0xD8) {
    // A JPEG's frame header names its size, after the segments before it.
    for (final (:marker, :from, to: _) in jpegSegments(bytes)) {
      final frame =
          marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (frame) {
        return sized(
          at(from + 7) << 8 | at(from + 8),
          at(from + 5) << 8 | at(from + 6),
        );
      }
    }
  }
  return null;
}

/// The segments of [jpeg] in their order, each by its marker and where it
/// stands, a scan with the pixels coded after its header. The last is its
/// picture's end, [jpegEnd], whatever a phone puts after that, or, in one cut
/// short, the last that begins in it.
Iterable<({int marker, int from, int to})> jpegSegments(Uint8List jpeg) sync* {
  var at = 2;
  while (at + 1 < jpeg.length && jpeg[at] == 0xFF) {
    final marker = jpeg[at + 1];
    if (marker == 0xFF) {
      at++;
      continue;
    }
    if (marker == jpegEnd) {
      yield (marker: marker, from: at, to: at + 2);
      return;
    }
    if (at + 3 >= jpeg.length) return;
    var to = at + 2 + (jpeg[at + 2] << 8 | jpeg[at + 3]);
    if (marker == _scan) to = _scanEnd(jpeg, to);
    yield (marker: marker, from: at, to: to);
    at = to;
  }
}

const _scan = 0xDA;

/// The marker a JPEG's picture ends with.
const jpegEnd = 0xD9;

/// Where the pixels coded from [at] in [jpeg] end: at the next marker, as
/// an 0xFF among them is followed by a 0, or restarts them.
int _scanEnd(Uint8List jpeg, int at) {
  var end = jpeg.indexOf(0xFF, at);
  while (end >= 0 && end + 1 < jpeg.length) {
    final next = jpeg[end + 1];
    if (next != 0 && (next < 0xD0 || next > 0xD7)) return end;
    end = jpeg.indexOf(0xFF, end + 2);
  }
  return jpeg.length;
}
