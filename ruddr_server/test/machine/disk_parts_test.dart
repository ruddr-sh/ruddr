import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/generated/protocol.dart' show DiskReading;
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart' show gitInit;
import 'support/disk_folders.dart';
import 'support/machine_world.dart' show gib;

/// What fills each worktree, by part (S163; machine.md, A worktree's
/// parts): the team's scratch, what git ignores by the folders' table,
/// build outputs and tool caches, else the rest it ignores, the source git
/// tracks, what it neither tracks nor ignores, and a project's own
/// folder's git history; and when each was last used. Every folder is a
/// scratch one, and its git reads no configuration of yours.
void main() {
  /// A disk service of the project [main], Ruddr's data in [root], its
  /// folders measured by [du] and its git reading [home] for its
  /// configuration (mechanics only).
  DiskService serviceOf(String root, String main, Du du) {
    final service = DiskService(
      projects: () async => [(id: 7, folder: main)],
      dataFolder: '$root/ruddr-data',
      machine: machineWith,
      inVm: false,
      git: ReviewGit(
        environment: {
          ...scratchGit,
          'HOME': '$root/home',
          'XDG_CONFIG_HOME': '$root/home/.config',
        },
      ),
      sizeOf: du.sizeOf,
      measureOf: du.measure,
      ownOf: du.own,
      diskUsed: () async => 100 * gib,
    );
    addTearDown(service.close);
    return service;
  }

  /// [parts]' part of [kind]; null for none.
  wire.DiskPart? partIn(List<wire.DiskPart>? parts, wire.DiskPartKind kind) =>
      parts?.where((part) => part.kind == kind).singleOrNull;

  group(
    "Given the project sled: its main checkout tracking own.bin of 1 MiB and a .gitignore of node_modules/, .venv/, build/ and logs/, and ignoring logs/ of 512 KiB, which the folders' table doesn't know; and its worktree wt on branch wt, holding its own own.bin, node_modules/ of 3 MiB, .venv/ of 2 MiB and build/ of 4 MiB,",
    () {
      late String main;
      late String wt;
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        main = '$root/sled';
        wt = '$root/sled-wt';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/own.bin', mib);
        await File(
          '$main/.gitignore',
        ).writeAsString('node_modules/\n.venv/\nbuild/\nlogs/\n');
        await gitIn(main, ['add', 'own.bin', '.gitignore']);
        await gitIn(main, ['commit', '-q', '-m', 'Own']);
        fileOf('$main/logs/run.log', 512 * kib);
        await worktreeAt(main, wt, branch: 'wt');
        fileOf('$wt/node_modules/left-pad/index.js', 3 * mib);
        fileOf('$wt/.venv/lib/site.py', 2 * mib);
        fileOf('$wt/build/app.bin', 4 * mib);
        service = serviceOf(root, main, apparentDu);
      });

      group('when the disk is measured, and the app reads it off the wire,', () {
        late wire.ProjectDisk sled;
        late wire.WorktreeDisk worktree;

        setUpAll(() async {
          sled = onTheWire(
            await firstReadingOf(service.watch()),
          ).projects.single;
          worktree = sled.worktrees.single;
        });

        test(
          "then wt's parts are its Build outputs, Tool caches and Source, in that order.",
          () {
            expect(
              [for (final part in worktree.parts!) part.kind],
              [
                wire.DiskPartKind.buildOutputs,
                wire.DiskPartKind.toolCaches,
                wire.DiskPartKind.source,
              ],
            );
          },
        );

        test(
          "then wt's Tool caches are node_modules and .venv, 5 MiB, the bigger first.",
          () {
            final caches = partIn(
              worktree.parts,
              wire.DiskPartKind.toolCaches,
            )!;

            expect(
              [caches.size, caches.names, caches.count],
              [
                about(5 * mib),
                ['node_modules', '.venv'],
                2,
              ],
            );
          },
        );

        test("then wt's Build outputs are its build's 4 MiB.", () {
          final builds = partIn(
            worktree.parts,
            wire.DiskPartKind.buildOutputs,
          )!;

          expect(
            [builds.size, builds.names],
            [
              about(4 * mib),
              ['build'],
            ],
          );
        });

        test("then wt's Source is what git tracks, its own.bin's 1 MiB.", () {
          expect(
            partIn(worktree.parts, wire.DiskPartKind.source)!.size,
            about(mib),
          );
        });

        test("then wt's parts sum to its size.", () {
          expect(
            worktree.parts!.fold(0, (sum, part) => sum + part.size),
            worktree.size,
          );
        });

        test(
          "then the main checkout's logs, which the folders' table doesn't know, are its Other ignored files, 512 KiB.",
          () {
            final other = partIn(
              sled.folderParts,
              wire.DiskPartKind.otherIgnored,
            )!;

            expect(
              [other.size, other.names],
              [
                about(512 * kib),
                ['logs'],
              ],
            );
          },
        );

        test(
          "then the main checkout's Git history is its .git, beside its Source's 1 MiB.",
          () {
            final history = partIn(
              sled.folderParts,
              wire.DiskPartKind.gitHistory,
            )!;

            expect(
              [
                history.size,
                history.names,
                partIn(sled.folderParts, wire.DiskPartKind.source)!.size,
              ],
              [
                greaterThan(0),
                ['.git'],
                about(mib),
              ],
            );
          },
        );

        test("then the main checkout's parts sum to its folder's size.", () {
          expect(
            sled.folderParts!.fold(0, (sum, part) => sum + part.size),
            sled.folder,
          );
        });
      });
    },
  );

  group(
    "Given the project sled: its main checkout holding its team's scratch, .ruddr/scratch/ of 3 MiB in two folders, with .fidelity a link to it, and a land's checkout in its .ruddr/ of 1 MiB,",
    () {
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        final main = '$root/sled';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/.ruddr/scratch/s157/a.patch', 2 * mib);
        fileOf('$main/.ruddr/scratch/a131/b.png', mib);
        linkOf('$main/.fidelity', '$main/.ruddr/scratch');
        await worktreeAt(main, '$main/.ruddr/land-3f9a1c0b7d2e4a68');
        fileOf('$main/.ruddr/land-3f9a1c0b7d2e4a68/c.bin', mib);
        service = serviceOf(root, main, apparentDu);
      });

      group('when the disk is measured, and the app reads it off the wire,', () {
        late wire.ProjectDisk sled;

        setUpAll(() async {
          sled = onTheWire(
            await firstReadingOf(service.watch()),
          ).projects.single;
        });

        test(
          "then its folder's Scratch counts the 3 MiB once, as .ruddr/scratch, in two folders.",
          () {
            final scratch = partIn(
              sled.folderParts,
              wire.DiskPartKind.scratch,
            )!;

            expect(
              [scratch.size, scratch.names, scratch.count],
              [
                about(3 * mib),
                ['.ruddr/scratch'],
                2,
              ],
            );
          },
        );

        test(
          "then the land's checkout counts as its lands and reviews, its 1 MiB, and its folder holds the scratch's 3 MiB without it.",
          () {
            expect(
              [sled.checkouts, sled.folder],
              [about(mib), about(3 * mib)],
            );
          },
        );
      });
    },
  );

  group(
    "Given the project sled: its main checkout and its worktree wt, every file and folder in them last changed on 2026-11-10, wt's HEAD last moved on 2026-11-12, and the main checkout's notes.txt changed on 2026-11-20,",
    () {
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        final main = '$root/sled';
        final wt = '$root/sled-wt';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/notes.txt', kib);
        await worktreeAt(main, wt, branch: 'wt');
        fileOf('$wt/w.bin', kib);
        await touchAll(main, DateTime.utc(2026, 11, 10));
        await touchAll(wt, DateTime.utc(2026, 11, 10));
        await touchAll(
          '$main/.git/worktrees/sled-wt/logs/HEAD',
          DateTime.utc(2026, 11, 12),
        );
        await touchAll('$main/notes.txt', DateTime.utc(2026, 11, 20));
        service = serviceOf(root, main, apparentDu);
      });

      group('when the disk is measured, and the app reads it off the wire,', () {
        late wire.ProjectDisk sled;

        setUpAll(() async {
          sled = onTheWire(
            await firstReadingOf(service.watch()),
          ).projects.single;
        });

        test('then wt was last used on 2026-11-12, as its HEAD moved.', () {
          expect(sled.worktrees.single.usedAt, DateTime.utc(2026, 11, 12));
        });

        test(
          'then the main checkout was last used on 2026-11-20, as its notes changed.',
          () {
            expect(sled.folderUsedAt, DateTime.utc(2026, 11, 20));
          },
        );
      });
    },
  );

  group(
    "Given the project sled: its main checkout tracking notes.md of 1 KiB and a .gitignore of exports/, which the folders' table doesn't know; holding exports/web/node_modules/ of 2 MiB and exports/web/page.html of 1 MiB, which git ignores whole, and drafts/plan.pdf of 3 MiB, which git neither tracks nor ignores,",
    () {
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        final main = '$root/sled';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/notes.md', kib);
        await File('$main/.gitignore').writeAsString('exports/\n');
        await gitIn(main, ['add', 'notes.md', '.gitignore']);
        await gitIn(main, ['commit', '-q', '-m', 'Notes']);
        fileOf('$main/exports/web/node_modules/left-pad/index.js', 2 * mib);
        fileOf('$main/exports/web/page.html', mib);
        fileOf('$main/drafts/plan.pdf', 3 * mib);
        service = serviceOf(root, main, apparentDu);
      });

      group('when the disk is measured, and the app reads it off the wire,', () {
        late wire.ProjectDisk sled;

        setUpAll(() async {
          sled = onTheWire(
            await firstReadingOf(service.watch()),
          ).projects.single;
        });

        test(
          "then its parts are its Tool caches, Source, Untracked, Other ignored files and Git history, in that order.",
          () {
            expect(
              [for (final part in sled.folderParts!) part.kind],
              [
                wire.DiskPartKind.toolCaches,
                wire.DiskPartKind.source,
                wire.DiskPartKind.untracked,
                wire.DiskPartKind.otherIgnored,
                wire.DiskPartKind.gitHistory,
              ],
            );
          },
        );

        test(
          'then its Source is what git tracks, notes.md and its .gitignore, within a KiB and a little.',
          () {
            expect(
              partIn(sled.folderParts, wire.DiskPartKind.source)!.size,
              inInclusiveRange(kib, 2 * kib),
            );
          },
        );

        test(
          'then its Untracked is drafts, 3 MiB, what git neither tracks nor ignores.',
          () {
            final untracked = partIn(
              sled.folderParts,
              wire.DiskPartKind.untracked,
            )!;

            expect(
              [untracked.size, untracked.names],
              [
                about(3 * mib),
                ['drafts'],
              ],
            );
          },
        );

        test(
          "then the node_modules inside exports, which git ignores whole, are its Tool caches, 2 MiB.",
          () {
            final caches = partIn(
              sled.folderParts,
              wire.DiskPartKind.toolCaches,
            )!;

            expect(
              [caches.size, caches.names],
              [
                about(2 * mib),
                ['node_modules'],
              ],
            );
          },
        );

        test(
          "then the rest of exports, its page.html's 1 MiB, is its Other ignored files.",
          () {
            final other = partIn(
              sled.folderParts,
              wire.DiskPartKind.otherIgnored,
            )!;

            expect(
              [other.size, other.names],
              [
                about(mib),
                ['exports'],
              ],
            );
          },
        );

        test("then its parts sum to its folder's size.", () {
          expect(
            sled.folderParts!.fold(0, (sum, part) => sum + part.size),
            sled.folder,
          );
        });
      });
    },
  );

  group(
    "Given the project sled, measured by du's blocks: its main checkout tracking notes.md, a .gitignore of build/, holding build/out/app.bin, which git ignores, .ruddr/scratch/s157/a.patch and drafts/plan.pdf, which it neither tracks nor ignores,",
    () {
      late String main;
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        main = '$root/sled';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/notes.md', kib);
        await File('$main/.gitignore').writeAsString('build/\n');
        await gitIn(main, ['add', 'notes.md', '.gitignore']);
        await gitIn(main, ['commit', '-q', '-m', 'Notes']);
        fileOf('$main/build/out/app.bin', 40 * kib);
        fileOf('$main/.ruddr/scratch/s157/a.patch', 20 * kib);
        fileOf('$main/drafts/plan.pdf', 30 * kib);
        service = serviceOf(root, main, Du());
      });

      group('when the disk is measured,', () {
        late DiskReading reading;
        late int? whole;

        setUpAll(() async {
          reading = (await firstReadingOf(service.watch())).disk!;
          whole = await Du().sizeOf(main);
        });

        test(
          "then its folder holds what du gives it whole, the blocks of the folders opened to reach its parts too.",
          () {
            expect(reading.projects.single.folder, whole);
          },
        );

        test("then its parts sum to its folder's size.", () {
          final sled = reading.projects.single;

          expect(
            sled.folderParts!.fold(0, (sum, part) => sum + part.size),
            sled.folder,
          );
        });
      });
    },
  );

  group(
    "Given the project sled, measured by du's blocks: its main checkout tracking notes.md, a .gitignore of node_modules/ and .pnpm-store/, holding .pnpm-store/v3/pkg.bin of 2 MiB, which the folders' table doesn't know, linked hard as node_modules/pkg/pkg.bin,",
    () {
      late String main;
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        main = '$root/sled';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/notes.md', kib);
        await File(
          '$main/.gitignore',
        ).writeAsString('node_modules/\n.pnpm-store/\n');
        await gitIn(main, ['add', 'notes.md', '.gitignore']);
        await gitIn(main, ['commit', '-q', '-m', 'Notes']);
        fileOf('$main/.pnpm-store/v3/pkg.bin', 2 * mib);
        await Directory('$main/node_modules/pkg').create(recursive: true);
        final linked = await Process.run('ln', [
          '$main/.pnpm-store/v3/pkg.bin',
          '$main/node_modules/pkg/pkg.bin',
        ]);
        if (linked.exitCode != 0) throw StateError('${linked.stderr}');
        service = serviceOf(root, main, Du());
      });

      group('when the disk is measured,', () {
        late DiskReading reading;
        late int? whole;

        setUpAll(() async {
          reading = (await firstReadingOf(service.watch())).disk!;
          whole = await Du().sizeOf(main);
        });

        test(
          "then its folder holds what du gives it whole, the package's blocks counted once.",
          () {
            expect(reading.projects.single.folder, whole);
          },
        );
      });
    },
  );

  group(
    'Given the project sled: its main checkout holding notes.txt and old.txt, every file and folder in it last changed on 2026-11-10, its HEAD last moved then too,',
    () {
      late String main;
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        main = '$root/sled';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/notes.txt', kib);
        fileOf('$main/old.txt', kib);
        await touchAll(main, DateTime.utc(2026, 11, 10));
        service = serviceOf(root, main, apparentDu);
      });

      group('when old.txt is deleted, and the disk measured,', () {
        late DateTime went;
        late DateTime? usedAt;

        setUpAll(() async {
          await File('$main/old.txt').delete();
          // When it went, as the file system stamped its folder: by its own
          // clock, which runs up to a tick behind DateTime.now(), so a
          // second read from DateTime.now() can begin after it. In whole
          // seconds, as du tells a time.
          final changed = (await Directory(main).stat()).modified;
          went = DateTime.fromMillisecondsSinceEpoch(
            changed.millisecondsSinceEpoch ~/ 1000 * 1000,
            isUtc: true,
          );
          final reading = (await firstReadingOf(service.watch())).disk!;
          usedAt = reading.projects.single.folderUsedAt;
        });

        test(
          'then its main checkout was last used as old.txt went, its folder changed by it.',
          () {
            expect(usedAt, went);
          },
        );
      });
    },
  );
}
