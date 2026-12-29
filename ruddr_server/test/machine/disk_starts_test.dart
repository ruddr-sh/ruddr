import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart' show DiskReading;
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart' show gitInit;
import 'support/disk_folders.dart';
import 'support/disk_tools.dart';
import 'support/machine_world.dart' show gib;

/// What a walk of the disk starts (S865): one `du` and one `stat` for a
/// worktree, however many of its folders it opens, none forking the server;
/// what each opened folder takes itself as `du` tells it, whatever its
/// name, one that went meanwhile left out; and the last reading kept when
/// the spawner that starts them ends in the middle.
void main() {
  /// A repository at [folder] tracking a note in each of [packages]
  /// packages, whose builds, a file each, git ignores.
  Future<void> repositoryAt(String folder, {required int packages}) async {
    await Directory(folder).create(recursive: true);
    await gitInit(folder);
    await File('$folder/.gitignore').writeAsString('build/\n');
    for (var n = 1; n <= packages; n++) {
      fileOf('$folder/package-$n/notes.md', kib);
      fileOf('$folder/package-$n/build/app.bin', 5 * kib);
    }
    await gitIn(folder, ['add', '.']);
    await gitIn(folder, ['commit', '-q', '-m', 'Packages']);
  }

  /// A disk whose one project is [folder], read at [now]'s time by [tools]
  /// (mechanics only).
  DiskService diskOf(
    String folder,
    DiskTools tools, {
    DateTime Function()? now,
  }) {
    final du = Du(environment: tools.environment);
    final service = DiskService(
      projects: () async => [(id: 7, folder: folder)],
      dataFolder: '$folder-data',
      machine: machineWith,
      inVm: false,
      git: ReviewGit(environment: {...scratchGit, ...tools.environment}),
      sizeOf: du.sizeOf,
      measureOf: du.measure,
      ownOf: du.own,
      diskUsed: () async => 100 * gib,
      now: now,
    );
    addTearDown(service.close);
    return service;
  }

  group(
    'Given the project sled, of 6 packages that each hold a build git ignores, and the project harbor, of 60,',
    () {
      late DiskTools tools;
      late DiskService sled;
      late DiskService harbor;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        await repositoryAt('$root/sled', packages: 6);
        await repositoryAt('$root/harbor', packages: 60);
        tools = await DiskTools.make();
        sled = diskOf('$root/sled', tools);
        harbor = diskOf('$root/harbor', tools);
      });

      group('when the disk of each is measured,', () {
        late Map<String, int> sledStarts;
        late Map<String, int> harborStarts;
        late Set<int> startedBy;

        setUpAll(() async {
          await sled.measure();
          sledStarts = tools.starts;
          tools.forget();
          await harbor.measure();
          harborStarts = tools.starts;
          startedBy = tools.startedBy;
        });

        test("then harbor's took as many programs as sled's.", () {
          expect(harborStarts, sledStarts);
        });

        test('then harbor\'s opened folders took one stat.', () {
          expect(harborStarts['stat'], 1);
        });

        test('then the server started none of them itself.', () {
          expect(startedBy, isNot(contains(pid)));
        });

        test('then each package\'s build is counted, 60 of them.', () {
          expect(
            harbor.reading!.projects.single.folderParts!
                .expand((part) => [(part.names.join(), part.count)])
                .where((part) => part.$1 == 'build'),
            [('build', 60)],
          );
        });
      });
    },
  );

  group(
    'Given a folder of 400 files, one named by a newline, a space and a "*" and last changed on 2026-11-10, and one beside it that the "*" would match,',
    () {
      late List<String> folders;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        folders = ['$root/many', '$root/two\nlines *', '$root/two\nlines too'];
        for (final folder in folders) {
          fileOf('$folder/notes.md', 9 * kib);
        }
        for (var n = 1; n <= 400; n++) {
          fileOf('$root/many/${'a long name to fill the folder ' * 3}$n', 1);
        }
        await touchAll(folders[1], DateTime.utc(2026, 11, 10));
      });

      group('when what each takes itself is read,', () {
        late Map<String, Measured> own;
        late Map<String, Measured> byDu;

        setUpAll(() async {
          own = await Du().own(folders);
          byDu = {for (final folder in folders) folder: await _alone(folder)};
        });

        test(
          'then each has the bytes and the time du gives it with all it holds left out.',
          () {
            expect(own, byDu);
          },
        );
      }, testOn: 'linux');
    },
  );

  group(
    'Given three folders, the second gone since they were listed, and the third of 400 files,',
    () {
      late DiskTools tools;
      late String first;
      late String gone;
      late String third;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        first = '$root/two\nlines';
        gone = '$root/gone';
        third = '$root/many';
        await Directory(first).create();
        for (var n = 1; n <= 400; n++) {
          fileOf('$third/${'a long name to fill the folder ' * 3}$n', 1);
        }
        tools = await DiskTools.make();
      });

      group('when what each takes itself is read on Linux,', () {
        late Map<String, Measured> own;
        late Map<String, Measured> byDu;

        setUpAll(() async {
          own = await Du().own([first, gone, third]);
          byDu = {
            for (final folder in [first, third]) folder: await _alone(folder),
          };
        });

        test('then the first and the third have theirs, and it has none.', () {
          expect(own, byDu);
        });
      }, testOn: 'linux');

      group('when what each takes itself is read by a Mac\'s stat,', () {
        late Map<String, Measured> own;
        late Map<String, Measured> itself;

        setUpAll(() async {
          tools.statAsOnMac();
          final du = Du(environment: tools.environment, onMac: true);
          own = await du.own([first, gone, third]);
          itself = {
            for (final folder in [first, third])
              folder: (
                size: await _blocksOf(folder) * 512,
                newest: (await Directory(folder).stat()).modified.toUtc(),
              ),
          };
        });

        test(
          'then the first and the third have the bytes of their own blocks and their own times, and it has none.',
          () {
            expect(own, itself);
          },
        );
      }, testOn: 'linux');
    },
  );

  test(
    'Given 9,000 folders, whose paths take more than one command holds, '
    'when what each takes itself is read, '
    'then each has its own.',
    () async {
      final root = await scratchFolder('disk');
      final folders = [
        for (var n = 1; n <= 9000; n++) '$root/${'long ' * 48}/folder $n',
      ];
      for (final folder in folders) {
        Directory(folder).createSync(recursive: true);
      }

      final own = await Du().own(folders);

      expect(own.keys, folders);
    },
  );

  group(
    'Given the project sled, of 6 packages, whose disk was measured at 10:00, and the server\'s spawner to end as the next stat starts,',
    () {
      late DiskService service;
      late DateTime now;
      late DiskReading before;

      setUp(() async {
        final root = await scratchFolder('disk');
        await repositoryAt('$root/sled', packages: 6);
        final tools = await DiskTools.make();
        now = DateTime.utc(2026, 11, 20, 10);
        service = diskOf('$root/sled', tools, now: () => now);
        await service.measure();
        before = service.reading!;
        tools.endSpawnerAtNext('stat');
      });

      test(
        'when the disk is measured at 11:00, '
        'then the reading of 10:00 stays.',
        () async {
          now = DateTime.utc(2026, 11, 20, 11);
          await service.measure();

          expect(service.reading, same(before));
        },
      );

      test(
        'when the disk is measured at 11:00, and again at 12:00, '
        'then the reading is of 12:00, its folder holding what it held at 10:00.',
        () async {
          now = DateTime.utc(2026, 11, 20, 11);
          await service.measure();
          now = DateTime.utc(2026, 11, 20, 12);
          await service.measure();

          expect(
            (service.reading!.at, service.reading!.projects.single.folder),
            (now, before.projects.single.folder),
          );
        },
      );
    },
  );

  test(
    'Given the project sled, of 6 packages, whose disk was measured at 10:00, and the server\'s spawner to end as the next du starts, '
    'when the disk is measured at 11:00, '
    'then the reading of 10:00 stays.',
    () async {
      final root = await scratchFolder('disk');
      await repositoryAt('$root/sled', packages: 6);
      final tools = await DiskTools.make();
      var now = DateTime.utc(2026, 11, 20, 10);
      final service = diskOf('$root/sled', tools, now: () => now);
      await service.measure();
      final before = service.reading;
      tools.endSpawnerAtNext('du');

      now = DateTime.utc(2026, 11, 20, 11);
      await service.measure();

      expect(before, isNotNull);
      expect(service.reading, same(before));
    },
  );

  test(
    'Given the project sled, of 6 packages, whose disk was measured at 10:00, and the server\'s spawner to end as the next git starts, '
    'when the disk is measured at 11:00, '
    'then the reading of 10:00 stays.',
    () async {
      final root = await scratchFolder('disk');
      await repositoryAt('$root/sled', packages: 6);
      final tools = await DiskTools.make();
      var now = DateTime.utc(2026, 11, 20, 10);
      final service = diskOf('$root/sled', tools, now: () => now);
      await service.measure();
      final before = service.reading;
      tools.endSpawnerAtNext('git');

      now = DateTime.utc(2026, 11, 20, 11);
      await service.measure();

      expect(before, isNotNull);
      expect(service.reading, same(before));
    },
  );
}

/// What GNU's `du` gives [folder] alone, all it holds left out by its
/// pattern, a `du` of its own, as a walk asked it of each before S865.
Future<Measured> _alone(String folder) async {
  final itself = folder.replaceAllMapped(
    RegExp(r'[\\*?\[\]]'),
    (match) => '\\${match[0]}',
  );
  final ran = await Process.run('du', [
    '-skx',
    '--exclude=$itself/*',
    '--time',
    '--time-style=+%s',
    '--',
    folder,
  ]);
  final [size, seconds, ...] = '${ran.stdout}'.split('\t');
  return (
    size: int.parse(size) * kib,
    newest: DateTime.fromMillisecondsSinceEpoch(
      int.parse(seconds) * 1000,
      isUtc: true,
    ),
  );
}

/// The blocks of 512 bytes [folder] takes itself.
Future<int> _blocksOf(String folder) async {
  final ran = await Process.run('stat', ['-c', '%b', '--', folder]);
  return int.parse('${ran.stdout}'.trim());
}
