import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/picture_calls.dart';
import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_client/ruddr_client.dart'
    show ServerpodClientNetworkException;
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/pictures.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show PictureUp;
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import 'support/pictures_kept.dart';
import 'support/slow_way.dart';

/// A picture goes up over a slow connection (S795): no end puts a time on
/// the whole of it, only on silence, and one that's cut goes on from the
/// bytes there. The calls are the app's, the store the server's, and the
/// minutes pass on a clock of their own.
void main() {
  late ChatImages images;
  late Pictures pictures;

  setUp(() async {
    images = ChatImages(directory: (await scratchFolder()).path);
    pictures = Pictures(images);
  });

  group(
    'Given a photo of 3 MB, and a connection that brings 12 KB a second and holds 1 MB on its way,',
    () {
      late Uint8List photo;
      late SlowWay way;
      late PictureCalls phone;

      setUp(() {
        photo = pngOf('photo', size: 3000000);
        way = SlowWay(pictures, perSecond: 12000, holds: 1000000);
        final client = phoneOn(way);
        phone = PictureCalls(() => client, connect: () => way);
      });

      Future<Object> putUp() => phone.putUp('IMG_7.png', photo);

      /// The bytes of your boxes' picture [id].
      Uint8List kept(Object id) =>
          File(images.pathIn(ImageFolder.drafts, '$id')).readAsBytesSync();

      group('when your phone puts it up,', () {
        late Object id;
        late Duration took;

        setUp(() async {
          (end: id, :took) = await way.onItsClock(putUp);
        });

        test('then the server has it whole, byte for byte.', () {
          expect(kept(id), photo);
        });

        test('then it took the four minutes its bytes need.', () {
          expect(took.inMinutes, 4);
        });

        test('then its bytes went once.', () {
          expect(way.brought, photo.length);
        });
      });

      group(
        'when it\'s cut after two minutes, and your phone puts it up again,',
        () {
          late Object first;
          late Object id;

          setUp(() async {
            (end: first, took: _) = await way.onItsClock(
              putUp,
              at: (const Duration(minutes: 2), way.cut),
            );
            (end: id, took: _) = await way.onItsClock(putUp);
          });

          test('then the first ends as a connection\'s end.', () {
            expect(first, isA<ServerpodClientNetworkException>());
          });

          test('then the server has it whole, byte for byte.', () {
            expect(kept(id), photo);
          });

          test('then what was there didn\'t go again.', () {
            expect(way.brought, photo.length);
          });
        },
      );

      test(
        'when it goes dead after two minutes, '
        'then your phone ends it as a connection\'s end, before a third.',
        () async {
          final (:end, :took) = await way.onItsClock(
            putUp,
            at: (const Duration(minutes: 2), way.goDead),
          );

          expect(
            [end, took],
            [
              isA<ServerpodClientNetworkException>(),
              lessThan(const Duration(minutes: 3)),
            ],
          );
        },
      );
    },
  );

  test(
    'Given gauge.png going up, 130,000 of its 200,000 bytes there, '
    'when its connection brings nothing more, '
    'then the server ends it within two minutes, and keeps those 130,000.',
    () async {
      final gauge = pngOf('gauge', size: 200000);
      final key = pictureKey(gauge);
      final connection = StreamController<List<int>>()
        ..add(Uint8List.sublistView(gauge, 0, 130000));

      final (:end, :took) = await onAClock(
        () => pictures.take(
          'gauge.png',
          key,
          gauge.length,
          0,
          connection.stream,
        ),
      );

      expect(
        [
          (end as PictureUp).got,
          pictures.begin('gauge.png', key, gauge.length).got,
          took,
        ],
        [130000, 130000, lessThan(const Duration(minutes: 2))],
      );
    },
  );
}
