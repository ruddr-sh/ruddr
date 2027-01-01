import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/picture_drawing.dart';
import 'package:ruddr_server/src/chats/pictures.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import 'support/pictures_kept.dart';

/// A picture comes down no bigger than it's drawn (S795; SPEC §12.2): the
/// file as it is where it's no bigger, else drawn smaller to cover the room
/// it stands in, the right way up and in its own colours.
void main() {
  /// A file of [bytes]: its path.
  Future<String> fileOf(Uint8List bytes) async {
    final path = '${(await scratchFolder()).path}/picture';
    await File(path).writeAsBytes(bytes);
    return path;
  }

  /// How large the picture [bytes] draw is.
  (int, int) sizeOf(Uint8List bytes) {
    final image = img.decodeImage(bytes)!;
    return (image.width, image.height);
  }

  /// Whether [bytes] draw red at their left edge and blue at their right, by
  /// a photo's own colours.
  bool redThenBlue(Uint8List bytes) {
    final image = img.decodeImage(bytes)!;
    final left = image.getPixel(2, image.height ~/ 2);
    final right = image.getPixel(image.width - 3, image.height ~/ 2);
    return left.r > 150 && left.b < 100 && right.b > 150 && right.r < 100;
  }

  group(
    'Given a photo of 1600 by 1200, red at its left, blue at its right,',
    () {
      late Uint8List photo;
      late String path;

      setUpAll(() async {
        photo = photoOf(1600, 1200);
        path = await fileOf(photo);
      });

      group('when a device asks for it at 480 by 240,', () {
        late PictureDrawing given;

        setUpAll(() async {
          given = await PictureDrawing.of(path, width: 480, height: 240);
        });

        test('then it comes at 480 by 360, which covers them, uncropped.', () {
          expect(sizeOf(given.smaller!), (480, 360));
        });

        test('then it takes fewer bytes than the photo.', () {
          expect(given.smaller!.length, lessThan(photo.length));
        });

        test('then it\'s a JPEG of the same picture.', () {
          expect(
            (given.type, redThenBlue(given.smaller!)),
            ('image/jpeg', true),
          );
        });

        test('then it says the photo is 1600 by 1200.', () {
          expect(given.whole, (width: 1600, height: 1200));
        });
      });

      test(
        'when a device asks for it at 100 by 600, '
        'then it comes at 800 by 600, as its height needs.',
        () async {
          final given = await PictureDrawing.of(path, width: 100, height: 600);

          expect(sizeOf(given.smaller!), (800, 600));
        },
      );

      test(
        'when a device asks for it 1600 wide, '
        'then it comes as it is.',
        () async {
          final given = await PictureDrawing.of(path, width: 1600);

          expect((given.smaller, given.type), (null, 'image/jpeg'));
        },
      );

      test(
        'when a device asks for it to fit inside 480 by 240, '
        'then it comes at 320 by 240, whole inside them (S1037).',
        () async {
          final given = await PictureDrawing.of(
            path,
            width: 480,
            height: 240,
            inside: true,
          );

          expect(sizeOf(given.smaller!), (320, 240));
        },
      );

      test(
        'when a device asks for it to fit inside a width of 480, with no bound to its height, '
        'then it comes at 480 by 360 (S1037).',
        () async {
          final given = await PictureDrawing.of(path, width: 480, inside: true);

          expect(sizeOf(given.smaller!), (480, 360));
        },
      );

      test(
        'when a device asks for it with no size, '
        'then it comes as it is, and says it\'s 1600 by 1200.',
        () async {
          final given = await PictureDrawing.of(path);

          expect(
            (given.smaller, given.whole),
            (null, (width: 1600, height: 1200)),
          );
        },
      );
    },
  );

  group(
    'Given a photo taken on its side, its file 1600 by 1200, turned a quarter to the right by its Exif,',
    () {
      late String path;

      setUpAll(() async {
        path = await fileOf(photoOf(1600, 1200, turn: 6));
      });

      group('when a device asks for it 300 wide,', () {
        late PictureDrawing given;

        setUpAll(() async {
          given = await PictureDrawing.of(path, width: 300);
        });

        test('then it comes upright, 300 by 400.', () {
          expect(sizeOf(given.smaller!), (300, 400));
        });

        test('then what was at its left is at its top.', () {
          final image = img.decodeImage(given.smaller!)!;
          final top = image.getPixel(150, 5);
          final foot = image.getPixel(150, 395);

          expect((top.r > top.b, foot.b > foot.r), (true, true));
        });

        test('then it says the photo is 1200 by 1600.', () {
          expect(given.whole, (width: 1200, height: 1600));
        });
      });

      test(
        'when a device asks for it with no size, '
        'then it comes as it is, and says it\'s 1200 by 1600, as it\'s seen.',
        () async {
          final given = await PictureDrawing.of(path);

          expect(
            (given.smaller, given.whole),
            (null, (width: 1200, height: 1600)),
          );
        },
      );
    },
  );

  test(
    'Given a photo in Display P3, its colour profile in its file, '
    'when a device asks for it 400 wide, '
    'then it comes with that same profile.',
    () async {
      final profile = Uint8List.fromList(List.generate(536, (at) => at % 251));
      final path = await fileOf(photoOf(1600, 1200, profile: profile));

      final given = await PictureDrawing.of(path, width: 400);

      expect(
        img.decodeImage(given.smaller!)!.iccProfile?.decompressed(),
        profile,
      );
    },
  );

  group('Given a screenshot of 1600 by 1200, a PNG,', () {
    /// It, [clear] the opacity of its first 200 columns. Its shades never
    /// repeat, as a screen's don't: a pattern takes fewer bytes whole than
    /// drawn smaller.
    Uint8List shot({required int clear}) {
      final image = img.Image(width: 1600, height: 1200, numChannels: 4);
      for (final pixel in image) {
        final shade = (pixel.x * pixel.x + pixel.y * pixel.y * 3) ~/ 97 % 256;
        pixel.setRgba(shade, 255 - shade, shade, pixel.x < 200 ? clear : 255);
      }
      return img.encodePng(image);
    }

    test(
      'when nothing shows through it, and a device asks for it 400 wide, '
      'then it comes as a JPEG of 400 by 300.',
      () async {
        final path = await fileOf(shot(clear: 255));

        final given = await PictureDrawing.of(path, width: 400);

        expect(
          (given.type, sizeOf(given.smaller!)),
          ('image/jpeg', (400, 300)),
        );
      },
    );

    test(
      'when the page shows through its left, and a device asks for it 400 wide, '
      'then it comes as a PNG that the page shows through there still.',
      () async {
        final path = await fileOf(shot(clear: 0));

        final given = await PictureDrawing.of(path, width: 400);
        final left = img.decodeImage(given.smaller!)!.getPixel(10, 150);

        expect((given.type, left.a), ('image/png', 0));
      },
    );
  });

  test(
    'Given a flat screenshot of 1600 by 1200, a PNG of plain rows that takes fewer bytes whole than drawn smaller, '
    'when a device asks for it 400 wide, '
    'then it comes as it is, the fewer bytes of the two.',
    () async {
      final flat = img.Image(width: 1600, height: 1200, numChannels: 4);
      for (final pixel in flat) {
        final shade = pixel.y % 40 < 2 ? 40 : 240;
        pixel.setRgba(shade, shade, shade, 255);
      }
      final path = await fileOf(img.encodePng(flat));

      final given = await PictureDrawing.of(path, width: 400);

      expect(
        (given.smaller, given.type, given.whole),
        (null, 'image/png', (width: 1600, height: 1200)),
      );
    },
  );

  test(
    'Given a picture that moves, a GIF of two frames, 800 by 600, '
    'when a device asks for it 200 wide, '
    'then it comes as it is, and moves.',
    () async {
      final moving = img.Image(width: 800, height: 600)
        ..clear(img.ColorRgb8(200, 0, 0));
      moving.addFrame(
        img.Image(width: 800, height: 600)..clear(img.ColorRgb8(0, 0, 200)),
      );
      final path = await fileOf(img.encodeGif(moving));

      final given = await PictureDrawing.of(path, width: 200);

      expect((given.smaller, given.type), (null, 'image/gif'));
    },
  );

  test(
    'Given a photo whose file breaks off, '
    'when a device asks for it 200 wide, '
    'then it comes as it is.',
    () async {
      final path = await fileOf(
        Uint8List.sublistView(photoOf(800, 600), 0, 400),
      );

      final given = await PictureDrawing.of(path, width: 200);

      expect(given.smaller, isNull);
    },
  );

  group('Given a store of your pictures,', () {
    late String folder;
    late ChatImages images;
    late Pictures pictures;

    setUp(() async {
      folder = (await scratchFolder()).path;
      images = ChatImages(directory: folder);
      pictures = Pictures(images);
    });

    test(
      'when chat 7 has a photo from before S795, its id with no key, and a device asks for it 400 wide, '
      'then it comes at 400 by 300.',
      () async {
        const id = '20261111T150000.000Z-IMG_1.jpg';
        final file = File(images.pathOf(7, id));
        await file.parent.create(recursive: true);
        await file.writeAsBytes(photoOf(1600, 1200));

        final given = await pictures.read(ImageFolder.chat(7), id, width: 400);

        expect(sizeOf(given.smaller!), (400, 300));
      },
    );

    test(
      'when page 4\'s photo goes with it into chat 9, and a device asks for it where it was, '
      'then it comes all the same.',
      () async {
        final photo = photoOf(1600, 1200);
        final page = ImageFolder.page(4);
        final saved = images.saveIn(page, [
          ChatImage(name: 'IMG_2.jpg', bytes: ByteData.sublistView(photo)),
        ]).single;
        final id = images.idIn(page, saved)!;
        images.moveIn(page, ImageFolder.chat(9), [id]);

        final given = await pictures.read(page, id);

        expect(File(given.path).readAsBytesSync(), photo);
      },
    );

    test(
      'when a device asks chat 7 for a file beside its folder, by a path up out of it, '
      'then it\'s not found.',
      () async {
        await File('$folder/notes.png').writeAsBytes(photoOf(20, 20));

        final refused = await pictures
            .read(ImageFolder.chat(7), '../notes.png')
            .then<Object>((given) => given, onError: (Object error) => error);

        expect(
          refused,
          isA<AgentException>().having(
            (error) => error.kind,
            'kind',
            AgentErrorKind.notFound,
          ),
        );
      },
    );
  });
}
