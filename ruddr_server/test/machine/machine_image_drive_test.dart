import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// The main disk inside Windows (S920; machine.md, Machine): the drive your
/// agents' work stands on, the one WSL's disk image is on, with Windows' own,
/// C:, told beside it where that's another. What's low on it is
/// disk_troubles_test.dart's, and what the image holds of it
/// machine_wsl_disk_test.dart's.
void main() {
  /// The first reading an app gets off the wire of a server that starts with
  /// Windows' loop giving [line] (mechanics only).
  Future<wire.Machine> firstReading(Map<String, Object?> line) async {
    final world = await MachineWorld.start(
      windows: [line],
      meminfo: meminfoOf(total: 60, available: 47),
      watchedBeforeStart: true,
    );
    await until(() => world.startWatch.isNotEmpty, what: 'the first reading');
    return onTheWire(world.startWatch.first);
  }

  group(
    'Given Windows\' loop reading C: at 930 GiB with 124 free, and WSL\'s disk image on L:, a drive of 1863 GiB with 1500 free,',
    () {
      late Map<String, Object?> line;

      setUpAll(() {
        line = windowsLine(
          cpu: 20,
          ramTotal: 80,
          available: 27,
          vm: 22,
          diskTotal: 930,
          diskFree: 124,
          image: r'L:\scratch-s920-never-created\ext4.vhdx',
          imageDriveTotal: 1863,
          imageDriveFree: 1500,
        );
      });

      group('when the server starts, and the app gets its first reading,', () {
        late wire.Machine machine;

        setUpAll(() async {
          machine = await firstReading(line);
        });

        test('then its disk is L:, of 1863 GiB with 1500 free, read.', () {
          expect(
            [
              machine.diskName,
              machine.diskTotal,
              machine.diskFree,
              machine.diskUnread,
            ],
            ['L:', 1863 * gib, 1500 * gib, null],
          );
        });

        test(
          'then Windows\' own drive is beside it, C:, of 930 GiB with 124 free.',
          () {
            final own = machine.windowsDrive;
            expect(
              [own?.name, own?.total, own?.free],
              ['C:', 930 * gib, 124 * gib],
            );
          },
        );
      });
    },
  );

  group(
    'Given Windows\' loop reading C: at 930 GiB with 124 free, and WSL\'s disk image on L:, a drive that can\'t be read,',
    () {
      late Map<String, Object?> line;

      setUpAll(() {
        line = windowsLine(
          cpu: 20,
          ramTotal: 80,
          available: 27,
          vm: 22,
          diskTotal: 930,
          diskFree: 124,
          image: r'L:\scratch-s920-never-created\ext4.vhdx',
          imageDriveTotal: null,
          imageDriveFree: null,
        );
      });

      group('when the server starts, and the app gets its first reading,', () {
        late wire.Machine machine;

        setUpAll(() async {
          machine = await firstReading(line);
        });

        test(
          'then L: is told as unread, and the main disk\'s name and figures are all none.',
          () {
            expect(
              [
                machine.diskUnread,
                machine.diskName,
                machine.diskTotal,
                machine.diskFree,
              ],
              ['L:', null, null, null],
            );
          },
        );

        test('then Windows\' own drive is beside it, C:.', () {
          expect(machine.windowsDrive?.name, 'C:');
        });
      });
    },
  );

  test(
    'Given Windows\' loop reading C: at 930 GiB with 124 free, and WSL\'s disk image on C:, its drive written "c:", '
    'when the server starts, and the app gets its first reading, '
    'then its disk is C:, of 930 GiB with 124 free, and no other drive is told beside it.',
    () async {
      final machine = await firstReading(
        windowsLine(
          cpu: 20,
          ramTotal: 80,
          available: 27,
          vm: 22,
          diskTotal: 930,
          diskFree: 124,
          image: r'c:\scratch-s920-never-created\ext4.vhdx',
          imageDriveTotal: 930,
          imageDriveFree: 124,
        ),
      );

      expect(
        [
          machine.diskName,
          machine.diskTotal,
          machine.diskFree,
          machine.windowsDrive,
        ],
        ['C:', 930 * gib, 124 * gib, null],
      );
    },
  );

  test(
    'Given Windows\' loop reading C: at 930 GiB with 124 free, and finding no disk image of WSL\'s, '
    'when the server starts, and the app gets its first reading, '
    'then its disk is C:, of 930 GiB with 124 free, and no other drive is told beside it.',
    () async {
      final machine = await firstReading(
        windowsLine(
          cpu: 20,
          ramTotal: 80,
          available: 27,
          vm: 22,
          diskTotal: 930,
          diskFree: 124,
        ),
      );

      expect(
        [
          machine.diskName,
          machine.diskTotal,
          machine.diskFree,
          machine.windowsDrive,
        ],
        ['C:', 930 * gib, 124 * gib, null],
      );
    },
  );
}
