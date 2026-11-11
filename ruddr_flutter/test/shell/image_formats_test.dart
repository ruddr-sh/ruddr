import 'dart:typed_data';

import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pngs.dart';

/// [bytes] after a WebP's file header, `RIFF`, its length, then `WEBP`.
Uint8List webP(List<int> bytes) => Uint8List.fromList([
  ...'RIFF'.codeUnits,
  0x00, 0x10, 0x00, 0x00, //
  ...'WEBP'.codeUnits,
  ...bytes,
]);

void main() {
  testWidgets(
    "Given a bitmap of 64 by 40 pixels, as pasteboard hands over Windows' clipboard, "
    'when it is made an image the server takes, '
    'then it is a PNG of 64 by 40 pixels.',
    (tester) async {
      final bitmap = (Pixels(
        64,
        40,
      )..fill(const Rect.fromLTWH(0, 0, 64, 40), const Color(0xFF2A6FDB))).bmp;

      final sendable = await tester.runAsync(() => sendableImage(bitmap));

      expect(imageExtensionOf(sendable!), 'png');
      expect(imageSizeOf(sendable), const Size(64, 40));
    },
  );

  test('Given a JPEG of 1920 by 1080 pixels, its frame after its JFIF segment, '
      'when its size is read, '
      'then it is 1920 by 1080.', () {
    final jpeg = Uint8List.fromList([
      0xFF, 0xD8, // its start
      0xFF, 0xE0, 0x00, 0x10, ...'JFIF'.codeUnits, 0x00, 0x01, 0x01, //
      0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, //
      0xFF, 0xC0, 0x00, 0x11, 0x08, 0x04, 0x38, 0x07, 0x80, 0x03, //
      0x01, 0x22, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01, //
    ]);

    final size = imageSizeOf(jpeg);

    expect(size, const Size(1920, 1080));
  });

  test('Given a GIF of 640 by 400 pixels, '
      'when its size is read, '
      'then it is 640 by 400.', () {
    final gif = Uint8List.fromList([
      ...'GIF89a'.codeUnits,
      0x80, 0x02, 0x90, 0x01, 0x00, 0x00, 0x00, //
    ]);

    final size = imageSizeOf(gif);

    expect(size, const Size(640, 400));
  });

  test('Given a lossy WebP of 640 by 400 pixels, '
      'when its size is read, '
      'then it is 640 by 400.', () {
    final lossy = webP([
      ...'VP8 '.codeUnits,
      0x00, 0x10, 0x00, 0x00, 0x50, 0x2B, 0x01, 0x9D, 0x01, 0x2A, //
      0x80, 0x02, 0x90, 0x01, //
    ]);

    final size = imageSizeOf(lossy);

    expect(size, const Size(640, 400));
  });

  test('Given a lossless WebP of 640 by 400 pixels, '
      'when its size is read, '
      'then it is 640 by 400.', () {
    final lossless = webP([
      ...'VP8L'.codeUnits,
      0x00, 0x10, 0x00, 0x00, 0x2F, 0x7F, 0xC2, 0x63, 0x00, //
      0x00, 0x00, 0x00, 0x00, 0x00, //
    ]);

    final size = imageSizeOf(lossless);

    expect(size, const Size(640, 400));
  });

  test('Given an extended WebP of 1920 by 1080 pixels, '
      'when its size is read, '
      'then it is 1920 by 1080.', () {
    final extended = webP([
      ...'VP8X'.codeUnits,
      0x0A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, //
      0x7F, 0x07, 0x00, 0x37, 0x04, 0x00, //
    ]);

    final size = imageSizeOf(extended);

    expect(size, const Size(1920, 1080));
  });
}
