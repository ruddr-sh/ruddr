// Its first test that takes a backup in a process of its own compiles that
// program, once the builds other tests asked for before are done, as they go
// one at a time (tool/test_build.sh): its limit holds them all.
@Timeout(Duration(minutes: 15))
library;

import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/server_process.dart' show compiledServer;
import '../support/windows_disk.dart';
import 'support/backup_world.dart';

/// Ruddr's own data, backed up every hour (S176; backup/p1 A): the
/// database through SQLite's online backup, with the folders only Ruddr
/// holds, one archive at a time into the backups folder, whole, two kept.
/// Each runs on scratch folders: nothing reaches the owner's data folder or
/// Windows' (AGENTS.md).
void main() {
  withServerpod(
    'Backups of the server\'s database',
    (sessionBuilder, _) {
      group(
        'Given the server writing devices one after another, and a data folder beside its database,',
        () {
          late Backups backups;
          late String database;
          var writing = true;
          var written = 0;

          setUpAll(() async {
            final session = sessionBuilder.build();
            final config = session.serverpod.config.database!;
            database = (config as SqliteDatabaseConfig)
                .withResolvedLocalPath(session.serverpod.serverDirectory.path)
                .filePath;
            backups = Backups(
              dataFolder: await scratchFolder('data'),
              database: database,
              folder: () => scratchFolder('backups'),
              now: () => DateTime.utc(2026, 11, 23, 10),
            );
            final writer = () async {
              final writes = sessionBuilder.build();
              while (writing) {
                await Device.db.insertRow(
                  writes,
                  Device(
                    platform: DevicePlatform.android,
                    fcmToken: 'token-${written + 1}',
                    registeredAt: DateTime.now().toUtc(),
                  ),
                );
                written++;
              }
            }();
            addTearDown(() async {
              writing = false;
              await writer;
            });
          });

          group(
            'when a backup is taken once its 20th write is committed, as its writes go on,',
            () {
              late int committed;
              late int afterwards;
              late List<String> integrity;
              late List<String> tokens;

              setUpAll(() async {
                await until(() => written >= 20, what: 'the 20th write');
                committed = written;
                final taken = await backups.take();
                afterwards = written;
                final unpacked = await unpack(taken!);
                integrity = integrityOf('$unpacked/ruddr.db');
                tokens = rowsOf('$unpacked/ruddr.db', 'device', 'fcmToken');
              });

              test('then its database passes SQLite\'s integrity check.', () {
                expect(integrity, ['ok']);
              });

              test(
                'then it holds each write committed before it began, the last of them too.',
                () {
                  expect(tokens.take(committed), [
                    for (var n = 1; n <= committed; n++) 'token-$n',
                  ]);
                },
              );

              test('then the server\'s writes went on while it was taken.', () {
                expect(afterwards, greaterThan(committed));
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  group(
    'Given a data folder holding its database, open with its -wal and -shm and a note in its log, the folders and files only Ruddr holds, and those git or a build brings back,',
    () {
      late String data;

      setUpAll(() async {
        data = await scratchFolder('data');
        makeDatabase('$data/ruddr.db', const []);
        final open = sqlite3.open('$data/ruddr.db');
        addTearDown(open.close);
        open
          ..execute('PRAGMA journal_mode = WAL')
          ..execute('PRAGMA wal_autocheckpoint = 0')
          ..execute("INSERT INTO note (text) VALUES ('the note in the log')");
        await writeFiles(data, {
          'decisions/3/1/decision.md': 'a decision',
          'pages/2/1/page.md': 'a page',
          'units/5/S1.md': 'a brief',
          'state/2/5/state.json': '{}',
          'images/5.items.jsonl': '{}\n',
          'threads/5/1.json': '{}',
          'artifacts/artifact/a1/1.png': 'a picture',
          'links/5.json': '{}',
          'roles/coordinator.md': 'a role',
          'roles.shipped': 'abc  coordinator.md\n',
          'teams/review.yaml': 'a team',
          'team.yaml': 'stall: 15m\n',
          'after-land/kestrel.sh': '#!/bin/sh\n',
          'settings.yaml': 'port: 8741\n',
          'star.json': '{}',
          'config/models.yaml': 'models',
          'reviews/bases/1/base.json': '{}',
          'bundle/bin/main': 'a server',
          'hooks/statusline.sh': '#!/bin/sh\n',
          'migrations/20261110200152412/migration.sql': '-- a migration',
          'maps/5.json': '{}',
          'work/5.json': '{}',
          'call-times/2026-11-23T21.jsonl': '{}\n',
          'frame-times/2026-11-23T21.jsonl': '{}\n',
          'port': '8740\n',
          'uninstall.sh': '#!/bin/sh\n',
          'restore.sh': '#!/bin/sh\n',
          'ruddr.db.before-s52-2026-11-10': 'a copy by hand',
        });
      });

      group('when a backup is taken,', () {
        late List<String> files;
        late List<String> notes;

        setUpAll(() async {
          final backups = Backups(
            dataFolder: data,
            database: '$data/ruddr.db',
            folder: () => scratchFolder('backups'),
          );
          final taken = await backups.take();
          files = await filesIn(taken!);
          notes = rowsOf('${await unpack(taken)}/ruddr.db', 'note', 'text');
        });

        test(
          'then it holds the database and the folders and files only Ruddr holds, none git or a build brings back.',
          () {
            expect(files, [
              'after-land/kestrel.sh',
              'artifacts/artifact/a1/1.png',
              'config/models.yaml',
              'decisions/3/1/decision.md',
              'images/5.items.jsonl',
              'links/5.json',
              'pages/2/1/page.md',
              'roles.shipped',
              'roles/coordinator.md',
              'ruddr.db',
              'settings.yaml',
              'star.json',
              'state/2/5/state.json',
              'team.yaml',
              'teams/review.yaml',
              'threads/5/1.json',
              'units/5/S1.md',
            ]);
          },
        );

        test('then its database holds the note its log held.', () {
          expect(notes, ['the note in the log']);
        });
      });
    },
  );

  final anotherDisk = onAnotherDisk(Directory.systemTemp.path);

  group(
    'Given a data folder on one disk, and a backups folder on another, as Windows\' is to WSL\'s,',
    () {
      late String data;
      late String folder;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups', parent: anotherDisk);
        makeDatabase('$data/ruddr.db', const ['a note']);
        await writeFiles(data, {'pages/2/1/page.md': 'a page'});
      });

      group('when a backup is taken while the backups folder is watched,', () {
        late String taken;
        late List<String> arrivals;
        late List<String> files;

        setUpAll(() async {
          final events = <FileSystemEvent>[];
          final watching = Directory(folder).watch().listen(events.add);
          final backups = Backups(
            dataFolder: data,
            database: '$data/ruddr.db',
            folder: () async => folder,
            now: () => DateTime.utc(2026, 11, 23, 10),
          );
          taken = (await backups.take())!;
          await until(
            () => events.any(
              (event) =>
                  event is FileSystemMoveEvent && event.destination == taken,
            ),
            what: 'the backup to come in',
          );
          await watching.cancel();
          arrivals = [
            for (final event in events)
              if (event is FileSystemMoveEvent && event.destination == taken)
                'renamed from ${event.path.substring(folder.length + 1)}'
              else if (event.path == taken)
                'written',
          ];
          files = await filesIn(taken);
        });

        test(
          'then it comes in under its name by the rename of its whole copy, never written there under it.',
          () {
            expect(arrivals, [
              'renamed from .ruddr-2026-11-23T100000Z.tar.gz.part',
            ]);
          },
        );

        test('then it reads back whole, with the database and the page.', () {
          expect(files, ['pages/2/1/page.md', 'ruddr.db']);
        });

        test('then the backups folder holds it alone, no copy beside it.', () {
          expect(namesIn(folder), ['ruddr-2026-11-23T100000Z.tar.gz']);
        });
      });
    },
    skip: anotherDisk == null ? 'one disk alone is in reach' : false,
  );

  group(
    'Given a data folder with a database and a 1 MiB picture and a backup disk that refuses writes over 32 KiB,',
    () {
      late String data;
      late String folder;
      late Map<String, String> onWindows;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups', parent: anotherDisk);
        makeDatabase('$data/ruddr.db', const ['a note']);
        await writeRandom('$data/images/picture.png', 1);
        onWindows = await windowsDisk(folder);
      });

      group('when the server takes a backup,', () {
        late ProcessResult taking;
        late List<String> names;
        late List<String> files;

        setUpAll(() async {
          taking = await Process.run(
            await compiledServer(
              target: 'test/backups/support/take_backup.dart',
            ),
            [data, '$data/ruddr.db', folder, '2026-11-23T10:00:00Z'],
            environment: onWindows,
          );
          names = namesIn(folder);
          final archive = File('$folder/ruddr-2026-11-23T100000Z.tar.gz');
          files = archive.existsSync()
              ? namesIn(await unpack(archive.path))
              : const [];
        });

        test('then it reports success without an error.', () {
          expect((taking.exitCode, taking.stderr), (0, ''));
        });

        test(
          'then the backup disk holds only the finished backup and what it keeps beside it.',
          () {
            expect(names, ['kept', 'ruddr-2026-11-23T100000Z.tar.gz']);
          },
        );

        test(
          'then the backup reads back with the database and the picture.',
          () {
            expect(files, ['images', 'ruddr.db']);
          },
        );
      });
    },
    skip: anotherDisk == null ? 'one disk alone is in reach' : noWindowsDisk,
  );

  group(
    'Given the backups of 10:00 and 11:00 in the backups folder, and a copy made there by hand, ruddr-2026-11-23T2037.tar.gz,',
    () {
      late String data;
      late String folder;
      late List<String> said;
      late DateTime clock;
      late Backups backups;

      setUp(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        said = [];
        makeDatabase('$data/ruddr.db', [
          for (var n = 1; n <= 300; n++) 'note $n ${'·' * 100}',
        ]);
        await writeFiles(folder, {
          'ruddr-2026-11-23T2037.tar.gz': 'a copy by hand',
        });
        backups = Backups(
          dataFolder: data,
          database: '$data/ruddr.db',
          folder: () async => folder,
          now: () => clock,
          log: said.add,
        );
        clock = DateTime.utc(2026, 11, 23, 10);
        await backups.take();
        clock = DateTime.utc(2026, 11, 23, 11);
        await backups.take();
      });

      test(
        'when the backup of 12:00 is taken, '
        'then the backups folder holds the backups of 11:00 and 12:00, and the copy by hand.',
        () async {
          clock = DateTime.utc(2026, 11, 23, 12);
          await backups.take();

          expect(namesIn(folder), [
            'ruddr-2026-11-23T110000Z.tar.gz',
            'ruddr-2026-11-23T120000Z.tar.gz',
            'ruddr-2026-11-23T2037.tar.gz',
          ]);
        },
      );

      group(
        'when the backup of 12:00 is taken of the database corrupted since, its fifth page overwritten,',
        () {
          late String? taken;

          setUp(() async {
            await corruptPage('$data/ruddr.db', 5);
            clock = DateTime.utc(2026, 11, 23, 12);
            taken = await backups.take();
          });

          test(
            'then none is taken: the backups folder still holds the backups of 10:00 and 11:00, and the copy by hand.',
            () {
              expect(
                [taken, namesIn(folder)],
                [
                  null,
                  [
                    'ruddr-2026-11-23T100000Z.tar.gz',
                    'ruddr-2026-11-23T110000Z.tar.gz',
                    'ruddr-2026-11-23T2037.tar.gz',
                  ],
                ],
              );
            },
          );

          test(
            'then the server\'s log says its copy of the database failed SQLite\'s integrity check, and the backup of 11:00 stays.',
            () {
              expect(said, [
                allOf(
                  startsWith(
                    'the backup of 2026-11-23 12:00 UTC failed: the '
                    'database\'s copy fails SQLite\'s integrity check: ',
                  ),
                  endsWith(
                    '; the last good one stays, '
                    '$folder/ruddr-2026-11-23T110000Z.tar.gz',
                  ),
                ),
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given the backups of 10:00 and 11:00 in the backups folder, and a database of 32 MB, which tar takes a while to archive,',
    () {
      late String data;
      late String folder;
      late DateTime clock;
      late Backups backups;

      setUp(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        growDatabase('$data/ruddr.db', 32);
        backups = Backups(
          dataFolder: data,
          database: '$data/ruddr.db',
          folder: () async => folder,
          now: () => clock,
        );
        clock = DateTime.utc(2026, 11, 23, 10);
        await backups.take();
        clock = DateTime.utc(2026, 11, 23, 11);
        await backups.take();
      });

      group(
        'when the server is cut off as it writes the backup of 12:00, its process killed with its tar as the archive grows,',
        () {
          setUp(() async {
            await cutOff(
              data: data,
              database: '$data/ruddr.db',
              folder: folder,
              at: '2026-11-23T12:00:00Z',
            );
          });

          test(
            'then the backups folder still holds the backups of 10:00 and 11:00 alone.',
            () {
              expect(namesIn(folder), [
                'ruddr-2026-11-23T100000Z.tar.gz',
                'ruddr-2026-11-23T110000Z.tar.gz',
              ]);
            },
          );
        },
      );

      group(
        'when the server is cut off as it writes the backup of 12:00, and the backup of 13:00 is then taken,',
        () {
          setUp(() async {
            await cutOff(
              data: data,
              database: '$data/ruddr.db',
              folder: folder,
              at: '2026-11-23T12:00:00Z',
            );
            clock = DateTime.utc(2026, 11, 23, 13);
            await backups.take();
          });

          test(
            'then the backups folder holds the backups of 11:00 and 13:00 alone.',
            () {
              expect(namesIn(folder), [
                'ruddr-2026-11-23T110000Z.tar.gz',
                'ruddr-2026-11-23T130000Z.tar.gz',
              ]);
            },
          );

          test(
            'then nothing of the backup cut off is left in the data folder.',
            () {
              expect(namesIn(data), ['ruddr.db']);
            },
          );
        },
      );
    },
  );

  group(
    'Given the backups of 10:00 and 11:00 in the backups folder, and a page of 8 MB that another process appends to all the while, as to a log,',
    () {
      late String data;
      late String folder;
      late List<String> said;
      late DateTime clock;
      late Backups backups;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        said = [];
        makeDatabase('$data/ruddr.db', const ['a note']);
        await writeRandom('$data/pages/2/1/page.log', 8);
        backups = Backups(
          dataFolder: data,
          database: '$data/ruddr.db',
          folder: () async => folder,
          now: () => clock,
          log: said.add,
        );
        clock = DateTime.utc(2026, 11, 23, 10);
        await backups.take();
        clock = DateTime.utc(2026, 11, 23, 11);
        await backups.take();
        await appendAllTheWhile('$data/pages/2/1/page.log');
      });

      group('when the backup of 12:00 is taken,', () {
        late String? taken;

        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 23, 12);
          taken = await backups.take();
        });

        test(
          'then none is taken: the backups folder still holds the backups of 10:00 and 11:00.',
          () {
            expect(
              [taken, namesIn(folder)],
              [
                null,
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
          'then the server\'s log says the page changed each time it was copied, and the backup of 11:00 stays.',
          () {
            expect(said, [
              'the backup of 2026-11-23 12:00 UTC failed: '
                  'pages/2/1/page.log changed each time it was copied, '
                  '${Backups.copies} times; the last good one stays, '
                  '$folder/ruddr-2026-11-23T110000Z.tar.gz',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given the backups of 10:00 and 11:00 in the backups folder, and a page of 200 files of 8 KB of x,',
    () {
      late String data;
      late String folder;

      setUpAll(() async {
        data = await scratchFolder('data');
        folder = await scratchFolder('backups');
        makeDatabase('$data/ruddr.db', const ['a note']);
        await writeFiles(data, {
          for (var n = 1; n <= 200; n++) 'pages/2/1/$n.md': 'x' * (8 << 10),
        });
        var clock = DateTime.utc(2026, 11, 23, 10);
        final backups = Backups(
          dataFolder: data,
          database: '$data/ruddr.db',
          folder: () async => folder,
          now: () => clock,
        );
        await backups.take();
        clock = DateTime.utc(2026, 11, 23, 11);
        await backups.take();
      });

      group(
        'when its last file is emptied as tar archives the backup of 12:00, at its tenth record,',
        () {
          late bool emptied;
          late String page;

          setUpAll(() async {
            emptied = await takeEmptyingAsTarRuns(
              data: data,
              database: '$data/ruddr.db',
              folder: folder,
              at: '2026-11-23T12:00:00Z',
              emptied: '$data/pages/2/1/200.md',
            );
            final unpacked = await unpack(
              '$folder/ruddr-2026-11-23T120000Z.tar.gz',
            );
            page = await File('$unpacked/pages/2/1/200.md').readAsString();
          });

          test(
            'then the backup of 12:00 holds that file whole, its 8 KB of x as it was copied before tar ran.',
            () {
              expect([emptied, page], [true, 'x' * (8 << 10)]);
            },
          );
        },
      );
    },
    skip: Platform.isLinux ? false : 'tar\'s checkpoints are GNU tar\'s',
  );

  group(
    'Given the backup of 10:00 in a backups folder that refuses writes since,',
    () {
      late String data;
      late String folder;
      late List<String> said;
      late DateTime clock;
      late Backups backups;

      setUpAll(() async {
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
        clock = DateTime.utc(2026, 11, 23, 10);
        await backups.take();
        await Process.run('chmod', ['555', folder]);
      });

      group('when the backup of 11:00 is taken,', () {
        late String? taken;

        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 23, 11);
          taken = await backups.take();
        });

        test(
          'then none is taken, and the backup of 10:00 stays, the folder\'s one.',
          () {
            expect(
              [taken, namesIn(folder)],
              [
                null,
                ['ruddr-2026-11-23T100000Z.tar.gz'],
              ],
            );
          },
        );

        test(
          'then the server\'s log says writing it into the folder failed, and the backup of 10:00 stays.',
          () {
            expect(said, [
              'the backup of 2026-11-23 11:00 UTC failed: writing it into '
                  '$folder failed: Permission denied; the last good one '
                  'stays, $folder/ruddr-2026-11-23T100000Z.tar.gz',
            ]);
          },
        );

        test('then nothing of it is left in the data folder.', () {
          expect(namesIn(data), ['ruddr.db']);
        });
      });
    },
  );

  group('Given a backups folder whose newest backup is of 10:00,', () {
    late String folder;

    setUp(() async {
      folder = await scratchFolder('backups');
      await writeFiles(folder, {'ruddr-2026-11-23T100000Z.tar.gz': 'a backup'});
    });

    test(
      'when the backups start at 10:20, '
      'then the next is due at 11:00, an hour after it.',
      () async {
        final backups = Backups(
          dataFolder: await scratchFolder('data'),
          database: 'ruddr.db',
          folder: () async => folder,
          now: () => DateTime.utc(2026, 11, 23, 10, 20),
        );
        addTearDown(backups.close);

        await backups.start();

        expect(backups.nextAt, DateTime.utc(2026, 11, 23, 11));
      },
    );

    test(
      'when the backups start at 12:30, '
      'then the next is due at 12:31, a minute after the start.',
      () async {
        final backups = Backups(
          dataFolder: await scratchFolder('data'),
          database: 'ruddr.db',
          folder: () async => folder,
          now: () => DateTime.utc(2026, 11, 23, 12, 30),
        );
        addTearDown(backups.close);

        await backups.start();

        expect(backups.nextAt, DateTime.utc(2026, 11, 23, 12, 31));
      },
    );
  });

  test(
    'Given a backups folder holding none, '
    'when the backups start at 10:20, '
    'then the first is due at 10:21, a minute after the start, and the server\'s log says where they go.',
    () async {
      final folder = await scratchFolder('backups');
      final said = <String>[];
      final backups = Backups(
        dataFolder: await scratchFolder('data'),
        database: 'ruddr.db',
        folder: () async => folder,
        now: () => DateTime.utc(2026, 11, 23, 10, 20),
        log: said.add,
      );
      addTearDown(backups.close);

      await backups.start();

      expect(
        [backups.nextAt, said],
        [
          DateTime.utc(2026, 11, 23, 10, 21),
          ['every hour into $folder'],
        ],
      );
    },
  );

  test(
    'Given an empty backups folder, '
    'when the backups start with a second between them and nothing to wait for first, '
    'then the folder gets the first at once, and the next a second or more after it.',
    () async {
      final data = await scratchFolder('data');
      final folder = await scratchFolder('backups');
      makeDatabase('$data/ruddr.db', const ['a note']);
      final backups = Backups(
        dataFolder: data,
        database: '$data/ruddr.db',
        folder: () async => folder,
        every: const Duration(seconds: 1),
        settle: Duration.zero,
      );
      addTearDown(backups.close);
      final started = DateTime.now().toUtc();

      await backups.start();
      await until(() => namesIn(folder).length == 2, what: 'two backups');

      final [first, next] = [
        for (final name in namesIn(folder)) Backups.timeOf(name)!,
      ];
      expect(
        [
          first.isBefore(started.subtract(const Duration(seconds: 1))),
          next.difference(first) >= backups.every,
        ],
        [false, true],
      );
    },
  );

  group('Given the server on WSL, its data folder ~/.local/share/ruddr,', () {
    test(
      'when Windows\' local app data is /mnt/c/Users/you/AppData/Local, '
      'then the backups go into ruddr/backups in it.',
      () async {
        final folder = await backupFolder(
          dataFolder: '/home/you/.local/share/ruddr',
          onWsl: true,
          windowsLocalAppData: () async => '/mnt/c/Users/you/AppData/Local',
        );

        expect(folder, '/mnt/c/Users/you/AppData/Local/ruddr/backups');
      },
    );

    test(
      'when Windows\' local app data isn\'t found, '
      'then finding the backups\' folder fails, saying backups never go on WSL\'s disk.',
      () async {
        final found = backupFolder(
          dataFolder: '/home/you/.local/share/ruddr',
          onWsl: true,
          windowsLocalAppData: () async => null,
        );

        await expectLater(
          found,
          throwsA(
            isA<Exception>().having(
              (error) => '$error',
              'its words',
              'Windows\' local app data wasn\'t found, and backups never go '
                  'on WSL\'s disk',
            ),
          ),
        );
      },
    );
  });

  test(
    'Given the server on WSL, whose Windows\' local app data isn\'t found, '
    'when the backups start at 10:20, '
    'then the first is still due at 10:21, a minute after the start, and the server\'s log says where they go wasn\'t found yet.',
    () async {
      final data = await scratchFolder('data');
      final said = <String>[];
      final backups = Backups(
        dataFolder: data,
        database: '$data/ruddr.db',
        folder: () => backupFolder(
          dataFolder: data,
          onWsl: true,
          windowsLocalAppData: () async => null,
        ),
        now: () => DateTime.utc(2026, 11, 23, 10, 20),
        log: said.add,
      );
      addTearDown(backups.close);

      await backups.start();

      expect(
        [backups.nextAt, said],
        [
          DateTime.utc(2026, 11, 23, 10, 21),
          [
            'every hour, but where they go wasn\'t found yet: Windows\' local '
                'app data wasn\'t found, and backups never go on WSL\'s disk; '
                'each backup looks again',
          ],
        ],
      );
    },
  );

  group(
    'Given the server on WSL, whose Windows\' local app data isn\'t found at first, then is, at the next ask,',
    () {
      late String data;
      late String windows;
      late List<String> said;
      late DateTime clock;
      late Backups backups;

      setUpAll(() async {
        data = await scratchFolder('data');
        windows = await scratchFolder('local app data');
        said = [];
        makeDatabase('$data/ruddr.db', const ['a note']);
        final answers = <String?>[null, windows];
        backups = Backups(
          dataFolder: data,
          database: '$data/ruddr.db',
          folder: () => backupFolder(
            dataFolder: data,
            onWsl: true,
            windowsLocalAppData: () async => answers.removeAt(0),
          ),
          now: () => clock,
          log: said.add,
        );
      });

      group('when the backups of 10:00 and 11:00 are taken,', () {
        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 23, 10);
          await backups.take();
          clock = DateTime.utc(2026, 11, 23, 11);
          await backups.take();
        });

        test(
          'then the server\'s log says the backup of 10:00 failed, Windows\' folder not found.',
          () {
            expect(said, [
              'the backup of 2026-11-23 10:00 UTC failed: Windows\' local app '
                  'data wasn\'t found, and backups never go on WSL\'s disk; '
                  'those taken before stay as they were',
            ]);
          },
        );

        test(
          'then the backup of 11:00 is in ruddr/backups in Windows\' folder, and none in the data folder.',
          () {
            expect(
              [namesIn('$windows/ruddr/backups'), namesIn(data)],
              [
                ['ruddr-2026-11-23T110000Z.tar.gz'],
                ['ruddr.db'],
              ],
            );
          },
        );
      });
    },
  );

  test(
    'Given a server with no Windows beside it, as on a Mac, its data folder ~/Library/Application Support/ruddr, '
    'when the backups\' folder is found, '
    'then it is the data folder\'s backups, Windows never asked.',
    () async {
      final folder = await backupFolder(
        dataFolder: '/Users/you/Library/Application Support/ruddr',
        onWsl: false,
        windowsLocalAppData: () => throw StateError('Windows was asked'),
      );

      expect(folder, '/Users/you/Library/Application Support/ruddr/backups');
    },
  );
}

/// Takes the backup of [at] in a process of its own, as the server does,
/// and cuts it off as it writes: kills it, with the tar it runs, once the
/// archive in the data folder holds its first bytes, and waits until both
/// are gone. Its tar stops some 2 MB in, so that it's still there however late
/// a busy PC looks.
Future<void> cutOff({
  required String data,
  required String database,
  required String folder,
  required String at,
}) async {
  final program = await compiledServer(
    target: 'test/backups/support/take_backup.dart',
  );
  final waits = writeExecutable(
    '${await scratchFolder('waits')}/waits.sh',
    '#!/bin/sh\nexec sleep 1d\n',
  );
  // Detached, in a session and a group of its own, so the kill takes its
  // tar too, and what that waits for.
  final process = await Process.start(
    program,
    [data, database, folder, at],
    environment: {
      'TAR_OPTIONS': '--checkpoint=200 --checkpoint-action=exec=${waits.path}',
    },
    mode: ProcessStartMode.detachedWithStdio,
  );
  unawaited(process.stdout.drain<void>());
  unawaited(process.stderr.drain<void>());
  final processGroup =
      '${Process.runSync('ps', ['-o', 'pgid=', '-p', '${process.pid}']).stdout}'
          .trim();
  final archive = File(
    '$data/${Backups.stageName}/${Backups.nameAt(DateTime.parse(at))}',
  );
  await until(
    () => archive.existsSync() && archive.lengthSync() > 0,
    what: 'the archive to grow',
  );
  await Process.run('kill', ['-KILL', '--', '-$processGroup']);
  await until(
    () => Process.runSync('kill', ['-0', '--', '-$processGroup']).exitCode != 0,
    what: 'it and its tar to end',
  );
}

/// Takes the backup of [at] in a process of its own, as the server does,
/// with GNU tar emptying the file [emptied] at its tenth record, as it
/// archives. Gives whether tar emptied it.
Future<bool> takeEmptyingAsTarRuns({
  required String data,
  required String database,
  required String folder,
  required String at,
  required String emptied,
}) async {
  final program = await compiledServer(
    target: 'test/backups/support/take_backup.dart',
  );
  final scripts = await scratchFolder('checkpoint');
  final marker = '$scripts/emptied';
  final checkpoint = writeExecutable(
    '$scripts/checkpoint.sh',
    '#!/bin/sh\n'
        'if [ ! -e "$marker" ]; then : > "$marker"; : > "$emptied"; fi\n',
  );
  await Process.run(
    program,
    [data, database, folder, at],
    environment: {
      'TAR_OPTIONS':
          '--checkpoint=10 --checkpoint-action=exec=${checkpoint.path}',
    },
  );
  return File(marker).existsSync();
}

/// Appends to the file [path] from another process all the while, until
/// the test or its group ends.
Future<void> appendAllTheWhile(String path) async {
  final writer = await Process.start('sh', [
    '-c',
    'while :; do printf x >> "\$0"; done',
    path,
  ]);
  addTearDown(() async {
    writer.kill(ProcessSignal.sigkill);
    await writer.exitCode;
  });
  final size = File(path).lengthSync();
  await until(
    () => File(path).lengthSync() > size,
    what: 'the appends to start',
  );
}
