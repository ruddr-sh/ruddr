import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' show Client;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/disk_service.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show TokenCheck;
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/disk_folders.dart' show machineWith;
import 'support/given_accounts.dart';
import '../chats/support/fake_clock.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';
import '../support/sessions.dart';

/// The app's `machine.watch` (S47; SPEC §23): the machine's stream, as the
/// server's service gives it; `machine.watchDisk` and `measureDisk`
/// (S144), where the disk goes; and `machine.startLoop` (S270), the
/// machine bar's start of Windows' loop once it stopped.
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
              .watch(asOwner(sessionBuilder))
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
      'Given Claude\'s subscriptions with Main alone, and a Claude that can\'t be reached to check a token,',
      () {
        final added = DateTime.utc(2026, 12, 25, 18);

        setUp(() async {
          RuddrServices.subscriptions = await keptSubscriptions(
            sessionBuilder,
            check: (_) async => const TokenCheck.untold(),
            now: () => added,
          );
          addTearDown(() => RuddrServices.subscriptions = null);
        });

        test(
          'when the app adds Second on Max, '
          'then it\'s told what was kept, unconfirmed since then, with no token (S779).',
          () async {
            final kept = await endpoints.machine.keepSubscription(
              asOwner(sessionBuilder),
              'Second',
              'a-made-up-token',
              plan: SubscriptionPlan.max,
            );

            expect(
              [
                (kept.name, kept.plan, kept.unconfirmedSince),
                kept.id,
                jsonEncode(kept.toJson()).contains('a-made-up-token'),
              ],
              [
                ('Second', SubscriptionPlan.max, added),
                RuddrServices.subscriptions.all.single.id,
                false,
              ],
            );
          },
        );

        test(
          'when the app adds Second, and Claude never answers, '
          'then the call is answered while the app still listens for it (S779).',
          () async {
            final app = Client('http://localhost:1/');
            addTearDown(app.close);
            final clock = FakeClock(added);
            final claude = HeldClaude();
            RuddrServices.subscriptions = await keptSubscriptions(
              sessionBuilder,
              check: claude.check,
              now: clock.now,
              timer: clock.timer,
            );
            final adding = endpoints.machine.keepSubscription(
              asOwner(sessionBuilder),
              'Second',
              'a-made-up-token',
              plan: SubscriptionPlan.max,
            );
            await claude.untilAsked();
            // The last second the app's call still listens.
            clock.moveTo(
              added
                  .add(app.connectionTimeout)
                  .subtract(const Duration(seconds: 1)),
            );
            final kept = await untilDone(adding, 'the call\'s answer');

            expect(kept.name, 'Second');
          },
        );

        test(
          'when the last release\'s app adds Second by the call it has, '
          'then Second is kept all the same.',
          () async {
            await endpoints.machine.addSubscription(
              asOwner(sessionBuilder),
              'Second',
              'a-made-up-token',
              plan: SubscriptionPlan.max,
            );

            expect(
              [for (final row in RuddrServices.subscriptions.all) row.name],
              ['Second'],
            );
          },
        );
      },
    );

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
                  .watchDisk(asOwner(sessionBuilder))
                  .listen(events.add);
              addTearDown(subscription.cancel);
              await until(() => events.isNotEmpty);
              now = DateTime.utc(2026, 11, 20, 10, 5);
              await endpoints.machine.measureDisk(asOwner(sessionBuilder));
              await until(() => events.length == 3);
            });

            test(
              'then it gets the reading of 10:00, then it again with a measure under way (S363), then the one of 10:05 with none, each with sled\'s 30 GiB.',
              () {
                expect(
                  [
                    for (final event in events)
                      [
                        event.kind,
                        event.disk?.at,
                        event.disk?.projects.single.folder,
                        event.measuring,
                      ],
                  ],
                  [
                    [
                      DiskEventKind.reading,
                      DateTime.utc(2026, 11, 20, 10),
                      30 * gib,
                      false,
                    ],
                    [
                      DiskEventKind.reading,
                      DateTime.utc(2026, 11, 20, 10),
                      30 * gib,
                      true,
                    ],
                    [
                      DiskEventKind.reading,
                      DateTime.utc(2026, 11, 20, 10, 5),
                      30 * gib,
                      false,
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
          final world = await MachineWorld.start(
            accounts: GivenAccounts(
              codex: [
                weekWindow(used: 25, resetsAt: DateTime.utc(2026, 11, 15)),
              ],
              codexResets: 2,
            ),
            now: () => DateTime.utc(2026, 11, 10, 9),
          );
          RuddrServices.machine = world.machine;
          addTearDown(() => RuddrServices.machine = null);
          events = <MachineEvent>[];
          final subscription = endpoints.machine
              .watch(asOwner(sessionBuilder))
              .listen(events.add);
          addTearDown(subscription.cancel);
          await until(() => events.isNotEmpty);
        });

        test(
          'when Providers opens through its endpoint, '
          'then the watch tells Codex\'s week, 25% used, and its 2 resets left.',
          () async {
            await endpoints.machine.readProviders(asOwner(sessionBuilder));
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

    group(
      'Given Windows\' loop stopped after three runs in a row that failed, "Os contadores do Windows não respondem.", its next run reading CPU 48.5%, its restarts held,',
      () {
        late MachineWorld world;
        late List<MachineEvent> events;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp(
            'machine-loop.',
          );
          addTearDown(() => scratch.delete(recursive: true));
          await File('${scratch.path}/line').writeAsString(
            '${jsonEncode(windowsLine(cpu: 48.5, ramTotal: 80, available: 27, vm: 22, diskTotal: 930, diskFree: 124))}\n',
          );
          world = await MachineWorld.start(
            loop: WindowsLoop([
              '/bin/sh',
              '-c',
              r'''echo run >> "$0/runs"
if [ "$(wc -l < "$0/runs")" -gt 3 ]; then cat "$0/line"; exec sleep 3600; fi
echo 'Os contadores do Windows não respondem.' >&2
exit 1''',
              scratch.path,
            ]),
            restartsDriven: true,
            meminfo: meminfoOf(total: 60, available: 47),
          );
          RuddrServices.machine = world.machine;
          addTearDown(() => RuddrServices.machine = null);
          events = world.watching();
          await world.failUntilStopped();
        });

        group(
          'when the machine bar\'s start asks for it through its endpoint,',
          () {
            setUpAll(() async {
              await endpoints.machine.startLoop(asOwner(sessionBuilder));
              await until(
                () => events.lastOrNull?.machine?.cpu != null,
                what: 'the loop\'s line',
              );
            });

            test('then it is told Windows\' CPU again.', () {
              expect(events.last.machine!.cpu, 48.5);
            });

            test('then the machine no longer says it stopped.', () {
              expect(events.last.machine!.windowsStopped, isNull);
            });
          },
        );
      },
    );
  });
}
