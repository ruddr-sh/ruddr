import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/picture.dart';

import '../support/fake_api.dart';

// The pictures in words on GitHub, as a device reads and keeps them (A813, S1037):
// one that never changes at its address is read once, and is there on the next
// start; one that may, as a badge, is read again in a while.

const _put = 'https://github.com/user-attachments/assets/chart';
const _badge = 'https://ci.example/build.svg';
const PictureRoom _room = (width: 760, height: 420);

final _words = InGitHubWords.at(
  'https://github.com/harbor-dev/harbor/issues/6150',
)!;
final _comment = InGitHubWords.at(
  'https://github.com/harbor-dev/harbor/issues/6150#issuecomment-61501',
)!;

/// A server that has [bytes] at [address], drawn smaller than its whole size.
FakeApi _serverWith(String address, Uint8List bytes, {required bool lasts}) =>
    FakeApi()
      ..gitHubPictures[address] = (
        picture: (bytes: bytes, whole: const Size(1440, 560)),
        lasts: lasts,
      );

/// The pictures on GitHub [server] was asked for, each with its room.
List<Object?> _asked(FakeApi server) => [
  for (final call in server.calls)
    if (call case ['gitHubPicture', final address, final room]) (address, room),
];

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);

  group(
    'Given a picture put up on GitHub, read for a comment that shows it,',
    () {
      late Directory folder;
      late FakeApi server;
      late ServerBackend device;

      setUp(() async {
        folder = Directory.systemTemp.createTempSync('github-pictures');
        addTearDown(() => folder.deleteSync(recursive: true));
        server = _serverWith(_put, bytes, lasts: true);
        final pictures = DevicePictures(folder: folder);
        device = ServerBackend(server, pictures: pictures);
        await device.readPicture(_put, _comment, room: _room);
        await pictures.written;
      });

      test(
        'when the issue itself shows it too, '
        'then the device has it at once, and the server is asked no more.',
        () {
          final read = device.readPicture(_put, _words, room: _room);

          expect(read, isA<Picture>().having((it) => it.bytes, 'bytes', bytes));
          expect(_asked(server), [(_put, _room)]);
        },
      );

      test('when the app starts again and shows it, '
          'then it comes from the device, with its whole size.', () async {
        final next = FakeApi();

        final read = await ServerBackend(
          next,
          pictures: DevicePictures(folder: folder),
        ).readPicture(_put, _words, room: _room);

        expect([read.bytes, read.whole], [bytes, const Size(1440, 560)]);
        expect(_asked(next), isEmpty);
      });

      test(
        'when it is opened whole, '
        'then the whole one is asked for, as only a smaller one is here.',
        () async {
          await device.readPicture(_put, _words);

          expect(_asked(server), [(_put, _room), (_put, null)]);
        },
      );
    },
  );

  group(
    "Given a build's badge, which changes at its address, read at noon,",
    () {
      late Directory folder;
      late FakeApi server;
      late DevicePictures pictures;
      late ServerBackend device;
      final noon = DateTime(2026, 12, 30, 12);

      setUp(() async {
        folder = Directory.systemTemp.createTempSync('github-pictures');
        addTearDown(() => folder.deleteSync(recursive: true));
        server = _serverWith(_badge, bytes, lasts: false);
        pictures = DevicePictures(folder: folder);
        device = ServerBackend(server, pictures: pictures);
        await withClock(
          Clock.fixed(noon),
          () async => device.readPicture(_badge, _words, room: _room),
        );
        await pictures.written;
      });

      test('when it shows again a minute later, '
          'then it is there at once.', () {
        final read = withClock(
          Clock.fixed(noon.add(const Duration(minutes: 1))),
          () => device.readPicture(_badge, _words, room: _room),
        );

        expect(read, isA<Picture>());
        expect(_asked(server), hasLength(1));
      });

      test('when it shows again an hour later, '
          'then it is asked for again.', () async {
        await withClock(
          Clock.fixed(noon.add(const Duration(hours: 1))),
          () async => device.readPicture(_badge, _words, room: _room),
        );

        expect(_asked(server), hasLength(2));
      });

      test('when the app starts again and shows it, '
          'then it is asked for again.', () async {
        final next = _serverWith(_badge, bytes, lasts: false);

        await ServerBackend(
          next,
          pictures: DevicePictures(folder: folder),
        ).readPicture(_badge, _words, room: _room);

        expect(_asked(next), hasLength(1));
      });
    },
  );

  group(
    'Given two repositories, each with a picture its words name by its path, docs/tide.png,',
    () {
      late FakeApi server;
      late ServerBackend device;
      final kestrel = InGitHubWords.at(
        'https://github.com/tide-dev/kestrel/issues/9',
      )!;

      setUp(() async {
        server = _serverWith('docs/tide.png', bytes, lasts: true);
        device = ServerBackend(server, pictures: DevicePictures());
        await device.readPicture('docs/tide.png', _words, room: _room);
      });

      test("when the second's shows after the first's, "
          'then its own is asked for.', () async {
        await device.readPicture('docs/tide.png', kestrel, room: _room);

        expect(_asked(server), hasLength(2));
      });
    },
  );
}
