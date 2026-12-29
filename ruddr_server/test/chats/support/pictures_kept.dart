import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A picture for a test whose store never draws it: a PNG's signature, then
/// [body], [size] bytes in all.
Uint8List pngOf(String body, {required int size}) {
  const signature = [137, 80, 78, 71, 13, 10, 26, 10];
  final bytes = Uint8List(size)..setAll(0, signature);
  final words = utf8.encode(body);
  for (var at = signature.length; at < size; at++) {
    bytes[at] = words[(at - signature.length) % words.length];
  }
  return bytes;
}

/// The pictures under [images], the store's folder, by their paths there, in
/// order: each file on disk once, with every name it has.
List<List<String>> filesUnder(String images) {
  final files = <List<String>>[];
  final paths = [
    for (final entity in Directory(images).listSync(recursive: true))
      if (entity is File) entity.path,
  ]..sort();
  for (final path in paths) {
    final known = files.where(
      (names) => FileSystemEntity.identicalSync(names.first, path),
    );
    known.isEmpty ? files.add([path]) : known.single.add(path);
  }
  return files;
}

/// [bytes] as a connection brings them, [part] at a time, cut once
/// [cutAfter] of them came, when it's given.
Stream<List<int>> coming(
  Uint8List bytes, {
  int part = 64 * 1024,
  int? cutAfter,
}) async* {
  final end = cutAfter ?? bytes.length;
  for (var at = 0; at < end; at += part) {
    yield bytes.sublist(at, at + part > end ? end : at + part);
  }
  if (cutAfter != null) {
    throw const HttpException('Connection closed while receiving data');
  }
}

/// A photo of [width] by [height] as a camera's file holds it, its left half
/// red and its right half blue: a JPEG, [turn] its Exif orientation and
/// [profile] its colour profile, when given.
Uint8List photoOf(
  int width,
  int height, {
  int? turn,
  Uint8List? profile,
}) {
  final image = img.Image(width: width, height: height);
  for (final pixel in image) {
    pixel.x < width ~/ 2
        ? pixel.setRgb(220, 30, 30)
        : pixel.setRgb(30, 30, 220);
  }
  if (turn != null) image.exif.imageIfd.orientation = turn;
  if (profile != null) {
    image.iccProfile = img.IccProfile(
      'Display P3',
      img.IccProfileCompression.none,
      profile,
    );
  }
  return img.encodeJpg(image, quality: 95);
}
