import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart';

/// A picture as a device is given it (S795): the file as it is, or drawn
/// smaller, the right way up and in its own colours; and how large the whole
/// one is, the right way up.
final class PictureDrawing {
  const PictureDrawing._({
    required this.path,
    required this.type,
    required this.whole,
    this.smaller,
  });

  /// The whole one's file.
  final String path;

  /// The content type of what's given.
  final String type;

  /// How large the whole one is; null for one that can't be read.
  final ({int width, int height})? whole;

  /// It, drawn smaller; null for the file as it is.
  final Uint8List? smaller;

  /// How a photo is drawn again: nobody tells it from the photo at the size
  /// it's drawn for.
  static const _quality = 88;

  /// The picture at [path], no bigger than what covers [width] by [height]:
  /// read aside, on an isolate that takes its pixels with it.
  ///
  /// It's the file as it is with neither, where it's no bigger than that
  /// already, where it moves, and where it can't be drawn, or takes no fewer
  /// bytes drawn.
  ///
  /// Throws [PathNotFoundException] for one that's gone.
  static Future<PictureDrawing> of(String path, {int? width, int? height}) =>
      Isolate.run(() => _drawn(path, width, height));

  static PictureDrawing _drawn(String path, int? width, int? height) {
    final bytes = File(path).readAsBytesSync();
    final decoder = findDecoderForData(bytes);
    final type = switch (decoder?.format) {
      ImageFormat.png => 'image/png',
      ImageFormat.jpg => 'image/jpeg',
      ImageFormat.gif => 'image/gif',
      ImageFormat.webp => 'image/webp',
      _ => 'application/octet-stream',
    };
    PictureDrawing asItIs([({int width, int height})? whole]) =>
        PictureDrawing._(path: path, type: type, whole: whole);
    try {
      final info = decoder?.startDecode(bytes);
      if (decoder == null || info == null) return asItIs();
      final whole = _upright(info, decoder.format, bytes);
      final by = max(
        (width ?? 0) / whole.width,
        (height ?? 0) / whole.height,
      );
      if (by <= 0 || by >= 1 || info.numFrames > 1) return asItIs(whole);
      final (:drawn, :photo) = _draw(decoder.format, bytes, whole, by);
      if (drawn.length >= bytes.length) return asItIs(whole);
      return PictureDrawing._(
        path: path,
        type: photo ? 'image/jpeg' : 'image/png',
        whole: whole,
        smaller: drawn,
      );
    } on ImageException {
      return asItIs();
    }
  }

  /// How large the picture is as it's seen: a photo taken on its side names
  /// its turn, and its file's sides are the other way round.
  static ({int width, int height}) _upright(
    DecodeInfo info,
    ImageFormat format,
    Uint8List bytes,
  ) {
    final turned =
        format == ImageFormat.jpg &&
        switch (decodeJpgExif(bytes)?.imageIfd.orientation) {
          final turn? => turn >= 5 && turn <= 8,
          null => false,
        };
    return turned
        ? (width: info.height, height: info.width)
        : (width: info.width, height: info.height);
  }

  /// [bytes], of [whole]'s size, drawn [by] times it: as a photo, a JPEG,
  /// unless something shows through it.
  static ({Uint8List drawn, bool photo}) _draw(
    ImageFormat format,
    Uint8List bytes,
    ({int width, int height}) whole,
    double by,
  ) {
    var image = switch (format) {
      // A photo's file is read at a half, a quarter or an eighth, its pixels
      // never all in memory.
      ImageFormat.jpg => JpegDecoder(
        scale: const [8, 4, 2, 1].firstWhere((scale) => by * scale <= 1),
      ).decode(bytes),
      _ => decodeImage(bytes, frame: 0),
    };
    // A turn that only a photo's file names is read before its size is.
    if (image == null ||
        format != ImageFormat.jpg &&
            (image.exif.imageIfd.orientation ?? 1) != 1) {
      throw ImageException('unreadable');
    }
    // What the photo says of itself, its own small picture among it.
    image.exif = ExifData();
    if (image.hasPalette || image.bitsPerChannel != 8) {
      image = image.convert(format: Format.uint8, numChannels: 4);
    }
    image = copyResize(
      image,
      width: max(1, (whole.width * by).ceil()),
      height: max(1, (whole.height * by).ceil()),
      interpolation: Interpolation.average,
    );
    final photo =
        !image.hasAlpha ||
        image.every((pixel) => pixel.a == image!.maxChannelValue);
    return (
      drawn: photo ? encodeJpg(image, quality: _quality) : encodePng(image),
      photo: photo,
    );
  }
}
