import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart' show imageSizeOf;

import '../support/file_dialog.dart';
import '../support/images.dart';
import '../support/photos.dart';
import '../support/pixels.dart';
import 'system_pictures_test.dart' show putOnClipboard;

// A photo goes as a photo, whatever its size (A584): a JPEG with its own
// pixels, the right way up, that says nothing of where it was taken, from
// each way into a box. The tests' codec reads no HEIC. What isn't of the
// server's formats goes one way, read by the codec Flutter has there and
// drawn again from the pixels it gives, so here it's a bitmap.

const _mb = 1024 * 1024;

/// What a picture went as: its name, its format, its size in pixels, and
/// whether it takes less than [mb] megabytes.
({String name, String? format, Size? size, bool under}) wentAs(
  CameImages came, {
  required int mb,
}) {
  final image = came.images.single;
  return (
    name: image.name,
    format: imageExtensionOf(image.bytes),
    size: imageSizeOf(image.bytes),
    under: image.bytes.length < mb * _mb,
  );
}

void main() {
  const sources = SystemImageSources();
  final at1432 = DateTime(2026, 11, 6, 14, 32);

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(const MethodChannel('pasteboard'), null)
      ..setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('Given harbor.bmp, a photo of 12 MP, '
      'when it is picked, '
      'then it goes as a JPEG with its own pixels, under 6 MB.', () async {
    final harbor = photographed(4032, 3024).bmp;
    FakeFileDialog.inPlace([PickedFile('/photos/harbor.bmp', harbor)]);

    final came = await sources.picked();

    expect(wentAs(came, mb: 6), (
      name: 'harbor.jpg',
      format: 'jpg',
      size: const Size(4032, 3024),
      under: true,
    ));
  });

  test('Given tide.bmp, a photo of 24 MP, '
      'when it is picked, '
      'then it goes as a JPEG with its own pixels, under 12 MB.', () async {
    final tide = photographed(5712, 4284).bmp;
    FakeFileDialog.inPlace([PickedFile('/photos/tide.bmp', tide)]);

    final came = await sources.picked();

    expect(wentAs(came, mb: 12), (
      name: 'tide.jpg',
      format: 'jpg',
      size: const Size(5712, 4284),
      under: true,
    ));
  });

  test(
    'Given harbor.jpg, upright, with its place, its camera, a comment and the film of a moving photo after it, '
    'when it is picked, '
    'then its picture goes byte for byte, its colour profile too, and none of the rest.',
    () async {
      final picture = jpegOf(photographed(640, 480));
      final harbor = keptByPhone(
        picture,
        says: [
          exif(camera: 'Kestrel 9', latitude: 12, orientation: 1),
          (marker: 0xE1, data: 'http://ns.adobe.com/xap/1.0/\x00'.codeUnits),
          (marker: 0xFE, data: 'Berth 4'.codeUnits),
        ],
        after: 'ftypmp42'.codeUnits,
      );
      FakeFileDialog.inPlace([PickedFile('/photos/harbor.jpg', harbor)]);

      final came = await sources.picked();

      expect(came.images.single.bytes, picture);
    },
  );

  test('Given harbor.jpg, whose JFIF head holds a small picture of it, '
      'when it is picked, '
      'then its picture goes byte for byte, without the small one.', () async {
    final picture = jpegOf(photographed(640, 480));
    final harbor = withSmallPicture(picture, photographed(16, 12));
    FakeFileDialog.inPlace([PickedFile('/photos/harbor.jpg', harbor)]);

    final came = await sources.picked();

    expect(came.images.single.bytes, picture);
  });

  group(
    'Given tide.jpg, taken with the phone on its side, red over blue as the camera lay,',
    () {
      setUp(() async {
        final lay = Pixels(640, 480)
          ..fill(const Rect.fromLTWH(0, 0, 640, 240), const Color(0xFFD02020))
          ..fill(
            const Rect.fromLTWH(0, 240, 640, 240),
            const Color(0xFF2020D0),
          );
        final tide = keptByPhone(
          jpegOf(lay),
          // Its top is at the right as it's seen.
          says: [exif(camera: 'Kestrel 9', latitude: 12, orientation: 6)],
        );
        FakeFileDialog.inPlace([PickedFile('/photos/tide.jpg', tide)]);
      });

      test(
        'when it is picked, '
        'then its pixels stand upright: blue at the left, red at the right.',
        () async {
          final came = await sources.picked();

          final seen = img.decodeJpg(came.images.single.bytes)!;
          String at(int x) {
            final pixel = seen.getPixel(x, 320);
            return pixel.r > pixel.b ? 'red' : 'blue';
          }

          expect(
            (
              size: Size(seen.width + 0.0, seen.height + 0.0),
              left: at(60),
              right: at(420),
            ),
            (size: const Size(480, 640), left: 'blue', right: 'red'),
          );
        },
      );

      test('when it is picked, '
          'then it says nothing of its camera or its place.', () async {
        final came = await sources.picked();

        expect(
          img.decodeJpgExif(came.images.single.bytes)?.isEmpty ?? true,
          isTrue,
        );
      });
    },
  );

  test("Given tide.bmp, a phone's screenshot, "
      'when it is picked, '
      'then it goes as a PNG with its own pixels.', () async {
    final screen =
        (Pixels(1206, 2622)
              ..fill(
                const Rect.fromLTWH(0, 0, 1206, 2622),
                const Color(0xFFFFFFFF),
              )
              ..fill(
                const Rect.fromLTWH(60, 200, 900, 60),
                const Color(0xFF202020),
              ))
            .bmp;
    FakeFileDialog.inPlace([PickedFile('/photos/tide.bmp', screen)]);

    final came = await sources.picked();

    expect(wentAs(came, mb: 1), (
      name: 'tide.png',
      format: 'png',
      size: const Size(1206, 2622),
      under: true,
    ));
  });

  test(
    'Given a screenshot of words with a photo over half of it, copied on Windows, '
    'when it is pasted at 14:32, '
    'then it goes as a PNG.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final screen = Pixels(1280, 800)
        ..fill(const Rect.fromLTWH(0, 0, 1280, 800), const Color(0xFFFFFFFF))
        ..photograph(const Rect.fromLTWH(0, 0, 640, 800))
        ..fill(const Rect.fromLTWH(700, 100, 400, 20), const Color(0xFF202020));
      putOnClipboard(image: screen.bmp);

      final came = await sources.pasted(at1432);

      expect(came.images.single.name, 'pasted-1432.png');
    },
  );

  test(
    "Given a photo of 3 MP copied from a Mac's browser, which the clipboard gives as a PNG, "
    'when it is pasted at 14:32, '
    'then it goes as a JPEG with its own pixels, under 2 MB.',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      putOnClipboard(image: photographed(2048, 1536).png);

      final came = await sources.pasted(at1432);

      expect(wentAs(came, mb: 2), (
        name: 'pasted-1432.jpg',
        format: 'jpg',
        size: const Size(2048, 1536),
        under: true,
      ));
    },
  );

  test("Given harbor.heic, a photo on a Mac that holds a bitmap's bytes, "
      'when it is dropped on a chat, '
      'then it goes as harbor.jpg, a JPEG.', () async {
    final folder = await Directory.systemTemp.createTemp('photos.');
    addTearDown(() => folder.delete(recursive: true));
    final harbor = await File(
      '${folder.path}/harbor.heic',
    ).writeAsBytes(photographed(640, 480).bmp);

    final image = await sources.dropped(harbor.path);

    expect(
      (name: image?.name, format: imageExtensionOf(image!.bytes)),
      (name: 'harbor.jpg', format: 'jpg'),
    );
  });

  test('Given harbor.png, a photo of 23 MB, '
      'when it is picked, '
      'then it goes as a JPEG with its own pixels, under 6 MB.', () async {
    final pixels = photographed(3000, 2600);
    final png = img.encodePng(
      img.Image.fromBytes(
        width: 3000,
        height: 2600,
        bytes: Uint8List.fromList(pixels.rgba).buffer,
        numChannels: 4,
      ).convert(numChannels: 3),
      level: 0,
    );
    FakeFileDialog.inPlace([PickedFile('/photos/harbor.png', png)]);

    final came = await sources.picked();

    expect(wentAs(came, mb: 6), (
      name: 'harbor.jpg',
      format: 'jpg',
      size: const Size(3000, 2600),
      under: true,
    ));
  });

  test('Given an animation of 21 MB alone on the clipboard of Windows, '
      'when it is pasted, '
      'then it is refused as over 20 MB, by no name.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    putOnClipboard(image: Uint8List(21 * _mb)..setAll(0, gifDot));

    final came = await sources.pasted(at1432);

    expect(came.images, isEmpty);
    expect([for (final why in came.refused) why.message], ["It's over 20 MB"]);
  });

  test(
    'Given IMG_0415.HEIC that nothing here reads, tide.gif of 21 MB and harbor.jpg, '
    'when the three are picked, '
    'then harbor.jpg comes, and the others are refused by their names, each with why.',
    () async {
      final gif = Uint8List(21 * _mb)..setAll(0, gifDot);
      FakeFileDialog.inPlace([
        PickedFile(
          '/photos/IMG_0415.HEIC',
          Uint8List.fromList('ftypheic'.codeUnits),
        ),
        PickedFile('/photos/tide.gif', gif),
        PickedFile('/photos/harbor.jpg', jpegOf(photographed(64, 48))),
      ]);

      final came = await sources.picked();

      expect(
        [
          for (final image in came.images) image.name,
          for (final why in came.refused) why.message,
        ],
        ['harbor.jpg', "IMG_0415.HEIC can't be read", 'tide.gif is over 20 MB'],
      );
    },
  );

  test(
    'Given IMG_0412.HEIC, deleted since it was picked, between harbor.jpg and tide.jpg, '
    'when the three are read, '
    "then harbor.jpg and tide.jpg come, and IMG_0412.HEIC is refused by its name, as one that can't be read.",
    () async {
      FakeFileDialog.inPlace([
        PickedFile('/photos/harbor.jpg', jpegOf(photographed(64, 48))),
        PickedFile.gone('/photos/IMG_0412.HEIC'),
        PickedFile('/photos/tide.jpg', jpegOf(photographed(48, 64))),
      ]);

      final came = await sources.picked();

      expect(
        [
          for (final image in came.images) image.name,
          for (final why in came.refused) why.message,
        ],
        ['harbor.jpg', 'tide.jpg', "IMG_0412.HEIC can't be read"],
      );
    },
  );
}
