import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// The main disk in the machine bar, named by its system (S271; platform.md,
/// macOS: neutral fields, the disk's name): C: inside Windows, as the
/// PowerShell loop reads it, and a machine's own disk off a VM, as
/// `df -P -k` reads it.
void main() {
  group(
    'Given sled-box, a Linux machine of its own with 32 GiB of RAM, 20 available, its main disk / of 1000 GiB with 250 free,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          vm: null,
          os: 'Ubuntu 24.04',
          host: 'sled-box',
          meminfo: meminfoOf(total: 32, available: 20),
          diskName: '/',
          mainDisk: (total: 1000 * gib, used: 750 * gib, free: 250 * gib),
        );
      });

      group('when the app reads the machine off the wire,', () {
        late wire.Machine machine;

        setUpAll(() async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.ramTotal != null);
          machine = onTheWire(events.last);
        });

        test('then its disk is /, of 1000 GiB with 250 free.', () {
          expect(
            [machine.diskName, machine.diskTotal, machine.diskFree],
            ['/', 1000 * gib, 250 * gib],
          );
        });

        test('then no drive of Windows\' is told beside it.', () {
          expect(machine.windowsDrive, isNull);
        });
      });
    },
  );

  group(
    'Given Windows\' loop reading C: at 930 GiB with 124 free, and WSL\'s own disk / of 1000 GiB with 250 free,',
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
              diskFree: 124,
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
          diskName: '/',
          mainDisk: (total: 1000 * gib, used: 750 * gib, free: 250 * gib),
        );
      });

      group('when the app reads the machine off the wire,', () {
        late wire.Machine machine;

        setUpAll(() async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);
          machine = onTheWire(events.last);
        });

        test('then its disk is C:, of 930 GiB with 124 free.', () {
          expect(
            [machine.diskName, machine.diskTotal, machine.diskFree],
            ['C:', 930 * gib, 124 * gib],
          );
        });
      });
    },
  );

  test(
    'Given what df -P -k printed of a Mac\'s data volume, named with a space, its container 239362496 KiB with 68065824 available, the volume itself using 143563704, the System volume and the others holding the rest, '
    'when it is read, '
    'then the disk is the container\'s size, with the volume\'s used and the container\'s free, in bytes.',
    () {
      final disk = DiskService.mainDiskIn(
        'Filesystem   1024-blocks      Used Available Capacity  Mounted on\n'
        'map auto_home  239362496 143563704  68065824    68%    /System/Volumes/Data\n',
      );

      expect(disk, (
        total: 239362496 * 1024,
        used: 143563704 * 1024,
        free: 68065824 * 1024,
      ));
    },
  );
}
