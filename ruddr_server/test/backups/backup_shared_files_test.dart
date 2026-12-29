import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/machine/libc.dart';
import 'package:test/test.dart';

import '../pages/support/kept_store.dart';
import 'support/backup_world.dart';

/// Files that are one on disk, as the pages' versions keep theirs, are one
/// in a backup too, and one again once it's restored (S788).
void main() {
  /// A data folder whose pages hold [words], each by its path, and one
  /// picture of [size] random bytes, one file on disk, at each of
  /// [pictures] (mechanics only).
  Future<String> dataFolder({
    required Map<String, String> words,
    required List<String> pictures,
    required int size,
  }) async {
    final data = await scratchFolder('data');
    makeDatabase('$data/ruddr.db', const ['a note']);
    await writeFiles(data, words);
    await writeRandom('$data/${pictures.first}', size >> 20);
    for (final name in pictures.skip(1)) {
      hardLink('$data/${pictures.first}', '$data/$name');
    }
    return data;
  }

  /// What `diff -r` says apart in the pages of [data] and [restored].
  Future<String> apart(String data, String restored) async {
    final told = await Process.run('diff', [
      '-r',
      '$data/pages',
      '$restored/pages',
    ]);
    return '${told.stdout}${told.stderr}';
  }

  group(
    'Given pages of two chats whose three versions name one picture of 1 MB, one file on disk,',
    () {
      const picture = 1 << 20;
      const pictures = [
        'pages/1/design/v1/files/chart.png',
        'pages/1/design/v2/files/chart.png',
        'pages/2/report/v1/files/plot.png',
      ];
      late String data;

      setUpAll(
        () async => data = await dataFolder(
          words: {
            'pages/1/design/v1/files/index.html': 'First.',
            'pages/1/design/v2/files/index.html': 'Second.',
            'pages/2/report/v1/files/index.html': 'A report.',
          },
          pictures: pictures,
          size: picture,
        ),
      );

      group('when a backup is taken, and restored into an empty folder,', () {
        late int size;
        late String restored;
        late String differs;

        setUpAll(() async {
          final taken = await Backups(
            dataFolder: data,
            database: '$data/ruddr.db',
            folder: () => scratchFolder('backups'),
          ).take();
          size = File(taken!).lengthSync();
          restored = await unpack(taken);
          differs = await apart(data, restored);
        });

        test('then the backup holds the picture\'s bytes once.', () {
          expect(size, inInclusiveRange(picture, picture * 3 ~/ 2));
        });

        test('then every version has its files back, byte for byte.', () {
          expect(differs, isEmpty);
        });

        test('then the picture is one file on disk again.', () {
          expect(filesOnDisk(restored, pictures), 1);
        });
      });
    },
  );

  group(
    'Given pages of two chats whose three versions name one picture of 1 MB, and a backup\'s disk that takes no links,',
    () {
      late String data;

      setUpAll(
        () async => data = await dataFolder(
          words: {
            'pages/1/design/v1/files/index.html': 'First.',
            'pages/1/design/v2/files/index.html': 'Second.',
            'pages/2/report/v1/files/index.html': 'A report.',
          },
          pictures: [
            'pages/1/design/v1/files/chart.png',
            'pages/1/design/v2/files/chart.png',
            'pages/2/report/v1/files/plot.png',
          ],
          size: 1 << 20,
        ),
      );

      test(
        'when a backup is taken, and restored into an empty folder, '
        'then every version has its files back, byte for byte.',
        () async {
          final taken = await Backups(
            dataFolder: data,
            database: '$data/ruddr.db',
            folder: () => scratchFolder('backups'),
            link: noLinks,
          ).take();
          final restored = await unpack(taken!);

          expect(await apart(data, restored), isEmpty);
        },
      );
    },
  );
}
