import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:image/image.dart' as img;

import 'pixels.dart';

/// A photo of [width] by [height] pixels, painted as a lens sees.
Pixels photographed(int width, int height) =>
    Pixels(width, height)
      ..photograph(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));

/// [pixels] as a JPEG that says nothing of itself but its colours' profile.
Uint8List jpegOf(Pixels pixels) {
  final image = img.Image.fromBytes(
    width: pixels.width,
    height: pixels.height,
    bytes: Uint8List.fromList(pixels.rgba).buffer,
    numChannels: 4,
  );
  image.iccProfile = img.IccProfile(
    'Display P3',
    img.IccProfileCompression.none,
    Uint8List.fromList('Display P3'.codeUnits),
  );
  return img.encodeJpg(image);
}

/// [jpeg] as a phone keeps it: what it [says] of itself first, each a
/// segment by its marker, then its picture, then [after] it, as the film of
/// a moving photo.
Uint8List keptByPhone(
  Uint8List jpeg, {
  required List<({int marker, List<int> data})> says,
  List<int> after = const [],
}) {
  final kept = BytesBuilder()..add(Uint8List.sublistView(jpeg, 0, 2));
  for (final (:marker, :data) in says) {
    final length = data.length + 2;
    kept
      ..add([0xFF, marker, length >> 8, length & 0xFF])
      ..add(data);
  }
  kept
    ..add(Uint8List.sublistView(jpeg, 2))
    ..add(after);
  return kept.takeBytes();
}

/// The Exif a phone writes: the [camera], the place, by its [latitude] in
/// whole degrees, and which way up the phone was, its [orientation].
({int marker, List<int> data}) exif({
  required String camera,
  required int latitude,
  required int orientation,
}) {
  final exif = img.ExifData()
    ..imageIfd.model = camera
    ..imageIfd.orientation = orientation;
  exif.gpsIfd.setGpsLocation(latitude: latitude.toDouble(), longitude: 0);
  final written = img.OutputBuffer();
  exif.write(written);
  return (
    marker: 0xE1,
    data: [...'Exif\x00\x00'.codeUnits, ...written.getBytes()],
  );
}

/// [jpeg], one of [jpegOf]'s, its JFIF head holding a [small] picture of it
/// too, at three bytes a pixel.
Uint8List withSmallPicture(Uint8List jpeg, Pixels small) {
  // The head stands from 2 to 20: its marker, its length at 4, what it is,
  // and the small picture's width and height at 18, none in [jpeg].
  final rgba = small.rgba;
  final pixels = [
    for (var at = 0; at < rgba.length; at += 4) ...rgba.sublist(at, at + 3),
  ];
  final length = 16 + pixels.length;
  return Uint8List.fromList([
    ...jpeg.sublist(0, 4),
    length >> 8,
    length & 0xFF,
    ...jpeg.sublist(6, 18),
    small.width,
    small.height,
    ...pixels,
    ...jpeg.sublist(20),
  ]);
}
