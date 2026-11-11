import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';

/// WSL's disk in the Machine panel (S65; shell.md, Only the main disk):
/// what its image holds of C:, with each of the PowerShell loop's lines,
/// and what its disk uses inside, df's Used for `/`, read at most once a
/// minute, its last reading sent with each line. A source missing leaves
/// its figure null. The loop finds the image from the distro's name:
/// `WSL_DISTRO_NAME`, which a service's environment hasn't, else
/// `wslpath -w /`'s.
void main() {
  group(
    'Given Windows\' loop reading WSL\'s disk image at 486 GiB of C:\'s 930, '
    'and df reading 346 GiB used on WSL\'s /,',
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
              wslDisk: 486,
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
          df: dfOf(used: 346),
        );
      });

      test(
        'when the app watches the machine, '
        'then it gets the 486 GiB the image holds and the 346 GiB it uses inside.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);

          final machine = events.last.machine!;
          expect(
            [machine.wslDiskHolds, machine.wslDiskUses],
            [486 * gib, 346 * gib],
          );
        },
      );
    },
  );

  group(
    'Given Windows\' loop writing no size for WSL\'s disk image, '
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
    'Given the loop\'s image lookup and line in Windows\' PowerShell for the distro "Probe", '
    'reading CPU 20, RAM 80 with 27 available, the VM holding 22, and C: 930 with 105 free,',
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
            ) +
            distroIs('Probe');
      });

      test(
        'when the registry names "Probe"\'s base path "\\\\?\\C:\\scratch-s65-never-created", which holds no image, and the line is written, '
        'then it is whole, with no size for the image and the readings as they are.',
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
            'wslDisk': null,
          });
        },
      );

      test(
        'when the registry can\'t be read and the line is written, '
        'then it is whole, with no size for the image and the readings as they are.',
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
            'wslDisk': null,
          });
        },
      );

      test(
        'when the registry names "Probe"\'s base path, with "\\\\?\\" before it, as a folder holding a 4096-byte ext4.vhdx, and the line is written, '
        'then its size for the image is 4096.',
        () async {
          final folder = await Directory.systemTemp.createTemp('image.');
          addTearDown(() => folder.delete(recursive: true));
          await File(
            '${folder.path}/ext4.vhdx',
          ).writeAsBytes(List.filled(4096, 0));
          final windowsFolder =
              '${(await Process.run('wslpath', ['-w', folder.path])).stdout}'
                  .trim();

          final line = await powershellWrites(
            readings +
                registryHolding(
                  name: 'Probe',
                  basePath: '\\\\?\\$windowsFolder',
                ) +
                MachineService.imageLookup +
                MachineService.lineWriter,
          );

          expect((jsonDecode(line) as Map)['wslDisk'], 4096);
        },
      );
    },
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  group('Given a service\'s environment, with no WSL_DISTRO_NAME,', () {
    test(
      'when wslpath names WSL\'s root "\\\\wsl.localhost\\Ubuntu-24.04\\", '
      'then the loop looks for the image of "Ubuntu-24.04".',
      () {
        final name = MachineService.distroName(
          {'HOME': '/home/me'},
          () => '\\\\wsl.localhost\\Ubuntu-24.04\\\n',
        );

        expect(name, 'Ubuntu-24.04');
      },
    );

    test(
      'when an older WSL\'s wslpath names WSL\'s root "\\\\wsl\$\\Ubuntu\\", '
      'then the loop looks for the image of "Ubuntu".',
      () {
        final name = MachineService.distroName(
          {'HOME': '/home/me'},
          () => '\\\\wsl\$\\Ubuntu\\\n',
        );

        expect(name, 'Ubuntu');
      },
    );

    test(
      'when there is no wslpath, '
      'then the loop looks for no image.',
      () {
        final name = MachineService.distroName({
          'HOME': '/home/me',
        }, () => null);

        expect(name, isNull);
      },
    );
  });

  group('Given a shell\'s environment, with WSL_DISTRO_NAME "Debian",', () {
    test(
      'when wslpath names WSL\'s root "\\\\wsl.localhost\\Ubuntu\\", '
      'then the loop looks for the image of "Debian".',
      () {
        final name = MachineService.distroName(
          {'WSL_DISTRO_NAME': 'Debian'},
          () => '\\\\wsl.localhost\\Ubuntu\\\n',
        );

        expect(name, 'Debian');
      },
    );
  });
}
