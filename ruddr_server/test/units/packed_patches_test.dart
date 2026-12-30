import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/units/packed_patches.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// An old patch is packed beside where it was, and read by the path it always
/// had (S863), wherever a stop cut its packing off.
void main() {
  final writtenAt = DateTime(2026, 12, 1, 9);
  final weekLater = DateTime(2026, 12, 8, 10);

  /// A patch of 40 KB written at 9:00 on 1 December, and what it holds.
  Future<(String, Uint8List)> oldPatch() async {
    final path = '${await newScratch('patches')}/S1.r1.patch';
    final bytes = utf8.encode('+a line of S1\n' * 2900);
    await File(path).writeAsBytes(bytes);
    await File(path).setLastModified(writtenAt);
    return (path, bytes);
  }

  /// The names beside the patch at [path], its own among them.
  List<String> namesBy(String path) => [
    for (final entry in File(path).parent.listSync())
      entry.path.split('/').last,
  ]..sort();

  group('Given a patch of 40 KB, written a week ago, at its path still,', () {
    late String path;
    late Uint8List held;

    setUp(() async {
      (path, held) = await oldPatch();
    });

    test(
      'when git\'s reader is given it, and it\'s packed before that reads it, '
      'then what it reads holds what it held.',
      () async {
        final read = await PackedPatches.reading([path], (plain) async {
          await PackedPatches.pack(path, before: weekLater);
          return File(plain.single).readAsBytes();
        });

        expect(
          [read, namesBy(path)],
          [
            held,
            ['S1.r1.patch.gz'],
          ],
        );
      },
    );

    test(
      'when somebody asks for its path, and the next packing comes that day, '
      'then it stands plain at its path.',
      () async {
        await PackedPatches.putBack(path);
        await PackedPatches.pack(path, before: weekLater);

        expect(namesBy(path), ['S1.r1.patch']);
      },
    );
  });

  group('Given a patch of 40 KB, packed a week after it was written,', () {
    late String path;
    late Uint8List held;

    setUp(() async {
      (path, held) = await oldPatch();
      await PackedPatches.pack(path, before: weekLater);
    });

    test(
      'when its folder is read, '
      'then the packed one alone is there, less than a quarter as long.',
      () {
        final names = namesBy(path);
        final length = File('$path.gz').lengthSync();

        expect(
          (names.single, length < held.length ~/ 4),
          (
            'S1.r1.patch.gz',
            true,
          ),
        );
      },
    );

    test(
      'when it\'s read by its path, '
      'then it holds what it held.',
      () async {
        final read = await PackedPatches.bytesOf(path);

        expect(read, held);
      },
    );

    test(
      'when git\'s reader is given it, '
      'then what it reads is plain, and gone after.',
      () async {
        final (at, bytes) = await PackedPatches.reading(
          [path],
          (plain) async =>
              (plain.single, await File(plain.single).readAsBytes()),
        );

        expect(
          [bytes, File(at).existsSync(), namesBy(path)],
          [
            held,
            false,
            ['S1.r1.patch.gz'],
          ],
        );
      },
    );

    test(
      'when it\'s put back, and the next packing comes that day, '
      'then it stands plain at its path.',
      () async {
        final wasPacked = await PackedPatches.putBack(path);
        await PackedPatches.pack(path, before: weekLater);

        expect([wasPacked, File(path).readAsBytesSync()], [true, held]);
      },
    );

    test(
      'when it\'s put back and read ten times at once, '
      'then each read holds what it held.',
      () async {
        final reads = [
          for (var read = 0; read < 10; read++) PackedPatches.bytesOf(path),
        ];
        await PackedPatches.putBack(path);

        expect(await Future.wait(reads), everyElement(held));
      },
    );
  });

  group(
    'Given a patch of 40 KB whose packing a stop cut off halfway, half of it packed beside it,',
    () {
      late String path;
      late Uint8List held;

      setUp(() async {
        (path, held) = await oldPatch();
        final packed = gzip.encode(held);
        await File(
          '$path.gz.part',
        ).writeAsBytes(packed.sublist(0, packed.length ~/ 2));
      });

      test(
        'when it\'s read by its path, '
        'then it holds what it held.',
        () async {
          final read = await PackedPatches.bytesOf(path);

          expect(read, held);
        },
      );

      test(
        'when it\'s packed again, '
        'then the packed one alone is there, whole.',
        () async {
          await PackedPatches.pack(path, before: weekLater);
          final read = await PackedPatches.bytesOf(path);

          expect(
            [namesBy(path), read],
            [
              ['S1.r1.patch.gz'],
              held,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a patch of 40 KB packed, the plain one there still, as a stop came between the two,',
    () {
      late String path;
      late Uint8List held;

      setUp(() async {
        (path, held) = await oldPatch();
        await File('$path.gz').writeAsBytes(gzip.encode(held));
      });

      test(
        'when it\'s packed again, '
        'then the packed one alone is there, whole.',
        () async {
          await PackedPatches.pack(path, before: weekLater);
          final read = await PackedPatches.bytesOf(path);

          expect(
            [namesBy(path), read],
            [
              ['S1.r1.patch.gz'],
              held,
            ],
          );
        },
      );
    },
  );
}
