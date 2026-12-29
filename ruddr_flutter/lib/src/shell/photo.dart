import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

// A photo as it goes to an agent: a JPEG with its own pixels, the right way
// up, that says nothing of where or with what it was taken.

/// The quality a photo is drawn again at: at a photo's own pixels, nobody
/// tells it from the photo, in about the room a phone's HEIC takes.
const _quality = 90;

/// [rgba], the pixels of a picture [width] by [height], red first, as a
/// photo's JPEG. Null for one a PNG holds better: words or flat colour, as
/// a screenshot, unless [evenFlat], or anything that lets what's under it
/// through, which a JPEG can't.
Uint8List? photoJpeg(
  Uint8List rgba,
  int width,
  int height, {
  required bool evenFlat,
}) {
  final pixels = Uint32List.sublistView(rgba);
  if (_seeThrough(rgba) || (!evenFlat && _isFlat(pixels, width, height))) {
    return null;
  }
  return img.JpegEncoder(quality: _quality).encode(
    img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      bytesOffset: rgba.offsetInBytes,
      numChannels: 4,
    ),
    // As cameras keep a photo's colours: at half its width and height.
    chroma: img.JpegChroma.yuv420,
  );
}

bool _seeThrough(Uint8List rgba) {
  for (var alpha = 3; alpha < rgba.length; alpha += 4) {
    if (rgba[alpha] != 0xFF) return true;
  }
  return false;
}

/// Whether [pixels] hold words or flat colour, as a screen does, one with a
/// photo over half of it too: two fifths of them stand in long runs of one
/// very colour. What a lens saw has few such runs, its smoothest sky too.
/// Some 300 rows tell, from its top to its foot.
bool _isFlat(Uint32List pixels, int width, int height) {
  final long = min(64, max(1, width ~/ 4));
  final step = max(1, height ~/ 300);
  var inRuns = 0;
  var read = 0;
  for (var row = 0; row < height; row += step) {
    final end = (row + 1) * width;
    var from = row * width;
    for (var at = from + 1; at <= end; at++) {
      if (at < end && pixels[at] == pixels[from]) continue;
      if (at - from >= long) inRuns += at - from;
      from = at;
    }
    read += width;
  }
  return inRuns * 5 >= read * 2;
}

/// The segments of [jpeg] in their order, each by its marker and where it
/// stands, a scan with the pixels coded after its header. The last is its
/// picture's end, [_end], whatever a phone puts after that, or, in one cut
/// short, the last that begins in it.
Iterable<({int marker, int from, int to})> jpegSegments(Uint8List jpeg) sync* {
  var at = 2;
  while (at + 1 < jpeg.length && jpeg[at] == 0xFF) {
    final marker = jpeg[at + 1];
    if (marker == 0xFF) {
      at++;
      continue;
    }
    if (marker == _end) {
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
const _end = 0xD9;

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

/// [jpeg]'s picture as it is, with nothing it says of itself: the place,
/// the camera, the time, a small picture of it, or what a phone puts after
/// it, as the film of a moving photo. What its pixels are read by stays.
/// Null for one that isn't whole, or whose pixels aren't the right way up,
/// which only what it says of itself tells.
Uint8List? uprightJpeg(Uint8List jpeg) {
  final kept = BytesBuilder(copy: false)
    ..add(Uint8List.sublistView(jpeg, 0, 2));
  for (final (:marker, :from, :to) in jpegSegments(jpeg)) {
    if (to > jpeg.length) return null;
    final segment = Uint8List.sublistView(jpeg, from, to);
    if (_turned(marker, segment)) return null;
    if (_isOfItsPixels(marker, segment)) kept.add(_alone(marker, segment));
    if (marker == _end) return kept.takeBytes();
  }
  return null;
}

/// Whether [segment] is what a JPEG's pixels are read by: any but an
/// application's own (APP0 to APP15) and a comment; and of those, JFIF's
/// head, its colours' profile, and Adobe's word on how they're coded.
bool _isOfItsPixels(int marker, Uint8List segment) => switch (marker) {
  0xE0 => _holds(segment, 'JFIF\x00'),
  0xE2 => _holds(segment, 'ICC_PROFILE\x00'),
  0xEE => _holds(segment, 'Adobe'),
  0xFE => false,
  _ => marker < 0xE0 || marker > 0xEF,
};

/// [segment], less the small picture a JFIF's head may end with.
Uint8List _alone(int marker, Uint8List segment) {
  const head = 18;
  if (marker != 0xE0 || segment.length <= head) return segment;
  return Uint8List.fromList(Uint8List.sublistView(segment, 0, head))
    ..setAll(2, const [0, head - 2]) // Its length, after its marker.
    ..setAll(head - 2, const [0, 0]); // The small one's width and height.
}

/// Whether [segment] is the Exif that says to turn the picture, as a phone
/// held upright writes.
bool _turned(int marker, Uint8List segment) {
  const head = 'Exif\x00\x00';
  if (marker != 0xE1 || !_holds(segment, head)) return false;
  final exif = img.ExifData.fromInputBuffer(
    img.InputBuffer(Uint8List.sublistView(segment, 4 + head.length)),
  );
  return (exif.imageIfd.orientation ?? 1) > 1;
}

/// Whether [segment] is named [name], after its marker and its length.
bool _holds(Uint8List segment, String name) {
  if (segment.length < 4 + name.length) return false;
  for (var i = 0; i < name.length; i++) {
    if (segment[4 + i] != name.codeUnitAt(i)) return false;
  }
  return true;
}
