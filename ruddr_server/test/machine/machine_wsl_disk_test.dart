import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';

/// WSL's disk in the Machine panel (S65; shell.md, Only the main disk):
/// what its image holds of C:, the blocks its file takes there, never its
/// length (S332), read with each of the PowerShell loop's lines, and what
/// its disk uses inside, df's Used for `/`, read at most once a minute,
/// its last reading sent with each line. A source missing leaves its
/// figure null. The loop finds the image from the distro's name, as the
/// server's start found it (S141; wsl_distro_test.dart), and names it as
/// Windows does; the server reaches it through WSL's mount of its drive.
void main() {
  group(
    'Given Windows\' loop naming WSL\'s disk image, a sparse file 506 GiB long holding 393 blocks, '
    'and df reading 346 GiB used on WSL\'s /,',
    () {
      late String image;
      late MachineWorld world;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('machine-image.');
        addTearDown(() => folder.delete(recursive: true));
        image = '${folder.path}/ext4.vhdx';
        await sparseFile(image, length: 506 * gib, blocks: 393);
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 20,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 105,
              image: await windowsNameOf(image),
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
          df: dfOf(used: 346),
        );
      });

      test(
        'when the app watches the machine, '
        'then it gets the 393 blocks the image holds, not its length, and the 346 GiB it uses inside.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);

          final machine = events.last.machine!;
          expect(
            [machine.wslDiskHolds, machine.wslDiskUses],
            [393 * block, 346 * gib],
          );
        },
      );

      test(
        'when a trim leaves the image holding 100 blocks, its length kept, '
        'and the loop writes its next line, at 30% CPU, '
        'then the app gets the 100 blocks it holds now.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu == 20);
          await sparseFile(image, length: 506 * gib, blocks: 100);
          await world.windowsWrites(
            windowsLine(
              cpu: 30,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 105,
              image: await windowsNameOf(image),
            ),
          );
          await until(() => events.last.machine?.cpu == 30);

          expect(events.last.machine!.wslDiskHolds, 100 * block);
        },
      );
    },
    tags: 'here',
    skip: wslPaths ? false : 'no wslpath here',
  );

  group(
    'Given Windows\' loop naming WSL\'s disk image, a sparse file 506 GiB long holding 393 blocks, at 105 GiB free on C:, '
    'and hc asked at each reading,',
    () {
      late String image;
      late MachineWorld world;
      late List<MachineEvent> events;
      // Completed by the server's next look at its clock, as it reads the
      // loop's next line, once a test sets it.
      Completer<void>? lineRead;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('machine-image.');
        addTearDown(() => folder.delete(recursive: true));
        image = '${folder.path}/ext4.vhdx';
        await sparseFile(image, length: 506 * gib, blocks: 393);
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 20,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 105,
              image: await windowsNameOf(image),
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
          hcEvery: Duration.zero,
          now: () {
            lineRead?.complete();
            lineRead = null;
            return DateTime.now();
          },
        );
        events = world.watching();
        await until(() => events.lastOrNull?.machine?.cpu == 20);
      });

      test(
        'when a reading the server begins waits on hc, a trim leaves the image holding 100 blocks, '
        'and the loop writes its next line meanwhile, at 106 GiB free, '
        'then each reading at 106 GiB free holds the 100 blocks.',
        () async {
          final asked = Completer<void>();
          final answered = Completer<Object?>();
          addTearDown(() {
            if (!answered.isCompleted) answered.complete({'pid': 1});
          });
          final answer = world.core.onCall;
          world.core.onCall = (method, params) {
            if (method != 'server.status' || asked.isCompleted) {
              return answer(method, params);
            }
            asked.complete();
            return answered.future;
          };
          world.machine.coreAsked(true);
          await untilDone(asked.future, 'the reading to ask hc');
          await sparseFile(image, length: 506 * gib, blocks: 100);
          final read = lineRead = Completer<void>();
          await world.windowsWrites(
            windowsLine(
              cpu: 30,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 106,
              image: await windowsNameOf(image),
            ),
          );
          await untilDone(read.future, 'the server to read the next line');
          answered.complete({'pid': 1});
          await until(
            () => events.any(
              (event) => event.machine?.wslDiskHolds == 100 * block,
            ),
          );

          expect(
            [
              for (final event in events)
                if (event.machine?.diskFree == 106 * gib)
                  event.machine!.wslDiskHolds,
            ],
            everyElement(100 * block),
          );
        },
      );
    },
    tags: 'here',
    skip: wslPaths ? false : 'no wslpath here',
  );

  group(
    'Given Windows\' loop naming WSL\'s disk image at "C:\\scratch-s332-never-created\\ext4.vhdx", where no file is, '
    'and C: of 930 GiB with 105 GiB free,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 20,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 105,
              image: r'C:\scratch-s332-never-created\ext4.vhdx',
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      test(
        'when the app watches the machine, '
        'then it gets no figure for what the image holds, and C:\'s 105 GiB free.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);

          final machine = events.last.machine!;
          expect(
            [machine.wslDiskHolds, machine.diskFree],
            [null, 105 * gib],
          );
        },
      );
    },
    tags: 'here',
    skip: wslPaths ? false : 'no wslpath here',
  );

  group(
    'Given Windows\' loop naming no WSL disk image, '
    'and no df to run,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 20,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 105,
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      test(
        'when the app watches the machine, '
        'then both of WSL\'s disk\'s figures are null, and C:\'s show.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);

          final machine = events.last.machine!;
          expect(
            [machine.wslDiskHolds, machine.wslDiskUses, machine.diskFree],
            [null, null, 105 * gib],
          );
        },
      );
    },
  );

  group(
    'Given a machine with no PowerShell loop, WSL using 13 GiB of RAM, '
    'and df reading 346 GiB used on WSL\'s / at 09:00,',
    () {
      late MachineWorld world;
      late DateTime clock;
      late List<MachineEvent> events;

      setUp(() async {
        clock = DateTime.utc(2026, 11, 11, 9);
        world = await MachineWorld.start(
          meminfo: meminfoOf(total: 60, available: 47),
          df: dfOf(used: 346),
          now: () => clock,
        );
        events = world.watching();
        await until(() => events.lastOrNull?.machine?.wslDiskUses != null);
      });

      test(
        'when df would read 300 GiB and WSL\'s RAM use changes to 14 GiB, at 09:00:59, '
        'then the app is told the 346 GiB used inside it kept, with WSL\'s 14 GiB.',
        () async {
          await world.dfPrints(dfOf(used: 300));
          clock = DateTime.utc(2026, 11, 11, 9, 0, 59);
          await File(
            world.meminfo,
          ).writeAsString(meminfoOf(total: 60, available: 46));
          await until(() => events.last.machine?.wslUses == 14 * gib);

          expect(events.last.machine!.wslDiskUses, 346 * gib);
        },
      );

      test(
        'when df would read 300 GiB, at 09:01, '
        'then the app is told the 300 GiB used inside.',
        () async {
          await world.dfPrints(dfOf(used: 300));
          clock = DateTime.utc(2026, 11, 11, 9, 1);
          await until(() => events.last.machine?.wslDiskUses == 300 * gib);

          expect(events.last.machine!.wslDiskUses, 300 * gib);
        },
      );
    },
  );

  group(
    'Given the loop\'s image lookup and line in Windows\' PowerShell for the distro "Probe", reading CPU 20, RAM 80 with 27 available, the VM holding 22, C: 930 with 105 free, and the drive its image is on 1863 with 40 free,',
    () {
      late String readings;

      setUp(() {
        readings =
            readingsOf(
              cpu: 20,
              total: 80,
              available: 27,
              held: 22,
              diskTotal: 930,
              diskFree: 105,
              imageDriveFree: 40,
              imageDriveTotal: 1863,
            ) +
            distroIs('Probe');
      });

      test(
        'when the registry names "Probe"\'s base path "\\\\?\\C:\\scratch-s65-never-created", and the line is written, '
        'then it is whole, naming the image "C:\\scratch-s65-never-created\\ext4.vhdx" with its "\\\\?\\" dropped, and the readings as they are.',
        () async {
          final line = await powershellWrites(
            readings +
                registryHolding(
                  name: 'Probe',
                  basePath: '\\\\?\\C:\\scratch-s65-never-created',
                ) +
                MachineService.imageLookup +
                MachineService.lineWriter,
          );

          expect(jsonDecode(line), {
            'cpu': 20,
            'memTotal': 80,
            'memAvailable': 27,
            'vm': 22,
            'diskTotal': 930,
            'diskFree': 105,
            'image': r'C:\scratch-s65-never-created\ext4.vhdx',
            'imageDriveFree': 40,
            'imageDriveTotal': 1863,
            'cpus': 8,
            'os': 'Microsoft Windows 11 Pro',
            'ms': 1000,
            'procs': null,
          });
        },
      );

      test(
        'when the registry names "Probe"\'s base path "\\\\?\\L:\\scratch-s920-never-created", and the line is written, '
        'then it names the image "L:\\scratch-s920-never-created\\ext4.vhdx", whether Windows has a drive L: or not.',
        () async {
          final line = await powershellWrites(
            readings +
                registryHolding(
                  name: 'Probe',
                  basePath: '\\\\?\\L:\\scratch-s920-never-created',
                ) +
                MachineService.imageLookup +
                MachineService.lineWriter,
          );

          expect(
            (jsonDecode(line) as Map)['image'],
            r'L:\scratch-s920-never-created\ext4.vhdx',
          );
        },
      );

      test(
        'when the registry can\'t be read and the line is written, '
        'then it is whole, naming no image, and the readings as they are.',
        () async {
          final line = await powershellWrites(
            readings +
                failingRegistry +
                MachineService.imageLookup +
                MachineService.lineWriter,
          );

          expect(jsonDecode(line), {
            'cpu': 20,
            'memTotal': 80,
            'memAvailable': 27,
            'vm': 22,
            'diskTotal': 930,
            'diskFree': 105,
            'image': null,
            'imageDriveFree': 40,
            'imageDriveTotal': 1863,
            'cpus': 8,
            'os': 'Microsoft Windows 11 Pro',
            'ms': 1000,
            'procs': null,
          });
        },
      );
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  test(
    'Given WSL\'s disk image on C:, '
    'when the loop reads the drive the image is on, '
    'then its size is C:\'s.',
    () async {
      final read = await powershellWrites(
        '${imageAt(r'C:\scratch-s920-never-created\ext4.vhdx')}'
        '${MachineService.imageDriveReader}'
        r"$c = [System.IO.DriveInfo]::new('C')"
        '\n'
        r"$out.Write($imageDriveTotal + ' of ' + $c.TotalSize)",
      );

      final [size, c] = read.split(' of ');
      expect([int.tryParse(size), size], [isPositive, c]);
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  test(
    'Given WSL\'s disk image on a drive that isn\'t there, '
    'when the loop reads the drive the image is on, '
    'then it has no figure for its free space or its size.',
    () async {
      final read = await powershellWrites(
        '$imageOnNoDrive${MachineService.imageDriveReader}'
        r"$out.Write($imageDrive + ' of ' + $imageDriveTotal)",
      );

      expect(read, 'null of null');
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );
}
