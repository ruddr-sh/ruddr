import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:ruddr_client/picture_calls.dart';
import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import 'chats/support/pictures_kept.dart';
import 'hc/support/waits.dart' show untilDone;
import 'pairing/support/wifi_clients.dart';
import 'server_start_test.dart' show StartedServer;
import 'support/counted_way.dart';

/// A picture crosses a device's connection once, as its own bytes (S795;
/// SPEC §12.2): through the server itself, its bytes counted on the way, by
/// the calls the app makes.
void main() {
  group(
    'Given the compiled server with its Wi-Fi listener, your desktop and your phone paired, and a photo of 3000 by 2000,',
    () {
      late StartedServer server;
      late CountedWay way;
      late Uint8List photo;
      late String app;
      late String phone;
      late String key;

      /// The calls of the device with [token], none for one with none,
      /// through [way].
      PictureCalls callsOf(String? token) {
        final client = Client(way.host)..authKeyProvider = PairedKey(token);
        final calls = PictureCalls(() => client);
        addTearDown(() {
          calls.close();
          client.close();
        });
        return calls;
      }

      setUpAll(() async {
        server = await startWithWifi();
        way = await CountedWay.to(server.port);
        app = await server.appToken;
        final qr = await onApi(server, app, (client) => client.pairing.code());
        key = qr.key!;
        phone = await onWifi(
          server,
          key,
          null,
          (client) => client.pairing.claim(DevicePlatform.android, qr.code),
        );
        photo = photoOf(3000, 2000);
      });

      group(
        'when your phone puts it up, your desktop reads it whole and at 480 by 240, and your phone puts it up again,',
        () {
          late String id;
          late String again;
          late PictureRead whole;
          late PictureRead smaller;
          late int up;
          late int wholeDown;
          late int smallerDown;
          late int againUp;
          late List<int> told;

          setUpAll(() async {
            told = [];
            final onPhone = callsOf(phone);
            final onDesktop = callsOf(app);
            (answer: id, :up, down: _) = await way.count(
              () => onPhone.putUp('IMG_7.jpg', photo, onSent: told.add),
            );
            (answer: whole, up: _, down: wholeDown) = await way.count(
              () => onDesktop.read(id, place: const PicturePlace.boxes()),
            );
            (answer: smaller, up: _, down: smallerDown) = await way.count(
              () => onDesktop.read(
                id,
                place: const PicturePlace.boxes(),
                width: 480,
                height: 240,
              ),
            );
            (answer: again, up: againUp, down: _) = await way.count(
              () => onPhone.putUp('IMG_7.jpg', photo),
            );
          });

          test('then it went up as its own bytes, and no more than 3 KB.', () {
            expect(up - photo.length, inInclusiveRange(0, 3000));
          });

          test('then your phone was told how much was there, to the end.', () {
            expect(told.last, photo.length);
          });

          test('then your desktop has it whole, byte for byte.', () {
            expect(whole.bytes, photo);
          });

          test(
            'then it came down as its own bytes, and no more than 3 KB.',
            () {
              expect(wholeDown - photo.length, inInclusiveRange(0, 3000));
            },
          );

          test('then the smaller one covers 480 by 240.', () {
            final image = img.decodeImage(smaller.bytes)!;

            expect((image.width, image.height), (480, 320));
          });

          test('then the smaller one names the whole one\'s size.', () {
            expect(smaller.whole, (width: 3000, height: 2000));
          });

          test('then the smaller one took less than a fifth of it.', () {
            expect(smallerDown, lessThan(photo.length / 5));
          });

          test('then none of it went up again.', () {
            expect(againUp, lessThan(3000));
          });

          test('then it has the same id as before.', () {
            expect(again, id);
          });
        },
      );

      test(
        'when your phone, on your Wi-Fi, puts another up and reads it back, '
        'then it has it whole, byte for byte.',
        () async {
          final other = photoOf(1200, 900);
          final read = await onWifi(server, key, phone, (client) async {
            final calls = PictureCalls(() => client);
            addTearDown(calls.close);
            final id = await calls.putUp('IMG_8.jpg', other);
            return calls.read(id, place: const PicturePlace.boxes());
          });

          expect(read.bytes, other);
        },
      );

      test(
        'when a file of 300,000 bytes that is no picture is put up, '
        'then it\'s refused for good, saying why.',
        () async {
          final notes = Uint8List(300000);

          final refused = await callsOf(phone)
              .putUp('notes.txt', notes)
              .then<Object>((id) => id, onError: (Object error) => error);

          expect(
            refused,
            isA<AgentException>()
                .having((it) => it.kind, 'kind', AgentErrorKind.invalid)
                .having(
                  (it) => it.message,
                  'message',
                  'notes.txt is not a PNG, JPEG, GIF or WebP image',
                ),
          );
        },
      );

      test(
        'when your phone reads a picture the server never had, '
        'then it\'s refused as not found.',
        () async {
          final refused = await callsOf(phone)
              .read(
                '20261226T150000.000Z-k${pictureKey([1])}-gone.png',
                place: const PicturePlace.chat(7),
              )
              .then<Object>((read) => read, onError: (Object error) => error);

          expect(
            refused,
            isA<AgentException>().having(
              (it) => it.kind,
              'kind',
              AgentErrorKind.notFound,
            ),
          );
        },
      );

      test(
        'when a call with no token brings the bytes of a picture, '
        'then it\'s refused, and the server keeps none of them.',
        () async {
          final other = photoOf(1000, 800);
          final http = HttpClient();
          addTearDown(() => http.close(force: true));

          final request = await http.postUrl(
            Uri.parse(way.host).replace(
              path: 'pictureBytes/send',
              queryParameters: {
                'name': 'IMG_9.jpg',
                'key': pictureKey(other),
                'size': '${other.length}',
                'from': '0',
              },
            ),
          );
          request.add(other);
          final answer = await untilDone(request.close(), 'the answer');
          await untilDone(answer.drain<void>(), 'its body');

          expect(
            [
              answer.statusCode,
              Directory(server.images).existsSync() &&
                  filesUnder(server.images).any(
                    (names) => names.first.contains(pictureKey(other)),
                  ),
            ],
            [HttpStatus.unauthorized, false],
          );
        },
      );
    },
  );
}
