import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/codex/codex_keeps.dart';
import 'package:ruddr_server/src/claude/claude_keeps.dart';
import 'package:ruddr_server/src/claude/claude_sessions.dart';
import 'package:ruddr_server/src/antigravity/antigravity_keeps.dart';
import 'package:ruddr_server/src/antigravity/antigravity_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentKind, Machine, MachineDrive, ProjectDisk;
import 'package:ruddr_server/src/grok/grok_keeps.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/folder_moves.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../antigravity/support/antigravity_summaries.dart';
import '../grok/support/grok_records.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart' show gitInit;
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/packed.dart';
import 'support/disk_folders.dart';
import 'support/machine_world.dart' show gib;

/// Where the disk goes, by project (S144; machine.md, Where it's kept):
/// each project's folder, worktrees, Ruddr's lands and reviews, its agents'
/// scratchpads and sessions, Ruddr's own data, and the rest, as the app
/// reads them off the wire. Every folder is a scratch one.
void main() {
  group(
    'Given the project sled: its main checkout holding 1 MiB of its own and a link to an 8 MiB file outside it, a worktree on branch wt outside it holding 2 MiB, a detached worktree inside it holding 3 MiB, a review checkout in its .ruddr/ holding 4 MiB, and a worktree whose folder is gone; Claude\'s scratch folders for its main checkout and its worktree on wt holding 5 and 1 MiB, and its sessions for the main checkout 6 MiB; Codex\'s rollout of 512 KiB that ran in a folder inside it, and one of 256 KiB that ran elsewhere; and Ruddr\'s data, 2 MiB,',
    () {
      late String main;
      late String wt;
      late String nested;
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk');
        main = '$root/sled';
        wt = '$root/sled-wt';
        nested = '$main/nested';
        await Directory(main).create(recursive: true);
        await gitInit(main);
        fileOf('$main/own.bin', mib);
        fileOf('$root/big.bin', 8 * mib);
        linkOf('$main/outside', '$root/big.bin');
        await worktreeAt(main, wt, branch: 'wt');
        fileOf('$wt/w.bin', 2 * mib);
        await worktreeAt(main, nested);
        fileOf('$nested/n.bin', 3 * mib);
        await worktreeAt(main, '$main/.ruddr/review-s1');
        fileOf('$main/.ruddr/review-s1/r.bin', 4 * mib);
        await worktreeAt(main, '$root/sled-gone');
        await Directory('$root/sled-gone').delete(recursive: true);
        final claudeTemp = '$root/claude-temp';
        fileOf(
          '$claudeTemp/${ClaudeSessions.projectOf(main)}/s1/scratchpad/a.bin',
          5 * mib,
        );
        fileOf(
          '$claudeTemp/${ClaudeSessions.projectOf(wt)}/s2/scratchpad/b.bin',
          mib,
        );
        final claudeHome = '$root/claude-home';
        fileOf(
          '$claudeHome/projects/${ClaudeSessions.projectOf(main)}/s1.jsonl',
          6 * mib,
        );
        final codexHome = '$root/codex';
        rolloutAt(
          codexHome,
          id: '019a0000-0000-7000-8000-000000000001',
          folder: '$main/ruddr_server',
          bytes: 512 * kib,
        );
        rolloutAt(
          codexHome,
          id: '019a0000-0000-7000-8000-000000000002',
          folder: '$root/elsewhere',
          bytes: 256 * kib,
        );
        fileOf('$root/ruddr-data/ruddr.db', 2 * mib);
        service = DiskService(
          projects: () async => [(id: 7, folder: main)],
          dataFolder: '$root/ruddr-data',
          machine: machineWith,
          inVm: false,
          keeps: [
            ClaudeKeeps(home: claudeHome, temp: claudeTemp),
            CodexKeeps(home: codexHome),
          ],
          sizeOf: apparentSize,
          diskUsed: () async => 100 * gib,
        );
        addTearDown(service.close);
      });

      group('when the disk is measured, and the app reads it off the wire,', () {
        late wire.DiskReading reading;
        late wire.ProjectDisk sled;

        setUpAll(() async {
          reading = onTheWire(await firstReadingOf(service.watch()));
          sled = reading.projects.single;
        });

        test(
          'then sled\'s folder holds its own 1 MiB: not the link\'s file, nor the worktree and checkout inside it.',
          () {
            expect([sled.projectId, sled.folder], [7, about(mib)]);
          },
        );

        test(
          'then its worktrees are wt\'s 2 MiB on wt and the inner one\'s 3 MiB, detached, the gone one left out.',
          () {
            expect(
              {
                for (final worktree in sled.worktrees)
                  worktree.path: [worktree.branch, worktree.size],
              },
              {
                wt: ['wt', about(2 * mib)],
                nested: [null, about(3 * mib)],
              },
            );
          },
        );

        test('then its lands and reviews are one checkout of 4 MiB.', () {
          expect([sled.checkoutCount, sled.checkouts], [1, about(4 * mib)]);
        });

        test('then its scratchpads are two folders of 6 MiB.', () {
          expect(
            [
              sled.scratchpadFolders,
              sled.scratchpads,
            ],
            [2, about(6 * mib)],
          );
        });

        test(
          'then its sessions are Claude\'s 6 MiB and the 512 KiB rollout that ran inside it.',
          () {
            expect(
              [
                sled.claudeSessions,
                sled.codexSessions,
              ],
              [about(6 * mib), 512 * kib],
            );
          },
        );

        test(
          'then its agents\' sessions name each agent, Claude\'s 6 MiB and Codex\'s 512 KiB, as its fields named after them do.',
          () {
            expect(
              [
                for (final sessions in sled.agentSessions!)
                  [sessions.agent, sessions.bytes],
              ],
              [
                [wire.AgentKind.claude, about(6 * mib)],
                [wire.AgentKind.codex, 512 * kib],
              ],
            );
          },
        );

        test('then Ruddr\'s own data holds 2 MiB.', () {
          expect(reading.ruddr, about(2 * mib));
        });
      });
    },
  );

  group(
    'Given the project sled, the second of two worktrees of a bare repository, on branch-b and holding 2 MiB, the other on branch-a holding 1 MiB,',
    () {
      late String root;
      late DiskService service;

      setUpAll(() async {
        root = await scratchFolder('disk-bare-repository');
        await Directory('$root/source').create();
        await gitInit('$root/source');
        await gitIn(root, ['clone', '-q', '--bare', 'source', 'sled.git']);
        await worktreeAt(
          '$root/sled.git',
          '$root/branch-a',
          branch: 'branch-a',
        );
        await worktreeAt(
          '$root/sled.git',
          '$root/branch-b',
          branch: 'branch-b',
        );
        fileOf('$root/branch-a/a.bin', mib);
        fileOf('$root/branch-b/b.bin', 2 * mib);
        service = DiskService(
          projects: () async => [(id: 1, folder: '$root/branch-b')],
          dataFolder: '$root/ruddr-data',
          machine: machineWith,
          inVm: false,
          sizeOf: apparentSize,
          diskUsed: () async => 100 * gib,
        );
        addTearDown(service.close);
      });

      test(
        'when the disk is measured, '
        'then sled\'s folder holds its 2 MiB, and its one worktree is branch-a\'s 1 MiB.',
        () async {
          await service.measure();

          final sled = service.reading!.projects.single;
          expect(
            [
              sled.folder,
              for (final worktree in sled.worktrees)
                [worktree.path, worktree.branch, worktree.size],
            ],
            [
              about(2 * mib),
              ['$root/branch-a', 'branch-a', about(mib)],
            ],
          );
        },
      );
    },
  );

  group('Given the project bare, a folder in no repository holding 1 MiB,', () {
    late DiskService service;

    setUpAll(() async {
      final root = await scratchFolder('disk-bare');
      fileOf('$root/bare/b.bin', mib);
      fileOf('$root/ruddr-data/ruddr.db', kib);
      service = DiskService(
        projects: () async => [(id: 3, folder: '$root/bare')],
        dataFolder: '$root/ruddr-data',
        machine: machineWith,
        inVm: false,
        sizeOf: apparentSize,
        diskUsed: () async => 100 * gib,
      );
      addTearDown(service.close);
    });

    test(
      'when the disk is measured, '
      'then bare holds its 1 MiB, with no worktrees and no checkouts.',
      () async {
        await service.measure();

        final bare = service.reading!.projects.single;
        expect(
          [bare.folder, bare.worktrees, bare.checkoutCount, bare.checkouts],
          [about(mib), isEmpty, 0, 0],
        );
      },
    );
  });

  group(
    'Given WSL inside Windows: C: of 900 GiB with 100 GiB free, WSL\'s disk image of 120 GiB using 100 GiB inside, the project sled holding 30 GiB in its folder, and Ruddr\'s data 1 GiB,',
    () {
      late DiskService service;

      setUpAll(() async {
        final sizes = {'/disk/sled': 30 * gib, '/disk/ruddr': gib};
        service = DiskService(
          projects: () async => [(id: 1, folder: '/disk/sled')],
          dataFolder: '/disk/ruddr',
          machine: () => machineWith(
            diskTotal: 900 * gib,
            diskFree: 100 * gib,
            wslDiskHolds: 120 * gib,
          ),
          inVm: true,
          git: ReviewGit(git: '/no/git'),
          sizeOf: (folder) async => sizes[folder],
          diskUsed: () async => 100 * gib,
        );
        addTearDown(service.close);
      });

      group('when the disk is measured, and the app reads it off the wire,', () {
        late wire.DiskReading reading;

        setUpAll(() async {
          reading = onTheWire(await firstReadingOf(service.watch()));
        });

        test(
          'then the rest of WSL is 69 GiB, Windows 680 GiB, and WSL\'s disk holds 20 GiB free.',
          () {
            expect(
              [reading.wslOther, reading.windowsOther, reading.wslFree],
              [69 * gib, 680 * gib, 20 * gib],
            );
          },
        );

        test('then there\'s no figure for a machine of its own.', () {
          expect(reading.other, isNull);
        });
      });
    },
  );

  group(
    'Given WSL inside Windows: C: of 1000 GiB with 258 GiB free, 742 GiB used, WSL\'s disk image holding 393 GiB of it and using 295 GiB inside, and no project,',
    () {
      late DiskService service;

      setUpAll(() async {
        service = DiskService(
          projects: () async => [],
          dataFolder: '/disk/ruddr',
          machine: () => machineWith(
            diskTotal: 1000 * gib,
            diskFree: 258 * gib,
            wslDiskHolds: 393 * gib,
          ),
          inVm: true,
          git: ReviewGit(git: '/no/git'),
          sizeOf: (folder) async => null,
          diskUsed: () async => 295 * gib,
        );
        addTearDown(service.close);
      });

      test(
        'when the disk is measured, '
        'then Windows\' other is 349 GiB, and WSL\'s disk holds 98 GiB free.',
        () async {
          final reading = onTheWire(await firstReadingOf(service.watch()));

          expect(
            [reading.windowsOther, reading.wslFree],
            [349 * gib, 98 * gib],
          );
        },
      );
    },
  );

  group(
    'Given WSL\'s disk image holding 300 GiB of L:, a drive of 1863 GiB with 1500 free, and Windows\' own C: of 930 GiB with 124 free,',
    () {
      late Machine machine;
      late DiskService service;

      setUp(() {
        machine = machineWith(
          diskName: 'L:',
          diskTotal: 1863 * gib,
          diskFree: 1500 * gib,
          wslDiskHolds: 300 * gib,
          windowsDrive: MachineDrive(
            name: 'C:',
            total: 930 * gib,
            free: 124 * gib,
          ),
        );
        service = DiskService(
          projects: () async => [],
          dataFolder: '/disk/ruddr',
          machine: () => machine,
          inVm: true,
          git: ReviewGit(git: '/no/git'),
          sizeOf: (folder) async => null,
          diskUsed: () async => 280 * gib,
        );
        addTearDown(service.close);
      });

      test(
        'when the disk is measured, '
        'then Windows\' other is the 63 GiB that lie on L: beside the image, told as L:\'s, with nothing of C:\'s.',
        () async {
          final reading = onTheWire(await firstReadingOf(service.watch()));

          expect([reading.windowsOther, reading.diskName], [63 * gib, 'L:']);
        },
      );

      test(
        'when the disk is measured, and the machine\'s main disk reads as C: after it, '
        'then the walk\'s reading still tells that it was L:.',
        () async {
          await service.measure();
          machine = machineWith(
            diskName: 'C:',
            diskTotal: 930 * gib,
            diskFree: 124 * gib,
          );
          final reading = onTheWire(await firstReadingOf(service.watch()));

          expect(reading.diskName, 'L:');
        },
      );
    },
  );

  group(
    'Given a machine of its own whose main disk of 1000 GiB has 800 GiB free, as its head shows it, the project sled holding 30 GiB in its folder, and Ruddr\'s data 1 GiB,',
    () {
      late DiskService service;

      setUpAll(() async {
        final sizes = {'/disk/sled': 30 * gib, '/disk/ruddr': gib};
        service = DiskService(
          projects: () async => [(id: 1, folder: '/disk/sled')],
          dataFolder: '/disk/ruddr',
          machine: () =>
              machineWith(diskTotal: 1000 * gib, diskFree: 800 * gib),
          inVm: false,
          git: ReviewGit(git: '/no/git'),
          sizeOf: (folder) async => sizes[folder],
        );
        addTearDown(service.close);
      });

      group(
        'when the disk is measured, and the app reads it off the wire,',
        () {
          late wire.DiskReading reading;

          setUpAll(() async {
            reading = onTheWire(await firstReadingOf(service.watch()));
          });

          test('then the rest of its disk is 169 GiB.', () {
            expect(reading.other, 169 * gib);
          });

          test('then it has none of WSL\'s or Windows\' figures.', () {
            expect(
              [reading.wslOther, reading.windowsOther, reading.wslFree],
              [null, null, null],
            );
          });
        },
      );
    },
  );

  group(
    'Given a Mac whose main disk, the data volume\'s container of 1000 GiB, has 600 GiB free, the data volume itself using 300 GiB and the System volume and the others the other 100, the project sled holding 30 GiB in its folder, and Ruddr\'s data 1 GiB,',
    () {
      late DiskService service;

      setUpAll(() async {
        final sizes = {'/disk/sled': 30 * gib, '/disk/ruddr': gib};
        service = DiskService(
          projects: () async => [(id: 1, folder: '/disk/sled')],
          dataFolder: '/disk/ruddr',
          machine: () =>
              machineWith(diskTotal: 1000 * gib, diskFree: 600 * gib),
          inVm: false,
          git: ReviewGit(git: '/no/git'),
          sizeOf: (folder) async => sizes[folder],
          diskUsed: () async => 300 * gib,
        );
        addTearDown(service.close);
      });

      test(
        'when the disk is measured, and the app reads it off the wire, '
        'then the rest of its disk is 369 GiB: all its container holds but the project and Ruddr, the System volume\'s with it.',
        () async {
          final reading = onTheWire(await firstReadingOf(service.watch()));

          expect(reading.other, 369 * gib);
        },
      );
    },
  );

  group(
    'Given the project sled, a folder in no repository, and Codex\'s rollout of 512 KiB that ran in it, packed away,',
    () {
      late String path;
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk-packed');
        final folder = '$root/sled';
        await Directory(folder).create();
        path = rolloutAt(
          '$root/codex',
          id: '019a0000-0000-7000-8000-000000000010',
          folder: folder,
          bytes: 512 * kib,
        );
        await packsAway(path);
        service = DiskService(
          projects: () async => [(id: 1, folder: folder)],
          dataFolder: '$root/ruddr-data',
          machine: machineWith,
          inVm: false,
          keeps: [CodexKeeps(home: '$root/codex')],
          sizeOf: apparentSize,
          diskUsed: () async => 100 * gib,
        );
        addTearDown(service.close);
      });

      group('when the disk is measured,', () {
        final reads = CountedReads(only: (path) => path.endsWith('.zst'));

        setUpAll(() => reads.run(service.measure));

        test('then Codex\'s sessions are what the packed file takes.', () {
          expect(
            service.reading!.projects.single.codexSessions,
            File('$path.zst').lengthSync(),
          );
        });

        test('then the server\'s own loop unpacks none of it.', () {
          expect(reads.opened, isEmpty);
        });
      });
    },
  );

  group(
    'Given the project sled, a folder in no repository, the server\'s CODEX_HOME and CLAUDE_CONFIG_DIR exported empty, Codex\'s rollout of 512 KiB that ran in it under ~/.codex, and Claude\'s sessions for it of 1 MiB under ~/.claude,',
    () {
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk-empty-homes');
        final folder = '$root/sled';
        await Directory(folder).create();
        rolloutAt(
          '$root/.codex',
          id: '019a0000-0000-7000-8000-000000000009',
          folder: folder,
          bytes: 512 * kib,
        );
        fileOf(
          '$root/.claude/projects/${ClaudeSessions.projectOf(folder)}/s1.jsonl',
          mib,
        );
        service = DiskService(
          projects: () async => [(id: 1, folder: folder)],
          dataFolder: '$root/ruddr-data',
          machine: machineWith,
          inVm: false,
          keeps: AgentKeeps.of({
            'CODEX_HOME': '',
            'CLAUDE_CONFIG_DIR': '',
            'CLAUDE_CODE_TMPDIR': '$root/tmp',
          }, root).agents,
          sizeOf: apparentSize,
          diskUsed: () async => 100 * gib,
        );
        addTearDown(service.close);
      });

      group('when the disk is measured,', () {
        late ProjectDisk sled;

        setUpAll(() async {
          await service.measure();
          sled = service.reading!.projects.single;
        });

        test(
          'then Codex\'s sessions are its 512 KiB rollout under ~/.codex, as Codex takes an empty CODEX_HOME for none.',
          () {
            expect(sled.codexSessions, 512 * kib);
          },
        );

        test(
          'then Claude\'s sessions are its 1 MiB under ~/.claude, as Claude takes an empty CLAUDE_CONFIG_DIR for none.',
          () {
            expect(sled.claudeSessions, about(mib));
          },
        );
      });
    },
  );

  test(
    'Given the project sled, a folder in no repository, Grok\'s session that ran in its folder app holding 1 MiB, and one that ran elsewhere holding 2 MiB, '
    'and Antigravity\'s conversation that ran in sled, with 512 KiB of steps and a 256 KiB store, and one that ran elsewhere with 128 KiB of steps, '
    'when the disk is measured, '
    'then its agents\' sessions are Grok\'s 1 MiB and Antigravity\'s 768 KiB.',
    () async {
      final root = await scratchFolder('disk-grok-antigravity');
      final sled = '$root/sled';
      await Directory(sled).create();
      final grokHome = '$root/grok';
      const inside = 'c0ffee00-0000-4000-8000-000000000388';
      const outside = 'c0ffee00-0000-4000-8000-000000000389';
      await grokRecord(grokHome, inside, folders: ['$sled/app']);
      fileOf('${grokSessionFolder(grokHome, inside)}/session.sqlite', mib);
      await grokRecord(grokHome, outside, folders: ['$root/elsewhere']);
      fileOf('${grokSessionFolder(grokHome, outside)}/session.sqlite', 2 * mib);
      final agyHome = '$root/antigravity';
      const ran = 'c0ffee00-0000-4000-8000-00000000038a';
      const away = 'c0ffee00-0000-4000-8000-00000000038b';
      await antigravitySummary(agyHome, ran, folders: [sled]);
      fileOf(antigravityTranscriptOf(agyHome, ran), 512 * kib);
      fileOf('$agyHome/conversations/$ran.db', 256 * kib);
      await antigravitySummary(agyHome, away, folders: ['$root/elsewhere']);
      fileOf(antigravityTranscriptOf(agyHome, away), 128 * kib);
      final service = DiskService(
        projects: () async => [(id: 1, folder: sled)],
        dataFolder: '$root/ruddr-data',
        machine: machineWith,
        inVm: false,
        keeps: [
          GrokKeeps(home: grokHome),
          AntigravityKeeps(home: agyHome),
        ],
        sizeOf: apparentSize,
        diskUsed: () async => 100 * gib,
      );
      addTearDown(service.close);

      await service.measure();

      expect(
        [
          for (final sessions
              in service.reading!.projects.single.agentSessions!)
            [sessions.agent, sessions.bytes],
        ],
        [
          [AgentKind.grok, about(mib)],
          [AgentKind.antigravity, about(768 * kib)],
        ],
      );
    },
  );

  test(
    'Given the project sled, a folder in no repository, and Grok\'s session that ran in it holding 1 MiB, which Grok archived since (S388), '
    'when the disk is measured, '
    'then its Grok sessions are 1 MiB, as the session\'s folder stays on the disk.',
    () async {
      final root = await scratchFolder('disk-grok-archived');
      final sled = '$root/sled';
      await Directory(sled).create();
      final grokHome = '$root/grok';
      const shelved = 'c0ffee00-0000-4000-8000-00000000038d';
      await grokRecord(grokHome, shelved, folders: [sled], archived: true);
      fileOf('${grokSessionFolder(grokHome, shelved)}/session.sqlite', mib);
      final service = DiskService(
        projects: () async => [(id: 1, folder: sled)],
        dataFolder: '$root/ruddr-data',
        machine: machineWith,
        inVm: false,
        keeps: [GrokKeeps(home: grokHome)],
        sizeOf: apparentSize,
        diskUsed: () async => 100 * gib,
      );
      addTearDown(service.close);

      await service.measure();

      expect(
        [
          for (final sessions
              in service.reading!.projects.single.agentSessions!)
            [sessions.agent, sessions.bytes],
        ],
        [
          [AgentKind.grok, about(mib)],
        ],
      );
    },
  );

  test(
    'Given the project ledger, a folder in no repository, renamed from sled, whose old path links to it, as a rename leaves it (S388), '
    'and Codex\'s rollout of 512 KiB, Grok\'s session holding 1 MiB and Antigravity\'s conversation with 768 KiB of steps, each run in sled before and naming it still, '
    'when the disk is measured, '
    'then ledger\'s agents\' sessions are Codex\'s 512 KiB, Grok\'s 1 MiB and Antigravity\'s 768 KiB.',
    () async {
      final root = await scratchFolder('disk-renamed');
      final sled = '$root/sled';
      final ledger = '$root/ledger';
      await Directory(sled).create();
      final codexHome = '$root/codex';
      rolloutAt(
        codexHome,
        id: '019a0000-0000-7000-8000-000000000388',
        folder: sled,
        bytes: 512 * kib,
      );
      final grokHome = '$root/grok';
      const grok = 'c0ffee00-0000-4000-8000-00000000038e';
      await grokRecord(grokHome, grok, folders: [sled]);
      fileOf('${grokSessionFolder(grokHome, grok)}/session.sqlite', mib);
      final agyHome = '$root/antigravity';
      const agy = 'c0ffee00-0000-4000-8000-00000000038f';
      await antigravitySummary(agyHome, agy, folders: [sled]);
      fileOf(antigravityTranscriptOf(agyHome, agy), 768 * kib);
      await moveLinked(sled, ledger, Undos());
      final service = DiskService(
        projects: () async => [(id: 1, folder: ledger)],
        dataFolder: '$root/ruddr-data',
        machine: machineWith,
        inVm: false,
        keeps: [
          CodexKeeps(home: codexHome),
          GrokKeeps(home: grokHome),
          AntigravityKeeps(home: agyHome),
        ],
        sizeOf: apparentSize,
        diskUsed: () async => 100 * gib,
      );
      addTearDown(service.close);

      await service.measure();

      expect(
        [
          for (final sessions
              in service.reading!.projects.single.agentSessions!)
            [sessions.agent, sessions.bytes],
        ],
        [
          [AgentKind.codex, about(512 * kib)],
          [AgentKind.grok, about(mib)],
          [AgentKind.antigravity, about(768 * kib)],
        ],
      );
    },
  );

  group(
    'Given the project sled, a folder in no repository, and Codex\'s rollout of 512 KiB that ran in it, counted by a walk,',
    () {
      late String rollout;
      late DiskService service;

      setUpAll(() async {
        final root = await scratchFolder('disk-rollout');
        await Directory('$root/sled').create();
        final codexHome = '$root/codex';
        rollout = rolloutAt(
          codexHome,
          id: '019a0000-0000-7000-8000-000000000003',
          folder: '$root/sled',
          bytes: 512 * kib,
        );
        service = DiskService(
          projects: () async => [(id: 1, folder: '$root/sled')],
          dataFolder: '$root/ruddr-data',
          machine: machineWith,
          inVm: false,
          keeps: [CodexKeeps(home: codexHome)],
          sizeOf: apparentSize,
          diskUsed: () async => 100 * gib,
        );
        addTearDown(service.close);
        await service.measure();
      });

      test(
        'when its first line is written again naming another folder, slex, and the disk is measured again, '
        'then the rollout still counts for sled, as its folder was read once.',
        () async {
          final text = File(rollout).readAsStringSync();
          File(
            rollout,
          ).writeAsStringSync(text.replaceFirst('/sled"', '/slex"'));
          await service.measure();

          expect(service.reading!.projects.single.codexSessions, 512 * kib);
        },
      );
    },
  );

  group(
    'Given the project sled, a folder in no repository, and Codex\'s rollout that ran in it, whose first line wasn\'t written yet when a walk counted it,',
    () {
      late String root;
      late String codexHome;
      late DiskService service;

      setUpAll(() async {
        root = await scratchFolder('disk-unwritten');
        await Directory('$root/sled').create();
        codexHome = '$root/codex';
        File(
          rolloutPathOf(codexHome, '019a0000-0000-7000-8000-000000000004'),
        ).createSync(recursive: true);
        service = DiskService(
          projects: () async => [(id: 1, folder: '$root/sled')],
          dataFolder: '$root/ruddr-data',
          machine: machineWith,
          inVm: false,
          keeps: [CodexKeeps(home: codexHome)],
          sizeOf: apparentSize,
          diskUsed: () async => 100 * gib,
        );
        addTearDown(service.close);
        await service.measure();
      });

      test(
        'when its first line comes, in a rollout of 512 KiB, and the disk is measured again, '
        'then the rollout counts for sled.',
        () async {
          rolloutAt(
            codexHome,
            id: '019a0000-0000-7000-8000-000000000004',
            folder: '$root/sled',
            bytes: 512 * kib,
          );
          await service.measure();

          expect(service.reading!.projects.single.codexSessions, 512 * kib);
        },
      );
    },
  );

  group(
    'Given a disk measured at 10:00, with the project sled holding 30 GiB,',
    () {
      late DateTime now;
      late Completer<void> walks;
      late DiskService service;

      setUp(() async {
        now = DateTime.utc(2026, 11, 20, 10);
        // A walk measures each folder once this lets it.
        walks = Completer<void>()..complete();
        service = DiskService(
          projects: () async => [(id: 1, folder: '/disk/sled')],
          dataFolder: '/disk/ruddr',
          machine: machineWith,
          inVm: false,
          git: ReviewGit(git: '/no/git'),
          sizeOf: (folder) async {
            await walks.future;
            return folder == '/disk/sled' ? 30 * gib : 0;
          },
          diskUsed: () async => 100 * gib,
          now: () => now,
        );
        addTearDown(service.close);
        await service.measure();
      });

      test(
        'when the app watches the disk at 10:05, '
        'then it gets the reading of 10:00, and no walk runs.',
        () async {
          now = DateTime.utc(2026, 11, 20, 10, 5);
          walks = Completer<void>();
          addTearDown(walks.complete);
          final first = await service.watch().first;

          expect(
            [first.disk!.at, service.measuring],
            [DateTime.utc(2026, 11, 20, 10), false],
          );
        },
      );

      test(
        'when the app watches the disk at 10:11, '
        'then it gets the reading of 10:00, then a new one of 10:11.',
        () async {
          now = DateTime.utc(2026, 11, 20, 10, 11);
          final events = await service.watch().take(2).toList();

          expect(
            [for (final event in events) event.disk!.at],
            [
              DateTime.utc(2026, 11, 20, 10),
              DateTime.utc(2026, 11, 20, 10, 11),
            ],
          );
        },
      );

      test(
        'when it\'s measured now at 10:05, as ↻ asks, '
        'then the reading is of 10:05.',
        () async {
          now = DateTime.utc(2026, 11, 20, 10, 5);
          await service.measure();

          expect(service.reading!.at, DateTime.utc(2026, 11, 20, 10, 5));
        },
      );
    },
  );

  test(
    'Given a disk never measured, with the project sled holding 30 GiB, '
    'when the app watches the disk, '
    'then its first reading is a walk\'s, of sled.',
    () async {
      final service = DiskService(
        projects: () async => [(id: 1, folder: '/disk/sled')],
        dataFolder: '/disk/ruddr',
        machine: machineWith,
        inVm: false,
        git: ReviewGit(git: '/no/git'),
        sizeOf: (folder) async => folder == '/disk/sled' ? 30 * gib : 0,
        diskUsed: () async => 100 * gib,
      );
      addTearDown(service.close);
      final first = await firstReadingOf(service.watch());

      expect(first.disk!.projects.single.folder, 30 * gib);
    },
  );
}
