import 'dart:async';
import 'dart:convert' show latin1;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart' show MemoryTokens;
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/phone_copy.dart' show sealedPictures;
import '../support/picture_server.dart';

// A picture crosses your connection once (A585): up as you put it in a box,
// or as its message goes, and down only where the device doesn't have it, as
// large as it's drawn. [PictureServer] counts the bytes both ways.

/// The belt's photo, as you put it in a box.
final belt = YourImage(
  name: 'belt.png',
  bytes: searchScreen(width: 1200, height: 900),
);

/// The belt as the server draws it for a bubble.
final beltDrawn = searchScreen(width: 480, height: 360);

/// The room a bubble's picture covers on a phone.
const bubble = (width: 480, height: 240);

/// Where a message of Search's is.
final inSearch = InChat(ChatState.search.id);

/// A folder of its own for a device's pictures, gone after the test.
Directory pictureFolder() {
  final folder = Directory.systemTemp.createTempSync('pictures');
  addTearDown(() {
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });
  return folder;
}

void main() {
  group("Given the belt's photo put up from Search's box,", () {
    late PictureServer server;
    late ServerBackend phone;
    late String id;

    setUp(() async {
      server = PictureServer()..drawn = beltDrawn;
      phone = ServerBackend(server);
      id = (await phone.putUpImage(belt))!;
    });

    group('when you send it with its words, and its message shows,', () {
      late Picture shown;

      setUp(() async {
        await phone.send(
          ChatState.search.id,
          'The belt.',
          images: [belt.withId(id)],
        );
        shown = await phone.readPicture(id, inSearch, room: bubble);
      });

      test('then its agent has the whole photo.', () {
        expect(server.got.single.pictures, [belt.bytes]);
      });

      test('then the photo crossed once, up.', () {
        expect(
          (up: server.up, down: server.down),
          (up: belt.bytes.length, down: 0),
        );
      });

      test("then its message shows the phone's own.", () {
        expect(shown.bytes, belt.bytes);
      });
    });

    test(
      'when you take it out of the box and put it in again, '
      'then it goes by the same picture, with nothing more to cross.',
      () async {
        final again = await phone.putUpImage(
          YourImage(name: 'belt.png', bytes: Uint8List.fromList(belt.bytes)),
        );

        expect((again, server.up), (id, belt.bytes.length));
      },
    );

    group('when your desktop, which has the same draft, sends it,', () {
      late ServerBackend desktop;
      late Picture inBox;

      setUp(() async {
        desktop = ServerBackend(server);
        inBox = await desktop.readPicture(id, const InBoxes(), room: bubble);
        await desktop.send(
          ChatState.search.id,
          'The belt.',
          images: [YourImage.kept(id: id, name: 'belt.png')],
        );
      });

      test('then its box had the photo as large as it draws it.', () {
        expect([inBox.bytes, inBox.whole], [beltDrawn, const Size(1200, 900)]);
      });

      test('then its agent has the whole photo.', () {
        expect(server.got.single.pictures, [belt.bytes]);
      });

      test('then nothing went up from the desktop.', () {
        expect(
          (up: server.up, down: server.down),
          (up: belt.bytes.length, down: beltDrawn.length),
        );
      });
    });
  });

  group("Given the belt's photo on its way up from Search's box,", () {
    late PictureServer server;
    late ServerBackend phone;
    late Completer<void> there;
    late Future<String?> up;

    setUp(() {
      there = Completer<void>();
      server = PictureServer()..upsWait.add(there.future);
      phone = ServerBackend(server);
      up = phone.putUpImage(belt);
    });

    group('when you send it before it is all up,', () {
      late int before;

      setUp(() async {
        final sent = phone.send(
          ChatState.search.id,
          'The belt.',
          images: [belt],
        );
        await pumpEventQueue();
        before = server.got.length;
        there.complete();
        await sent;
        await up;
      });

      test('then its message waited for it.', () {
        expect(before, 0);
      });

      test('then its agent has the whole photo.', () {
        expect(server.got.single.pictures, [belt.bytes]);
      });

      test('then the photo crossed once.', () {
        expect(server.up, belt.bytes.length);
      });
    });

    test(
      'when the server is lost and back with it still on its way, and you send it, '
      'then its message goes, without the one the connection took.',
      () async {
        phone.reach
          ..waits(#rows, after: Duration.zero, gone: true, now: () {})
          ..answered(#rows);

        await phone.send(ChatState.search.id, 'The belt.', images: [belt]);

        expect(server.got.single.pictures, [belt.bytes]);
        there.complete();
        await up;
      },
    );

    test('when the server is lost and back with it still on its way, '
        'then it goes on by itself, its bytes crossing once.', () async {
      phone.reach
        ..waits(#rows, after: Duration.zero, gone: true, now: () {})
        ..answered(#rows);

      await up;

      expect(
        (begun: server.begun, up: server.up),
        (begun: 2, up: belt.bytes.length),
      );
    });
  });

  test(
    "Given a connection that is cut each time 1,000 bytes of the belt's photo got there, three times, "
    'when the photo is put up, '
    'then it goes on by itself, each of its bytes crossing once.',
    () async {
      final server = PictureServer()..cutsAfter.addAll([1000, 1000, 1000]);

      await ServerBackend(server).putUpImage(belt);

      expect(
        [server.up, server.kept.values],
        [
          belt.bytes.length,
          [belt.bytes],
        ],
      );
    },
  );

  test(
    "Given a connection that is cut once 1,000 bytes of the belt's photo got there, the server out of reach since, "
    'when the server is heard again, '
    'then the photo goes on by itself, each of its bytes crossing once.',
    () async {
      final server = PictureServer()
        ..cutsAfter.add(1000)
        ..goesWithNextCut = true;
      final phone = ServerBackend(server);
      final up = phone.putUpImage(belt);
      await pumpEventQueue();
      phone.reach.waits(#rows, after: Duration.zero, gone: true, now: () {});
      final before = server.up;

      server.away = false;
      phone.reach.answered(#rows);
      await up;

      expect(
        (before: before, up: server.up, begun: server.begun),
        (before: 1000, up: belt.bytes.length, begun: 2),
      );
    },
  );

  group(
    "Given a connection that is cut once 1,000 bytes of the belt's photo got there, then twice with no more of it,",
    () {
      late PictureServer server;
      late ServerBackend phone;

      setUp(() {
        server = PictureServer()..cutsAfter.addAll([1000, 0, 0]);
        phone = ServerBackend(server);
      });

      test('when the photo is put up, '
          'then it ends as a cut connection does.', () async {
        await expectLater(
          phone.putUpImage(belt),
          throwsA(isA<wire.ServerpodClientNetworkException>()),
        );
      });

      test('when the photo is put up, and then its message goes, '
          'then the rest alone goes up.', () async {
        await expectLater(phone.putUpImage(belt), throwsA(isA<Exception>()));

        await phone.send(ChatState.search.id, 'The belt.', images: [belt]);

        expect(
          (up: server.up, pictures: server.got.single.pictures.length),
          (up: belt.bytes.length, pictures: 1),
        );
      });
    },
  );

  group(
    "Given a message of Search's sent from your phone with the belt's photo,",
    () {
      late PictureServer server;
      late String id;
      late Directory folder;
      late ServerBackend desktop;

      setUp(() async {
        server = PictureServer()..drawn = beltDrawn;
        id = (await ServerBackend(server).putUpImage(belt))!;
        server.up = 0;
        folder = pictureFolder();
        desktop = ServerBackend(
          server,
          pictures: DevicePictures(folder: folder),
        );
      });

      group('when your desktop shows it and opens it whole,', () {
        late Picture shown;
        late Picture opened;
        late int toShow;

        setUp(() async {
          shown = await desktop.readPicture(id, inSearch, room: bubble);
          toShow = server.down;
          opened = await desktop.readPicture(id, inSearch);
        });

        test('then it came down as large as it was drawn.', () {
          expect([shown.bytes, toShow], [beltDrawn, beltDrawn.length]);
        });

        test('then it knew how large the whole one is.', () {
          expect(shown.whole, const Size(1200, 900));
        });

        test('then the whole one came as it opened.', () {
          expect(opened.bytes, belt.bytes);
        });
      });

      test('when two bubbles of it show at once, '
          'then it comes down once.', () async {
        await Future.wait([
          Future.value(desktop.readPicture(id, inSearch, room: bubble)),
          Future.value(desktop.readPicture(id, inSearch, room: bubble)),
        ]);

        expect(server.down, beltDrawn.length);
      });

      group('Given the same picture also sent with another file name,', () {
        late String otherId;

        setUp(() async {
          otherId = (await ServerBackend(
            server,
          ).putUpImage(YourImage(name: 'drive-belt.png', bytes: belt.bytes)))!;
        });

        test('when the desktop opens both bubbles at once, '
            'then those bytes cross once.', () async {
          final firstArrives = Completer<void>();
          server.downsWait.add(firstArrives.future);
          final first = Future.value(
            desktop.readPicture(id, inSearch, room: bubble),
          );
          final second = Future.value(
            desktop.readPicture(otherId, inSearch, room: bubble),
          );
          firstArrives.complete();
          final shown = await Future.wait([first, second]);

          expect(
            [for (final picture in shown) picture.bytes],
            [beltDrawn, beltDrawn],
          );
          expect(server.down, beltDrawn.length);
        });
      });

      test('when Ruddr, which showed it, starts again and shows it, '
          'then nothing of it comes down again.', () async {
        final had = DevicePictures(folder: folder);
        await ServerBackend(
          server,
          pictures: had,
        ).readPicture(id, inSearch, room: bubble);
        await had.written;
        server.down = 0;

        final shown = await desktop.readPicture(id, inSearch, room: bubble);

        expect(
          [shown.bytes, shown.whole, server.down],
          [beltDrawn, const Size(1200, 900), 0],
        );
      });

      test('when Up brings it back to the box and it goes again, '
          'then none of it crosses.', () async {
        await desktop.send(
          ChatState.search.id,
          'The belt, again.',
          images: [YourImage.kept(id: id, name: 'belt.png')],
        );

        expect(
          [server.got.single.pictures.single, server.up, server.down],
          [belt.bytes, 0, 0],
        );
      });
    },
  );

  group(
    "Given a message of Search's sent from your desktop with the belt's photo,",
    () {
      late PictureServer server;
      late String id;
      late Directory folder;

      setUp(() async {
        server = PictureServer()..drawn = beltDrawn;
        id = (await ServerBackend(server).putUpImage(belt))!;
        folder = pictureFolder();
      });

      group('when your phone shows it twice,', () {
        late int cameDown;

        setUp(() async {
          final had = sealedPictures(folder);
          final phone = ServerBackend(server, pictures: had);
          await phone.readPicture(id, inSearch, room: bubble);
          await phone.readPicture(id, inSearch, room: bubble);
          await had.written;
          cameDown = server.down;
        });

        test('then it came down once.', () {
          expect(cameDown, beltDrawn.length);
        });

        test(
          "then what's on the phone's disk reads as no picture (phone-open/p3 A).",
          () {
            final [kept] = folder.listSync().cast<File>();

            expect(
              latin1.decode(kept.readAsBytesSync()),
              isNot(contains(latin1.decode(beltDrawn))),
            );
          },
        );
      });

      test(
        'when your phone showed it, and Ruddr starts again there and shows it, '
        'then nothing of it comes down again.',
        () async {
          final had = sealedPictures(folder);
          await ServerBackend(
            server,
            pictures: had,
          ).readPicture(id, inSearch, room: bubble);
          await had.written;
          server.down = 0;

          final shown = await ServerBackend(
            server,
            pictures: sealedPictures(folder),
          ).readPicture(id, inSearch, room: bubble);

          expect(
            [shown.bytes, shown.whole, server.down],
            [beltDrawn, const Size(1200, 900), 0],
          );
        },
      );
    },
  );

  group("Given a server that never takes the belt's photo,", () {
    late PictureServer server;
    late ServerBackend phone;

    setUp(() {
      server = PictureServer()
        ..never = (name: 'belt.png', why: "belt.png isn't a picture");
      phone = ServerBackend(server);
    });

    group('when it is put up and goes with its message,', () {
      late Object ofBox;
      late Object ofMessage;

      setUp(() async {
        ofBox = await phone
            .putUpImage(belt)
            .then<Object>((id) => id!)
            .catchError((Object error) => error);
        ofMessage = await phone
            .send(ChatState.search.id, 'The belt.', images: [belt])
            .then<Object>((_) => 'sent')
            .catchError((Object error) => error);
      });

      test('then both say why, for good.', () {
        expect(
          [
            for (final each in [ofBox, ofMessage])
              switch (each) {
                Refused(:final reason, :final passes) => (reason, passes),
                _ => each,
              },
          ],
          [
            ("belt.png isn't a picture.", false),
            ("belt.png isn't a picture.", false),
          ],
        );
      });

      test('then it crossed once.', () {
        expect(server.up, belt.bytes.length);
      });
    });
  });

  group(
    "Given a server that takes pictures only in what they go with, which said so of the belt's photo in Search's box,",
    () {
      late PictureServer server;
      late ServerBackend phone;

      setUp(() async {
        server = PictureServer()..onlyWithin = true;
        phone = ServerBackend(server);
        await phone.putUpImage(belt);
      });

      test(
        'when the photo goes with its message, '
        'then it crosses once, in it, and is not asked for ahead again.',
        () async {
          await phone.send(ChatState.search.id, 'The belt.', images: [belt]);

          expect(
            [server.got.single.pictures, server.up, server.begun],
            [
              [belt.bytes],
              belt.bytes.length,
              1,
            ],
          );
        },
      );

      test('when the server is lost and back as one that takes them ahead, '
          'and the photo is put up again, '
          'then it goes up ahead.', () async {
        server.onlyWithin = false;
        phone.reach
          ..waits(#rows, after: Duration.zero, gone: true, now: () {})
          ..answered(#rows);

        final id = await phone.putUpImage(belt);

        expect((id != null, server.kept.length), (true, 1));
      });
    },
  );

  test(
    "Given a message with the belt's photo that waited until the server kept the photo no more, "
    'when it goes, '
    'then its agent has the whole photo.',
    () async {
      final server = PictureServer();
      final phone = ServerBackend(server);
      final id = await phone.putUpImage(belt);
      server.kept.clear();

      await phone.send(
        ChatState.search.id,
        'The belt.',
        images: [belt.withId(id)],
      );

      expect(server.got.single.pictures, [belt.bytes]);
    },
  );

  test(
    "Given a draft from your phone whose photo the server keeps no more, and which this desktop showed whole, "
    'when the desktop sends it, '
    'then its agent has the whole photo.',
    () async {
      final server = PictureServer();
      final id = (await ServerBackend(server).putUpImage(belt))!;
      final desktop = ServerBackend(server);
      await desktop.readPicture(id, const InBoxes());
      server.kept.clear();

      await desktop.send(
        ChatState.search.id,
        'The belt.',
        images: [YourImage.kept(id: id, name: 'belt.png')],
      );

      expect(server.got.single.pictures, [belt.bytes]);
    },
  );

  group(
    "Given a paired desktop, and a message of Search's sent from your phone with the belt's photo,",
    () {
      late PictureServer server;
      late String id;
      late Directory folder;
      late DevicePictures had;
      late ServerBackend desktop;

      setUp(() async {
        server = PictureServer()..drawn = beltDrawn;
        id = (await ServerBackend(server).putUpImage(belt))!;
        folder = pictureFolder();
        had = DevicePictures(folder: folder);
        desktop = ServerBackend(server, pictures: had);
        await desktop.startPairing(
          keep: MemoryTokens('desktop-token'),
          platform: TargetPlatform.windows,
          phone: false,
        );
        await pumpEventQueue();
        server.pairingWatches.last.states.add(
          wire.PairingState(stand: wire.PairingStand.paired),
        );
        await pumpEventQueue();
      });

      test('when the desktop, which showed the photo, leaves its pairing, '
          'then nothing of the photo is left on it.', () async {
        await desktop.readPicture(id, inSearch, room: bubble);
        await had.written;
        final before = folder.listSync().length;

        await desktop.leave();
        await had.written;

        expect(
          [
            before,
            await had.read(id, room: bubble),
            await DevicePictures(folder: folder).read(id, room: bubble),
          ],
          [1, null, null],
        );
      });

      test('when it leaves its pairing with the photo still on its way down, '
          'then the photo is not kept as it comes.', () async {
        final comes = Completer<void>();
        server.downsWait.add(comes.future);
        final shown = Future.value(
          desktop.readPicture(id, inSearch, room: bubble),
        );
        await pumpEventQueue();

        await desktop.leave();
        comes.complete();
        await shown;
        await had.written;

        expect(await had.read(id, room: bubble), isNull);
      });
    },
  );

  group(
    'Given a device with room for two pictures, which kept the belt at 14:00 and the gauge at 14:05,',
    () {
      final gauge = searchScreen(width: 320, height: 160);
      final dial = searchScreen(width: 320, height: 160, dark: true);
      late Directory folder;
      late DateTime now;

      DevicePictures device() => DevicePictures(
        folder: folder,
        most: beltDrawn.length + gauge.length + dial.length ~/ 2,
        mostHeld: 0,
        clock: Clock(() => now),
      );

      setUp(() async {
        folder = pictureFolder();
        now = DateTime(2026, 11, 6, 14);
        final had = device()..keep('belt', (bytes: beltDrawn, whole: null));
        await had.written;
        now = DateTime(2026, 11, 6, 14, 5);
        had.keep('gauge', (bytes: gauge, whole: null));
        await had.written;
      });

      test('when it keeps the dial, '
          'then the belt is gone, and the gauge and the dial stay.', () async {
        now = DateTime(2026, 11, 6, 14, 10);
        final keeps = device()..keep('dial', (bytes: dial, whole: null));
        await keeps.written;

        expect(
          [
            for (final each in ['belt', 'gauge', 'dial'])
              (await device().read(each))?.bytes,
          ],
          [null, gauge, dial],
        );
      });

      test('when it shows the belt at 14:08 and keeps the dial, '
          'then the gauge is gone, and the belt and the dial stay.', () async {
        now = DateTime(2026, 11, 6, 14, 8);
        final keeps = device();
        await keeps.read('belt');
        now = DateTime(2026, 11, 6, 14, 10);
        keeps.keep('dial', (bytes: dial, whole: null));
        await keeps.written;

        expect(
          [
            for (final each in ['belt', 'gauge', 'dial'])
              (await device().read(each))?.bytes,
          ],
          [beltDrawn, null, dial],
        );
      });

      test(
        'when it shows the belt it still holds in memory at 14:08, and keeps the dial, '
        'then the gauge is gone, and the belt and the dial stay.',
        () async {
          now = DateTime(2026, 11, 6, 14);
          final holds = DevicePictures(
            folder: folder,
            most: beltDrawn.length + gauge.length + dial.length ~/ 2,
            clock: Clock(() => now),
          )..keep('belt', (bytes: beltDrawn, whole: null));
          await holds.written;
          now = DateTime(2026, 11, 6, 14, 8);
          await holds.read('belt');
          now = DateTime(2026, 11, 6, 14, 10);
          holds.keep('dial', (bytes: dial, whole: null));
          await holds.written;

          expect(
            [
              for (final each in ['belt', 'gauge', 'dial'])
                (await device().read(each))?.bytes,
            ],
            [beltDrawn, null, dial],
          );
        },
      );

      test('when its pairing ends, '
          'then it has neither.', () async {
        final had = device();
        await had.read('belt');

        had.forget();
        await had.written;

        expect(
          [
            for (final each in ['belt', 'gauge']) await had.read(each),
          ],
          [null, null],
        );
      });
    },
  );
}
