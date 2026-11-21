import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/disk_folders.dart' show machineWith;
import 'support/fake_accounts.dart';
import 'support/machine_world.dart';

/// The app's `machine.watch` (S47; SPEC §23): the machine's stream, as the
/// server's service gives it; and `machine.watchDisk` and `measureDisk`
/// (S144), where the disk goes.
void main() {
  withServerpod('Watching the machine', (sessionBuilder, endpoints) {
    group('Given a machine with no PowerShell loop, and WSL using 13 GiB,', () {
      setUpAll(() async {
        final world = await MachineWorld.start(
          meminfo: meminfoOf(total: 60, available: 47),
        );
        RuddrServices.machine = world.machine;
        addTearDown(() => RuddrServices.machine = null);
      });

      group('when the app watches the machine through its endpoint,', () {
        late List<MachineEvent> events;

        setUpAll(() async {
          events = <MachineEvent>[];
          final subscription = endpoints.machine
              .watch(sessionBuilder)
              .listen(events.add);
          addTearDown(subscription.cancel);
          await until(() => events.isNotEmpty);
        });

        test('then it gets a reading with WSL\'s 13 GiB.', () {
          expect(
            [events.first.kind, events.first.machine?.wslUses],
            [MachineEventKind.reading, 13 * gib],
          );
        });
      });
    });

    group(
      'Given the disk measured at 10:00, with the project sled holding 30 GiB,',
      () {
        late DateTime now;

        setUpAll(() async {
          now = DateTime.utc(2026, 11, 20, 10);
          final disk = DiskService(
            projects: () async => [(id: 1, folder: '/disk/sled')],
            dataFolder: '/disk/ruddr',
            machine: machineWith,
            inVm: false,
            git: ReviewGit(git: '/no/git'),
            sizeOf: (folder) async => folder == '/disk/sled' ? 30 * gib : 0,
            diskUsed: () async => 100 * gib,
            now: () => now,
          );
          RuddrServices.disk = disk;
          addTearDown(() => RuddrServices.disk = null);
          addTearDown(disk.close);
          await disk.measure();
        });

        group(
          'when the app watches the disk through its endpoint, and asks it to measure now at 10:05,',
          () {
            late List<DiskEvent> events;

            setUpAll(() async {
              events = <DiskEvent>[];
              final subscription = endpoints.machine
                  .watchDisk(sessionBuilder)
                  .listen(events.add);
              addTearDown(subscription.cancel);
              await until(() => events.isNotEmpty);
              now = DateTime.utc(2026, 11, 20, 10, 5);
              await endpoints.machine.measureDisk(sessionBuilder);
              await until(() => events.length == 2);
            });

            test(
              'then it gets the reading of 10:00, then the one of 10:05, each with sled\'s 30 GiB.',
              () {
                expect(
                  [
                    for (final event in events)
                      [
                        event.kind,
                        event.disk?.at,
                        event.disk?.projects.single.folder,
                      ],
                  ],
                  [
                    [
                      DiskEventKind.reading,
                      DateTime.utc(2026, 11, 20, 10),
                      30 * gib,
                    ],
                    [
                      DiskEventKind.reading,
                      DateTime.utc(2026, 11, 20, 10, 5),
                      30 * gib,
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given Codex\'s account reading its week 25% used, resetting on Nov 15, with 2 resets left, the time now Nov 10, '
      'and the app watching the machine through its endpoint,',
      () {
        late List<MachineEvent> events;

        setUpAll(() async {
          final accounts = await FakeAccounts.start();
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 25,
                minutes: 10080,
                resetsAt: DateTime.utc(2026, 11, 15),
              ),
            },
            resetsLeft: 2,
          );
          final world = await MachineWorld.start(
            accounts: ProviderAccounts(codex: accounts.codex),
            now: () => DateTime.utc(2026, 11, 10, 9),
          );
          RuddrServices.machine = world.machine;
          addTearDown(() => RuddrServices.machine = null);
          events = <MachineEvent>[];
          final subscription = endpoints.machine
              .watch(sessionBuilder)
              .listen(events.add);
          addTearDown(subscription.cancel);
          await until(() => events.isNotEmpty);
        });

        test(
          'when Providers opens through its endpoint, '
          'then the watch tells Codex\'s week, 25% used, and its 2 resets left.',
          () async {
            await endpoints.machine.readProviders(sessionBuilder);
            await until(
              () => events.last.machine!.providers!.isNotEmpty,
              what: 'Codex\'s reading to be told',
            );

            expect(
              [
                events.last.machine!.remaining!.single.usedPercent,
                events.last.machine!.providers!.single.resetsLeft,
              ],
              [25.0, 2],
            );
          },
        );
      },
    );
  });
}
