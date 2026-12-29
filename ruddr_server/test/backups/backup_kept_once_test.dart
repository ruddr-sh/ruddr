// Its first test that takes a backup in a process of its own compiles that
// program, once the builds other tests asked for before are done, as they go
// one at a time (tool/test_build.sh): its limit holds them all.
@Timeout(Duration(minutes: 15))
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/file_bytes.dart';
import 'package:ruddr_server/src/machine/libc.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/server_process.dart' show compiledServer;
import 'support/backup_world.dart';

/// What takes room in the data folder goes into the backups once, in `kept/`
/// beside them (S841): each backup names the files it needs there, restores
/// whole, and a file stays for as long as a backup that stands names it.
void main() {
  late String data;
  late String folder;
  late List<String> said;
  late DateTime clock;
  late Backups backups;

  setUp(() async {
    data = await scratchFolder('data');
    folder = await scratchFolder('backups');
    said = [];
    makeDatabase('$data/ruddr.db', const ['a note']);
    backups = Backups(
      dataFolder: data,
      database: '$data/ruddr.db',
      folder: () async => folder,
      now: () => clock,
      log: said.add,
    );
  });

  /// Takes the backup of [hour] o'clock, and gives its path; null when it
  /// failed.
  Future<String?> takeAt(int hour) {
    clock = DateTime.utc(2026, 11, 23, hour);
    return backups.take();
  }

  /// The path of the backup of [hour] o'clock.
  String backupOf(int hour) =>
      '$folder/${Backups.nameAt(DateTime.utc(2026, 11, 23, hour))}';

  group(
    'Given a page\'s picture of 1 MB, of 20 November at 9:30, yours alone to read, and its words, in the backup of 10:00,',
    () {
      final writtenAt = DateTime(2026, 11, 20, 9, 30);

      setUp(() async {
        await writeRandom('$data/pages/2/1/picture.png', 1);
        await writeFiles(data, {'pages/2/1/page.md': 'a page'});
        await File('$data/pages/2/1/picture.png').setLastModified(writtenAt);
        await Process.run('chmod', ['600', '$data/pages/2/1/picture.png']);
        await takeAt(10);
      });

      group('when the backup of 11:00 is taken with nothing new since,', () {
        late DateTime keptAt;
        late int size;

        setUp(() async {
          keptAt = File(keptIn(folder).single).lastModifiedSync();
          size = File((await takeAt(11))!).lengthSync();
        });

        test('then the picture is kept beside both, as it was written.', () {
          expect(File(keptIn(folder).single).lastModifiedSync(), keptAt);
        });

        test('then the backup of 11:00 itself holds none of its bytes.', () {
          expect(size, lessThan(1 << 18));
        });

        test('then either of the two restores the page whole.', () async {
          final first = await unpack(backupOf(10));
          final second = await unpack(backupOf(11));

          expect(
            [
              await apart('$data/pages', '$first/pages'),
              await apart('$data/pages', '$second/pages'),
            ],
            ['', ''],
          );
        });

        test(
          'then the picture comes back with its time and its rights.',
          () async {
            final restored = await unpack(backupOf(11));

            final now = FileStat.statSync('$restored/pages/2/1/picture.png');
            expect((now.modified, now.modeString()), (writtenAt, 'rw-------'));
          },
        );
      });

      test(
        'when another server takes that of 11:00, as after a restart, '
        'then the picture is kept beside both, as it was written.',
        () async {
          final keptAt = File(keptIn(folder).single).lastModifiedSync();

          clock = DateTime.utc(2026, 11, 23, 11);
          await Backups(
            dataFolder: data,
            database: '$data/ruddr.db',
            folder: () async => folder,
            now: () => clock,
          ).take();

          expect(File(keptIn(folder).single).lastModifiedSync(), keptAt);
        },
      );

      group(
        'when the picture becomes another, and the backup of 11:00 is taken,',
        () {
          late List<int> before;

          setUp(() async {
            before = File('$data/pages/2/1/picture.png').readAsBytesSync();
            await writeRandom('$data/pages/2/1/picture.png', 1);
            await takeAt(11);
          });

          test(
            'then each of the two restores the picture of its hour.',
            () async {
              final first = await unpack(backupOf(10));
              final second = await unpack(backupOf(11));

              expect(
                [
                  File('$first/pages/2/1/picture.png').readAsBytesSync(),
                  File('$second/pages/2/1/picture.png').readAsBytesSync(),
                ],
                [before, File('$data/pages/2/1/picture.png').readAsBytesSync()],
              );
            },
          );
        },
      );

      test(
        'when the backups\' folder is copied elsewhere, and goes from where it was, '
        'then the copy restores the page whole.',
        () async {
          final elsewhere = await scratchFolder('elsewhere');
          await Process.run('cp', ['-r', '$folder/.', elsewhere]);
          await Directory(folder).rename('$folder.gone');
          addTearDown(() => Directory('$folder.gone').rename(folder));

          final restored = await unpack(
            '$elsewhere/ruddr-2026-11-23T100000Z.tar.gz',
          );

          expect(await apart('$data/pages', '$restored/pages'), isEmpty);
        },
      );

      group(
        'when a byte of it goes wrong on the backups\' disk, and that of 11:00 is taken,',
        () {
          setUp(() async {
            damageByte(keptIn(folder).single, at: 500000);
            await takeAt(11);
          });

          test('then both restore the page whole again.', () async {
            final first = await unpack(backupOf(10));
            final second = await unpack(backupOf(11));

            expect(
              [
                await apart('$data/pages', '$first/pages'),
                await apart('$data/pages', '$second/pages'),
              ],
              ['', ''],
            );
          });

          test('then the server\'s log says so, and to check that disk.', () {
            expect(said, [
              '1 of the files in $folder/kept read back wrong, so check its '
                  'disk: 1 written again',
            ]);
          });
        },
      );
    },
  );

  group(
    'Given a picture of 1 MB in the backup of 10:00, deleted before that of 11:00,',
    () {
      late List<int> picture;

      setUp(() async {
        await writeRandom('$data/images/picture.png', 1);
        picture = File('$data/images/picture.png').readAsBytesSync();
        await takeAt(10);
        File('$data/images/picture.png').deleteSync();
        await takeAt(11);
      });

      test(
        'when the backup of 12:00 fails, its database corrupted, '
        'then that of 10:00 still restores the picture whole.',
        () async {
          makeDatabaseUnreadable('$data/ruddr.db');
          final taken = await takeAt(12);

          final restored = await unpack(backupOf(10));
          expect(
            [taken, File('$restored/images/picture.png').readAsBytesSync()],
            [null, picture],
          );
        },
      );

      test(
        'when those of 12:00 and 13:00 are taken, so that no backup that stands names it, '
        'then the picture is gone from beside them.',
        () async {
          await takeAt(12);
          await takeAt(13);

          expect(keptIn(folder), isEmpty);
        },
      );
    },
  );

  test(
    'Given the backups of 10:00 and 11:00, which hold a picture of 1 MB deleted since, '
    'when a server started since takes that of 12:00, the backups\' folder not to be listed till its files are together, '
    'then that of 11:00 still restores the picture whole.',
    () async {
      await writeRandom('$data/images/picture.png', 1);
      final picture = await File('$data/images/picture.png').readAsBytes();
      await takeAt(10);
      await takeAt(11);
      await File('$data/images/picture.png').delete();
      // One file under two names, whose link is made once the first is staged.
      await writeFiles(data, {'state/one.txt': 'a note'});
      hardLink('$data/state/one.txt', '$data/state/two.txt');
      addTearDown(() => chmod(folder, 0x1c0));

      chmod(folder, 0x0c0);
      await Backups(
        dataFolder: data,
        database: '$data/ruddr.db',
        folder: () async => folder,
        now: () => DateTime.utc(2026, 11, 23, 12),
        link: _listedFrom(folder),
      ).take();
      final restored = await unpack(backupOf(11));

      expect(File('$restored/images/picture.png').readAsBytesSync(), picture);
    },
  );

  test(
    'Given a role of 32 KB in the backup of 10:00, written anew since with as many letters, its time put back, '
    'when that of 11:00 is taken, '
    'then each restores the role as it was at its hour.',
    () async {
      final writtenAt = DateTime(2026, 11, 20, 9, 30);
      final role = File('$data/roles/reviewer.md');
      await writeFiles(data, {'roles/reviewer.md': 'a' * (32 << 10)});
      await role.setLastModified(writtenAt);
      await takeAt(10);
      await role.writeAsString('b' * (32 << 10));
      await role.setLastModified(writtenAt);
      await takeAt(11);

      final roles = [
        for (final hour in [10, 11])
          File(
            '${await unpack(backupOf(hour))}/roles/reviewer.md',
          ).readAsStringSync(),
      ];

      expect(roles, ['a' * (32 << 10), 'b' * (32 << 10)]);
    },
  );

  group(
    'Given two pictures of 32 KB that differ, of one size and one sum,',
    () {
      setUp(() {
        final (one, other) = _ofOneSum(32 << 10);
        if (FileBytes.sumIn(one) != FileBytes.sumIn(other)) {
          throw StateError('their sums differ');
        }
        Directory('$data/images').createSync();
        File('$data/images/one.png').writeAsBytesSync(one);
        File('$data/images/other.png').writeAsBytesSync(other);
      });

      test(
        'when a backup is taken, '
        'then it restores each of them as it was.',
        () async {
          final taken = await takeAt(10);

          final restored = await unpack(taken!);
          expect(await apart('$data/images', '$restored/images'), isEmpty);
        },
      );
    },
  );

  group(
    'Given 48 pictures of 32 KB in the backup of 0:00, one of them with a byte wrong on the backups\' disk since,',
    () {
      late List<String> kept;

      setUp(() async {
        for (var n = 1; n <= 48; n++) {
          await File('$data/images/$n.png')
              .create(recursive: true)
              .then((file) => file.writeAsBytes(_noise(n, 32 << 10)));
        }
        await takeAt(0);
        kept = keptIn(folder);
        damageByte(kept[31], at: 1000);
      });

      test(
        'when a day of backups is taken, '
        'then one of them found it, and the last restores all 48 whole.',
        () async {
          for (var hour = 1; hour <= 24; hour++) {
            await takeAt(hour);
          }

          final restored = await unpack(backupOf(24));
          expect(
            [said, await apart('$data/images', '$restored/images')],
            [
              [
                '1 of the files in $folder/kept read back wrong, so check its '
                    'disk: 1 written again',
              ],
              '',
            ],
          );
        },
      );

      test(
        'when each picture is written anew as it was, and the backup of 1:00 is taken, '
        'then that one found it, and restores all 48 whole.',
        () async {
          for (var n = 1; n <= 48; n++) {
            await File(
              '$data/images/$n.png',
            ).writeAsBytes(_noise(n, 32 << 10));
          }
          await takeAt(1);

          final restored = await unpack(backupOf(1));
          expect(
            [said, await apart('$data/images', '$restored/images')],
            [
              [
                '1 of the files in $folder/kept read back wrong, so check its '
                    'disk: 1 written again',
              ],
              '',
            ],
          );
        },
      );
    },
  );

  group(
    'Given the backups of 10:00 and 11:00, which hold a picture of 1 MB, and another picture since,',
    () {
      late List<String> kept;

      setUp(() async {
        await writeRandom('$data/images/first.png', 1);
        await takeAt(10);
        await takeAt(11);
        kept = keptIn(folder);
        await writeRandom('$data/images/second.png', 1);
      });

      group(
        'when the backup of 12:00 is taken, its folder taking the picture but not the archive,',
        () {
          late String? taken;

          setUp(() async {
            await Process.run('chmod', ['555', folder]);
            taken = await takeAt(12);
          });

          test(
            'then none is taken, and nothing it wrote is left beside the two.',
            () {
              expect([taken, keptIn(folder)], [null, kept]);
            },
          );

          test(
            'then that of 11:00 still restores the first picture whole.',
            () async {
              final restored = await unpack(backupOf(11));

              expect(
                File('$restored/images/first.png').readAsBytesSync(),
                File('$data/images/first.png').readAsBytesSync(),
              );
            },
          );
        },
      );

      group(
        'when the backup of 12:00 is taken, its folder refusing the picture,',
        () {
          late String? taken;

          setUp(() async {
            await Process.run('chmod', ['555', '$folder/kept']);
            taken = await takeAt(12);
          });

          test(
            'then none is taken, and those of 10:00 and 11:00 stay as they were.',
            () {
              expect(
                [taken, namesIn(folder), keptIn(folder)],
                [
                  null,
                  [
                    'kept',
                    'ruddr-2026-11-23T100000Z.tar.gz',
                    'ruddr-2026-11-23T110000Z.tar.gz',
                  ],
                  kept,
                ],
              );
            },
          );

          test(
            'then the server\'s log says writing it into the folder failed.',
            () {
              expect(said, [
                'the backup of 2026-11-23 12:00 UTC failed: writing it into '
                    '$folder failed: Permission denied; the last good one stays, '
                    '$folder/ruddr-2026-11-23T110000Z.tar.gz',
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given the backups of 10:00 and 11:00, which hold a picture, and 400 more of 64 KB since,',
    () {
      setUp(() async {
        await writeRandom('$data/images/first.png', 1);
        await takeAt(10);
        await takeAt(11);
        for (var n = 1; n <= 400; n++) {
          File('$data/images/$n.png').writeAsBytesSync(_noise(n, 64 << 10));
        }
      });

      group(
        'when the server is killed as the backup of 12:00 has some of them beside the two,',
        () {
          late int written;

          setUp(() async {
            written = await _killedOnceKept(
              data: data,
              folder: folder,
              at: '2026-11-23T12:00:00Z',
              atLeast: 20,
            );
          });

          test(
            'then it had not written them all, and no backup of 12:00 is there.',
            () {
              expect(
                [written, namesIn(folder)],
                [
                  lessThan(401),
                  [
                    'kept',
                    'ruddr-2026-11-23T100000Z.tar.gz',
                    'ruddr-2026-11-23T110000Z.tar.gz',
                  ],
                ],
              );
            },
          );

          test(
            'then that of 11:00 still restores the first picture whole.',
            () async {
              final restored = await unpack(backupOf(11));

              expect(
                File('$restored/images/first.png').readAsBytesSync(),
                File('$data/images/first.png').readAsBytesSync(),
              );
            },
          );

          test(
            'then that of 13:00 takes them all, and restores them whole.',
            () async {
              final taken = await takeAt(13);

              expect(
                await apart('$data/images', '${await unpack(taken!)}/images'),
                isEmpty,
              );
            },
          );
        },
      );
    },
  );
}

/// Links a file, and has [folder] listed again from then on: it holds the
/// path alone, as what goes to another isolate must.
LinkFile _listedFrom(String folder) => (from, to) {
  chmod(folder, 0x1c0);
  hardLink(from, to);
};

/// Two lots of [size] bytes that differ in their first sixteen alone, whose
/// sums are one ([FileBytes.sumIn]): the second word of each takes back what
/// the first made different.
(Uint8List, Uint8List) _ofOneSum(int size) {
  int after(int word) =>
      FileBytes.sumIn((Uint64List(1)..[0] = word).buffer.asUint8List());
  Uint8List begun(int first, int second) {
    final bytes = Uint8List(size);
    bytes.buffer.asUint64List()
      ..[0] = first
      ..[1] = second;
    return bytes;
  }

  return (begun(1, after(1)), begun(2, after(2)));
}

/// [size] bytes that differ for each [n], and that gzip can't shrink much.
List<int> _noise(int n, int size) {
  var last = n * 2654435761 & 0x7fffffff;
  return [
    for (var at = 0; at < size; at++)
      (last = (last * 1103515245 + 12345) & 0x7fffffff) >> 16 & 0xff,
  ];
}

/// Takes the backup of [at] in a process of its own, as the server does, and
/// kills it once [atLeast] files are kept in [folder] beside the backups;
/// gives how many were by then.
Future<int> _killedOnceKept({
  required String data,
  required String folder,
  required String at,
  required int atLeast,
}) async {
  final program = await compiledServer(
    target: 'test/backups/support/take_backup.dart',
  );
  final process = await Process.start(program, [
    data,
    '$data/ruddr.db',
    folder,
    at,
  ]);
  unawaited(process.stdout.drain<void>());
  unawaited(process.stderr.drain<void>());
  await until(
    () => keptIn(folder).length >= atLeast,
    what: '$atLeast files kept beside the backups',
  );
  process.kill(ProcessSignal.sigkill);
  await untilDone(process.exitCode, 'the killed backup to be gone');
  return keptIn(folder).length;
}
