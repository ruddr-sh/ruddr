import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/pictures.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/pictures.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';
import 'support/pictures_kept.dart';

/// A picture you send goes up once, known by its bytes (S795; SPEC §12.2):
/// the server says what it has of it before any of it goes, takes the rest,
/// and keeps one file for it, whoever holds it.
void main() {
  late String folder;
  late DateTime now;
  late ChatImages images;
  late Pictures pictures;

  setUp(() async {
    folder = (await scratchFolder()).path;
    now = DateTime.utc(2026, 12, 26, 15);
    images = ChatImages(directory: folder, now: () => now);
    pictures = Pictures(images, now: () => now);
  });

  /// What [up] ended with: its answer, or its refusal's kind and words.
  Future<Object> endOf(Future<PictureUp> up) async {
    try {
      final PictureUp(:id, :got) = await up;
      return (whole: id != null, got: got);
    } on AgentException catch (error) {
      return (error.kind, error.message);
    }
  }

  /// The bytes of your boxes' picture [id].
  Uint8List kept(String id) =>
      File(images.pathIn(ImageFolder.drafts, id)).readAsBytesSync();

  group(
    'Given gauge.png, of 200,000 bytes, which the server has nothing of,',
    () {
      late Uint8List gauge;
      late String key;

      setUp(() {
        gauge = pngOf('gauge', size: 200000);
        key = pictureKey(gauge);
      });

      test(
        'when your phone begins to put it up, '
        'then the server has none of it.',
        () {
          final up = pictures.begin('gauge.png', key, gauge.length);

          expect((up.id, up.got), (null, 0));
        },
      );

      group('when all of its bytes come,', () {
        late String id;

        setUp(() async {
          final up = await pictures.take(
            'gauge.png',
            key,
            gauge.length,
            0,
            coming(gauge),
          );
          id = up.id!;
        });

        test('then your boxes hold it, byte for byte.', () {
          expect(kept(id), gauge);
        });

        test('then its id says its key and its name.', () {
          expect((pictureKeyOf(id), pictureNameOf(id)), (key, 'gauge.png'));
        });

        test(
          'then nothing of it is left but that file, which nobody writes.',
          () {
            expect(
              [
                filesUnder(folder),
                File(
                  images.pathIn(ImageFolder.drafts, id),
                ).statSync().modeString(),
              ],
              [
                [
                  ['$folder/drafts/$id'],
                ],
                'r--r--r--',
              ],
            );
          },
        );
      });

      test(
        'when its bytes come under the key of another picture, '
        'then it\'s refused as not come as it was sent, and none of it stays.',
        () async {
          final other = pictureKey(pngOf('belt', size: 200000));

          final end = await endOf(
            pictures.take('gauge.png', other, gauge.length, 0, coming(gauge)),
          );

          expect(
            [end, filesUnder(folder)],
            [
              (
                AgentErrorKind.failed,
                'image gauge.png didn\'t come as it was sent',
              ),
              isEmpty,
            ],
          );
        },
      );

      test(
        'when more bytes come than it said it has, '
        'then it\'s refused as not come as it was sent, and none of it stays.',
        () async {
          final end = await endOf(
            pictures.take('gauge.png', key, 150000, 0, coming(gauge)),
          );

          expect(
            [end, filesUnder(folder)],
            [
              (
                AgentErrorKind.failed,
                'image gauge.png didn\'t come as it was sent',
              ),
              isEmpty,
            ],
          );
        },
      );
    },
  );

  group(
    'Given gauge.png, of 200,000 bytes, whose connection was cut once 130,000 of them came,',
    () {
      late Uint8List gauge;
      late String key;

      setUp(() async {
        gauge = pngOf('gauge', size: 200000);
        key = pictureKey(gauge);
        await pictures.take(
          'gauge.png',
          key,
          gauge.length,
          0,
          coming(gauge, cutAfter: 130000),
        );
      });

      test(
        'when your phone begins to put it up again, '
        'then the server has those 130,000.',
        () {
          final up = pictures.begin('gauge.png', key, gauge.length);

          expect((up.id, up.got), (null, 130000));
        },
      );

      test(
        'when the server restarts, and the other 70,000 come, '
        'then your boxes hold it, byte for byte.',
        () async {
          final again = Pictures(
            ChatImages(directory: folder, now: () => now),
            now: () => now,
          );
          final up = await again.take(
            'gauge.png',
            key,
            gauge.length,
            130000,
            coming(Uint8List.sublistView(gauge, 130000)),
          );

          expect(kept(up.id!), gauge);
        },
      );

      test(
        'when bytes come from past what the server has, '
        'then it takes none of them, and says what it has.',
        () async {
          final end = await endOf(
            pictures.take(
              'gauge.png',
              key,
              gauge.length,
              150000,
              coming(Uint8List.sublistView(gauge, 150000)),
            ),
          );

          expect(end, (whole: false, got: 130000));
        },
      );

      test(
        'when a day passes and nothing more of it came, '
        'then what came goes.',
        () {
          now = now.add(const Duration(days: 1));

          pictures.dropComing();

          expect(filesUnder(folder), isEmpty);
        },
      );
    },
  );

  group(
    'Given gauge.png on its way up on a connection that brought 130,000 of its 200,000 bytes and then nothing,',
    () {
      late Uint8List gauge;
      late String key;
      late Future<PictureUp> dead;
      late void Function(List<int> bytes) deadBrings;
      late Future<void> Function() deadEnds;

      setUp(() async {
        gauge = pngOf('gauge', size: 200000);
        key = pictureKey(gauge);
        final connection = StreamController<List<int>>();
        deadBrings = connection.add;
        deadEnds = connection.close;
        dead = pictures.take(
          'gauge.png',
          key,
          gauge.length,
          0,
          connection.stream,
        );
        connection.add(Uint8List.sublistView(gauge, 0, 130000));
        await pumpEventQueue();
      });

      group(
        'when your phone sends the rest on another, and the first brings bytes after all,',
        () {
          late PictureUp up;
          late PictureUp late;

          setUp(() async {
            final taking = pictures.take(
              'gauge.png',
              key,
              gauge.length,
              130000,
              coming(Uint8List.sublistView(gauge, 130000)),
            );
            deadBrings(Uint8List(5000));
            up = await taking;
            await deadEnds();
            late = await dead;
          });

          test('then your boxes hold it, byte for byte.', () {
            expect(kept(up.id!), gauge);
          });

          test('then the first is told of that same picture.', () {
            expect(late.id, up.id);
          });
        },
      );
    },
  );

  group(
    'Given gauge.png in chat 7, sent there a month ago and in no box since,',
    () {
      late Uint8List gauge;
      late String sent;

      setUp(() {
        gauge = pngOf('gauge', size: 200000);
        sent = images.save(7, [
          ChatImage(name: 'gauge.png', bytes: ByteData.sublistView(gauge)),
        ]).single;
        now = now.add(const Duration(days: 30));
      });

      group('when you begin to put the same picture up as belt.png,', () {
        late PictureUp up;

        setUp(() {
          up = pictures.begin('belt.png', pictureKey(gauge), gauge.length);
        });

        test('then the server has all of it, and none of it need go.', () {
          expect((up.id == null, up.got), (false, gauge.length));
        });

        test('then it goes by the name you gave it now.', () {
          expect(pictureNameOf(up.id!), 'belt.png');
        });

        test('then the server keeps one file for the two.', () {
          expect(filesUnder(folder), [
            unorderedEquals([sent, images.pathIn(ImageFolder.drafts, up.id!)]),
          ]);
        });
      });

      test(
        'when you send it to chat 8 by the id chat 7\'s message has it by, '
        'then chat 8 has it, the same file.',
        () {
          final there = images.save(8, [
            ChatImage(
              name: 'gauge.png',
              bytes: ByteData(0),
              id: images.idOf(7, sent),
            ),
          ]).single;

          expect(FileSystemEntity.identicalSync(sent, there), isTrue);
        },
      );

      group('when it\'s sent to chat 8 too, and chat 7\'s pictures go,', () {
        late String there;

        setUp(() async {
          there = images.save(8, [
            ChatImage(name: 'gauge.png', bytes: ByteData.sublistView(gauge)),
          ]).single;
          await images.forget(7);
        });

        test('then chat 8 still has it, byte for byte.', () {
          expect(File(there).readAsBytesSync(), gauge);
        });

        test('then no other file is left.', () {
          expect(filesUnder(folder), [
            [there],
          ]);
        });
      });

      test(
        'when it\'s put up and in no box for two days, and your phone begins to put it up again by the same name, '
        'then your boxes hold it by the id your phone is told.',
        () {
          pictures.begin('gauge.png', pictureKey(gauge), gauge.length);
          now = now.add(const Duration(days: 2));
          images.dropUnheld(const {}, after: const Duration(days: 1));

          final up = pictures.begin(
            'gauge.png',
            pictureKey(gauge),
            gauge.length,
          );

          expect(kept(up.id!), gauge);
        },
      );

      test(
        'when chat 7\'s pictures go, the only ones to hold it, and your phone begins to put it up, '
        'then the server has none of it.',
        () async {
          await images.forget(7);

          final up = pictures.begin(
            'gauge.png',
            pictureKey(gauge),
            gauge.length,
          );

          expect((up.id, up.got), (null, 0));
        },
      );

      test(
        'when an agent writes into the file it was given, '
        'then the disk refuses it.',
        () {
          void write() => File(sent).writeAsStringSync('mine');

          expect(write, throwsA(isA<FileSystemException>()));
        },
      );
    },
  );

  group('Given a disk that takes no links, and gauge.png in chat 7,', () {
    late Uint8List gauge;

    setUp(() {
      gauge = pngOf('gauge', size: 200000);
      images = ChatImages(
        directory: folder,
        now: () => now,
        link: (path, name) => throw FileSystemException('link', name),
      );
      images.save(7, [
        ChatImage(name: 'gauge.png', bytes: ByteData.sublistView(gauge)),
      ]);
    });

    test(
      'when it\'s sent to chat 8 too, '
      'then chat 8 has a file of its own, byte for byte.',
      () {
        final there = images.save(8, [
          ChatImage(name: 'gauge.png', bytes: ByteData.sublistView(gauge)),
        ]).single;

        expect(
          [File(there).readAsBytesSync(), filesUnder(folder).length],
          [gauge, 2],
        );
      },
    );
  });

  test(
    'Given a picture of 20 MB and a byte, '
    'when your phone begins to put it up, '
    'then it\'s refused before any of it goes.',
    () async {
      const size = 20 * 1024 * 1024 + 1;

      final end = await endOf(
        Future(() => pictures.begin('wall.png', '0' * 20, size)),
      );

      expect(end, (AgentErrorKind.invalid, 'image wall.png is over 20 MB'));
    },
  );

  test(
    'Given notes.txt, which is no picture, '
    'when it\'s put up, '
    'then it\'s refused, and none of it stays.',
    () async {
      final notes = Uint8List.fromList(List.filled(100000, 0x61));

      final end = await endOf(
        pictures.take(
          'notes.txt',
          pictureKey(notes),
          notes.length,
          0,
          coming(notes),
        ),
      );

      expect(
        [end, filesUnder(folder)],
        [
          (
            AgentErrorKind.invalid,
            'notes.txt is not a PNG, JPEG, GIF or WebP image',
          ),
          isEmpty,
        ],
      );
    },
  );
}
