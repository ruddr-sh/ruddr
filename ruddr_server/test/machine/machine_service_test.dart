import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/packed.dart';
import 'support/machine_world.dart';

/// The machine (S47; SPEC §23; machine.md, S47's answers): Windows' figures
/// from the PowerShell loop's lines, WSL's own use from /proc/meminfo, RAM
/// really used as Windows' in use less what WSL's VM holds beyond WSL's own
/// use, Claude's windows from the newest `ruddr.limits` label among its
/// terminals, Codex's from the newest rollout's `token_count`, and a window
/// past its reset at 0% until a newer reading.
void main() {
  final now = DateTime.utc(2026, 11, 10, 9);

  group(
    'Given Windows\' loop reading CPU 48.5%, 80 GiB of RAM with 27 available, WSL\'s VM holding 22 GiB and C: of 930 GiB with 124 free, '
    'and WSL using 13 GiB of its 60,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 48.5,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 124,
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
          now: () => now,
        );
      });

      group('when the app watches the machine,', () {
        late List<MachineEvent> events;

        setUpAll(() async {
          events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);
        });

        test('then it gets Windows\' CPU, RAM and C:, read now.', () {
          final machine = events.last.machine!;

          expect(
            [
              machine.at,
              machine.cpu,
              machine.ramTotal,
              machine.windowsRamUsed,
              machine.diskTotal,
              machine.diskFree,
            ],
            [now, 48.5, 80 * gib, 53 * gib, 930 * gib, 124 * gib],
          );
        });

        test(
          'then RAM really used is 44 GiB: Windows\' 53 less the 9 the VM holds beyond WSL\'s 13.',
          () {
            final machine = events.last.machine!;

            expect(
              [machine.ramUsed, machine.wslHolds, machine.wslUses],
              [44 * gib, 22 * gib, 13 * gib],
            );
          },
        );
      });
    },
  );

  group(
    'Given Windows\' loop reading 53 GiB in use, WSL\'s VM holding 10 GiB, '
    'and WSL using 13 GiB of its 60,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 20,
              ramTotal: 80,
              available: 27,
              vm: 10,
              diskTotal: 930,
              diskFree: 124,
            ),
          ],
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      test(
        'when the app watches the machine, '
        'then RAM really used is Windows\' own 53 GiB: the VM holds nothing beyond WSL\'s use.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);

          expect(events.last.machine!.ramUsed, 53 * gib);
        },
      );
    },
  );

  group('Given a machine with no PowerShell loop, and WSL using 13 GiB,', () {
    late MachineWorld world;

    setUpAll(() async {
      world = await MachineWorld.start(
        meminfo: meminfoOf(total: 60, available: 47),
      );
    });

    test(
      'when the app watches the machine, '
      'then Windows\' figures are null, and WSL\'s own use shows.',
      () async {
        final events = world.watching();
        await until(() => events.isNotEmpty);

        final machine = events.single.machine!;

        expect(
          [
            machine.at,
            machine.cpu,
            machine.ramTotal,
            machine.ramUsed,
            machine.windowsRamUsed,
            machine.wslHolds,
            machine.diskFree,
            machine.wslUses,
          ],
          [null, null, null, null, null, null, null, 13 * gib],
        );
      },
    );
  });

  group(
    'Given a machine whose server found no orca at its start, and WSL using 13 GiB,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          meminfo: meminfoOf(total: 60, available: 47),
          missing: [
            MachineGap(
              what: 'orca',
              words:
                  'Bring in lists no Orca worktrees: orca isn\'t installed. '
                  'Install it, or give its place in settings.yaml.',
            ),
          ],
        );
      });

      group(
        'when the app watches the machine through a change of WSL\'s use to 20 GiB,',
        () {
          late List<MachineEvent> events;

          setUpAll(() async {
            events = world.watching();
            await until(() => events.isNotEmpty);
            await File(
              world.meminfo,
            ).writeAsString(meminfoOf(total: 60, available: 40));
            await until(() => events.last.machine?.wslUses == 20 * gib);
          });

          test(
            'then every reading names orca missing, with what that turns off and why.',
            () {
              expect(
                [
                  for (final event in events)
                    [
                      for (final gap in event.machine!.missing!)
                        (gap.what, gap.words),
                    ],
                ],
                everyElement([
                  (
                    'orca',
                    'Bring in lists no Orca worktrees: orca isn\'t installed. '
                        'Install it, or give its place in settings.yaml.',
                  ),
                ]),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given Windows\' loop whose first run ends at once, reading nothing, started again 200 ms after it ends, '
    'its next run reading CPU 48.5%,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          windows: [
            windowsLine(
              cpu: 48.5,
              ramTotal: 80,
              available: 27,
              vm: 22,
              diskTotal: 930,
              diskFree: 124,
            ),
          ],
          firstRunEnds: true,
          restartAfter: const Duration(milliseconds: 200),
          meminfo: meminfoOf(total: 60, available: 47),
        );
      });

      test(
        'when the app watches the machine, '
        'then it is told Windows\' CPU once the loop started again.',
        () async {
          final events = world.watching();
          await until(() => events.lastOrNull?.machine?.cpu != null);

          expect(events.last.machine!.cpu, 48.5);
        },
      );
    },
  );

  group(
    'Given two Claude agents, the first whose status line labelled its week 35% used at 08:01, '
    'the second 30% at 08:00, both resetting on Nov 15,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          labelled: [
            (
              AgentKind.claude,
              {
                'at': secondsOf(DateTime.utc(2026, 11, 10, 8, 1)),
                'seven_day': {
                  'used_percentage': 35,
                  'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
                },
              },
            ),
            (
              AgentKind.claude,
              {
                'at': secondsOf(DateTime.utc(2026, 11, 10, 8)),
                'seven_day': {
                  'used_percentage': 30,
                  'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
                },
              },
            ),
          ],
          now: () => now,
        );
      });

      test(
        'when the app watches the machine, '
        'then Claude\'s week is the newest reading: 35% used, read at 08:01.',
        () async {
          final events = world.watching();
          await until(() => events.isNotEmpty);

          expect(events.last.machine!.remaining!.map(windowOf), [
            [
              AgentKind.claude,
              UsageWindowKind.week,
              null,
              35.0,
              DateTime.utc(2026, 11, 15),
              DateTime.utc(2026, 11, 10, 8, 1),
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given a Claude agent whose status line labelled its week 35% used at 08:01, '
    'and the app watching the machine,',
    () {
      late MachineWorld world;
      late String agent;
      late List<MachineEvent> events;

      setUpAll(() async {
        world = await MachineWorld.start(now: () => now);
        agent = await world.agent(AgentKind.claude, chatId: 1);
        world.limits(agent, {
          'at': secondsOf(DateTime.utc(2026, 11, 10, 8, 1)),
          'seven_day': {
            'used_percentage': 35,
            'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
          },
        });
        events = world.watching();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
        );
      });

      group(
        'when its status line labels its five hours 12% used and its week 36%, '
        'and Fable\'s own week 29%, at 08:02,',
        () {
          setUpAll(() async {
            world.limits(agent, {
              'at': secondsOf(DateTime.utc(2026, 11, 10, 8, 2)),
              'five_hour': {
                'used_percentage': 12,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 10, 11)),
              },
              'seven_day': {
                'used_percentage': 36,
                'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
              },
              'model_scoped': [
                {
                  'display_name': 'Fable',
                  'utilization': 29,
                  'resets_at': '2026-11-15T00:00:00Z',
                },
              ],
            });
            await until(
              () => events.last.machine!.remaining!.length == 3,
            );
          });

          test('then the app is told each window, read at 08:02.', () {
            expect(events.last.machine!.remaining!.map(windowOf), [
              [
                AgentKind.claude,
                UsageWindowKind.fiveHours,
                null,
                12.0,
                DateTime.utc(2026, 11, 10, 11),
                DateTime.utc(2026, 11, 10, 8, 2),
              ],
              [
                AgentKind.claude,
                UsageWindowKind.week,
                null,
                36.0,
                DateTime.utc(2026, 11, 15),
                DateTime.utc(2026, 11, 10, 8, 2),
              ],
              [
                AgentKind.claude,
                UsageWindowKind.model,
                'Fable',
                29.0,
                DateTime.utc(2026, 11, 15),
                DateTime.utc(2026, 11, 10, 8, 2),
              ],
            ]);
          });
        },
      );
    },
  );

  group(
    'Given a Claude agent whose status line labelled, at 03:00, its five hours 80% used, resetting at 08:00, '
    'and its week 35%, resetting on Nov 15, and the time now 09:00,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(now: () => now);
        final agent = await world.agent(AgentKind.claude, chatId: 1);
        world.limits(agent, {
          'at': secondsOf(DateTime.utc(2026, 11, 10, 3)),
          'five_hour': {
            'used_percentage': 80,
            'resets_at': secondsOf(DateTime.utc(2026, 11, 10, 8)),
          },
          'seven_day': {
            'used_percentage': 35,
            'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
          },
        });
      });

      test(
        'when the app watches the machine, '
        'then the five hours read 0% used with no reset, past their reset, and the week as read.',
        () async {
          final events = world.watching();
          await until(
            () => events.lastOrNull?.machine?.remaining?.length == 2,
          );

          expect(
            events.last.machine!.remaining!.map(
              (window) => [window.kind, window.usedPercent, window.resetsAt],
            ),
            [
              [UsageWindowKind.fiveHours, 0.0, null],
              [UsageWindowKind.week, 35.0, DateTime.utc(2026, 11, 15)],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Codex agent whose terminal is labelled `ruddr.limits` with its week 90% used,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          labelled: [
            (
              AgentKind.codex,
              {
                'at': secondsOf(DateTime.utc(2026, 11, 10, 8)),
                'seven_day': {
                  'used_percentage': 90,
                  'resets_at': secondsOf(DateTime.utc(2026, 11, 15)),
                },
              },
            ),
          ],
          now: () => now,
        );
      });

      test(
        'when the app watches the machine, '
        'then it gets no window: Claude\'s label counts on Claude\'s terminals alone.',
        () async {
          final events = world.watching();
          await until(() => events.isNotEmpty);

          expect(events.last.machine!.remaining, isEmpty);
        },
      );
    },
  );

  group(
    'Given Codex\'s rollouts: one of Nov 9, last written at 08:30, whose newest token_count reads its week 20% used, '
    'and one of Nov 8, still written at 08:50, whose token_count read 25% then 27% at 08:49, followed by one with no windows, a minute after both,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        var clock = now;
        world = await MachineWorld.start(now: () => clock);
        final resets = DateTime.utc(2026, 11, 15, 2);
        await world.rollout(
          '2026/11/09',
          'rollout-2026-11-09T08-00-00-new.jsonl',
          [
            tokenCount(
              DateTime.utc(2026, 11, 10, 8, 30),
              used: 20,
              resetsAt: resets,
            ),
          ],
          modified: DateTime.utc(2026, 11, 10, 8, 30),
        );
        await world.rollout(
          '2026/11/08',
          'rollout-2026-11-08T21-00-00-old.jsonl',
          [
            tokenCount(
              DateTime.utc(2026, 11, 10, 8, 40),
              used: 25,
              resetsAt: resets,
            ),
            tokenCount(
              DateTime.utc(2026, 11, 10, 8, 49),
              used: 27,
              resetsAt: resets,
            ),
            {
              'timestamp': '2026-11-10T08:50:00.000Z',
              'type': 'event_msg',
              'payload': {'type': 'token_count', 'rate_limits': null},
            },
          ],
          modified: DateTime.utc(2026, 11, 10, 8, 50),
        );
        clock = now.add(const Duration(minutes: 1));
      });

      test(
        'when the app watches the machine, '
        'then Codex\'s week is the newest written rollout\'s last reading: 27% used, read at 08:49.',
        () async {
          final events = world.watching();
          // It may have listed them between the two writes, a minute ago.
          await until(
            () =>
                events
                    .lastOrNull
                    ?.machine
                    ?.remaining
                    ?.firstOrNull
                    ?.usedPercent ==
                27,
          );

          expect(events.last.machine!.remaining!.map(windowOf), [
            [
              AgentKind.codex,
              UsageWindowKind.week,
              null,
              27.0,
              DateTime.utc(2026, 11, 15, 2),
              DateTime.utc(2026, 11, 10, 8, 49),
            ],
          ]);
        },
      );
    },
  );

  group(
    'Given Codex\'s one rollout, whose token_count read its week 27% used at 08:49, packed away,',
    () {
      final readAt = DateTime.utc(2026, 11, 10, 8, 49);
      late MachineWorld world;
      late CountedReads reads;

      setUp(() async {
        reads = CountedReads(only: (path) => path.endsWith('.zst'));
        world = await reads.run(() => MachineWorld.start(now: () => now));
        await world.rollout(
          '2026/11/02',
          'rollout-2026-11-02T08-00-00-packed.jsonl',
          [
            tokenCount(
              readAt,
              used: 27,
              resetsAt: DateTime.utc(2026, 11, 15, 2),
            ),
          ],
          modified: readAt,
        );
        await packsAway(
          '${world.codexSessions}/2026/11/02/'
          'rollout-2026-11-02T08-00-00-packed.jsonl',
        );
      });

      group('when the app watches the machine,', () {
        late List<UsageWindow> told;

        setUp(() async {
          final events = reads.run(world.watching);
          List<UsageWindow>? remaining() =>
              events.lastOrNull?.machine?.remaining;
          await until(
            () => remaining()?.isNotEmpty ?? false,
            what: 'Codex\'s windows',
          );
          told = remaining()!;
        });

        test('then Codex\'s week is 27% used, read at 08:49.', () {
          expect(
            [for (final window in told) (window.usedPercent, window.readAt)],
            [(27.0, readAt)],
          );
        });

        test('then the server\'s loop reads none of it.', () {
          expect(reads.ranges, isEmpty);
        });
      });
    },
  );

  group(
    'Given the app\'s Codex agent resuming a session of Oct 20, its rollout written at 08:59 reading its week 31% used, '
    'and seven newer day folders, Nov 3 to 9, whose rollouts read 20% at 08:30,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(now: () => now);
        for (var day = 3; day <= 9; day++) {
          await world.rollout(
            '2026/11/0$day',
            'rollout-2026-11-0${day}T08-00-00-$day.jsonl',
            [
              tokenCount(
                DateTime.utc(2026, 11, 10, 8, 30),
                used: 20,
                resetsAt: DateTime.utc(2026, 11, 15, 2),
              ),
            ],
            modified: DateTime.utc(2026, 11, 10, 8, 30),
          );
        }
        await world.rollout(
          '2026/10/20',
          'rollout-2026-10-20T10-00-00-resumed.jsonl',
          [
            tokenCount(
              DateTime.utc(2026, 11, 10, 8, 59),
              used: 31,
              resetsAt: DateTime.utc(2026, 11, 15, 2),
            ),
          ],
          modified: DateTime.utc(2026, 11, 10, 8, 59),
        );
        final agent = await world.agent(AgentKind.codex, chatId: 1);
        final transcript =
            '${world.codexSessions}/2026/10/20/'
            'rollout-2026-10-20T10-00-00-resumed.jsonl';
        world.terminals.label(agent, {'ruddr.transcript': transcript});
        await hcHolds(
          world.gateway,
          address: agent,
          shows: (terminal) =>
              terminal.labels['ruddr.transcript'] == transcript,
        );
      });

      test(
        'when the app watches the machine, '
        'then Codex\'s week is its agent\'s reading: 31% used, read at 08:59.',
        () async {
          final events = world.watching();
          await until(
            () =>
                events
                    .lastOrNull
                    ?.machine
                    ?.remaining
                    ?.firstOrNull
                    ?.usedPercent ==
                31,
          );

          expect(
            events.last.machine!.remaining!.map(
              (window) => [window.vendor, window.usedPercent, window.readAt],
            ),
            [
              [AgentKind.codex, 31.0, DateTime.utc(2026, 11, 10, 8, 59)],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s rollout of Nov 9 reading its week 20% used at 08:30, '
    'and the app watching the machine,',
    () {
      late DateTime clock;
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        clock = now;
        world = await MachineWorld.start(now: () => clock);
        await world.rollout(
          '2026/11/09',
          'rollout-2026-11-09T08-00-00-a.jsonl',
          [
            tokenCount(
              DateTime.utc(2026, 11, 10, 8, 30),
              used: 20,
              resetsAt: DateTime.utc(2026, 11, 15, 2),
            ),
          ],
          modified: DateTime.utc(2026, 11, 10, 8, 30),
        );
        events = world.watching();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
        );
      });

      group(
        'when a session of Nov 10, no agent\'s of the app\'s, writes a token_count reading 22% at 08:55, and a minute passes (S868),',
        () {
          setUpAll(() async {
            await world.rollout(
              '2026/11/10',
              'rollout-2026-11-10T08-54-00-b.jsonl',
              [
                tokenCount(
                  DateTime.utc(2026, 11, 10, 8, 55),
                  used: 22,
                  resetsAt: DateTime.utc(2026, 11, 15, 2),
                ),
              ],
              modified: DateTime.utc(2026, 11, 10, 8, 55),
            );
            clock = clock.add(const Duration(minutes: 1));
            await until(
              () => events.last.machine!.remaining!.single.usedPercent == 22,
            );
          });

          test('then the app is told Codex\'s week at 22%, read at 08:55.', () {
            expect(
              events.last.machine!.remaining!.map(
                (window) => [window.usedPercent, window.readAt],
              ),
              [
                [22.0, DateTime.utc(2026, 11, 10, 8, 55)],
              ],
            );
          });
        },
      );
    },
  );

  group(
    'Given Codex\'s rollout of Nov 10 reading its week 20% used at 23:50, your PC\'s time, '
    'and the app watching a Linux machine of 8 GiB, read at 23:59:50 and then only when the test reads it,',
    () {
      late DateTime clock;
      late MachineWorld world;
      late List<MachineEvent> events;

      /// Codex's reading at [at] of its week [used].
      Map<String, Object?> reading(DateTime at, {required double used}) =>
          tokenCount(
            at.toUtc(),
            used: used,
            resetsAt: DateTime.utc(2026, 11, 15, 2),
          );

      /// An agent of the app's, started on the session of [day] whose rollout
      /// is [name].
      Future<void> startsOn(String day, String name) async {
        final agent = await world.agent(AgentKind.codex, chatId: 1);
        final transcript = '${world.codexSessions}/$day/$name';
        world.terminals.label(agent, {'ruddr.transcript': transcript});
        await hcHolds(
          world.gateway,
          address: agent,
          shows: (terminal) =>
              terminal.labels['ruddr.transcript'] == transcript,
        );
      }

      setUp(() async {
        clock = DateTime(2026, 11, 10, 23, 59, 50);
        world = await MachineWorld.start(
          now: () => clock,
          vm: null,
          meminfo: meminfoOf(total: 8, available: 4),
          turnsDriven: true,
        );
        final before = DateTime(2026, 11, 10, 23, 50);
        await world.rollout(
          '2026/11/10',
          'rollout-2026-11-10T08-00-00-a.jsonl',
          [reading(before, used: 20)],
          modified: before,
        );
        events = world.watching();
        world.turn();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
          what: 'Codex\'s week',
        );
      });

      test(
        'when the day turns, a session of Nov 11, no agent\'s of the app\'s, writes a token_count reading 22% at 00:00:05, and the machine is read at 00:00:10, '
        'then the app is told Codex\'s week at 22% (S868).',
        () async {
          final after = DateTime(2026, 11, 11, 0, 0, 5);
          await world.rollout(
            '2026/11/11',
            'rollout-2026-11-11T00-00-01-b.jsonl',
            [reading(after, used: 22)],
            modified: after,
          );
          clock = DateTime(2026, 11, 11, 0, 0, 10);
          world.turn();
          await until(
            () => events.last.machine?.at == clock.toUtc(),
            what: 'the reading of 00:00:10',
          );

          expect(events.last.machine!.remaining!.single.usedPercent, 22);
        },
      );

      test(
        'when an agent of the app\'s starts on a session of Oct 20, its rollout reading 24% at 23:59:52, and the machine is read at 23:59:55, '
        'then the app is told Codex\'s week at 24% (S868).',
        () async {
          const day = '2026/10/20';
          const name = 'rollout-2026-10-20T10-00-00-resumed.jsonl';
          final after = DateTime(2026, 11, 10, 23, 59, 52);
          await world.rollout(
            day,
            name,
            [reading(after, used: 24)],
            modified: after,
          );
          await startsOn(day, name);
          clock = DateTime(2026, 11, 10, 23, 59, 55);
          world.turn();
          await until(
            () => events.last.machine?.at == clock.toUtc(),
            what: 'the reading of 23:59:55',
          );

          expect(events.last.machine!.remaining!.single.usedPercent, 24);
        },
      );

      test(
        'when an agent of the app\'s starts on a session of Oct 20, its rollout reading 24% at 23:59:52, a new session of your own terminal\'s reads 26% at 23:59:53, and the machine is read at 23:59:55, '
        'then the app is told Codex\'s week at 26%, as the start has its sessions listed again (S868).',
        () async {
          const day = '2026/10/20';
          const name = 'rollout-2026-10-20T10-00-00-resumed.jsonl';
          final after = DateTime(2026, 11, 10, 23, 59, 52);
          final last = DateTime(2026, 11, 10, 23, 59, 53);
          await world.rollout(
            day,
            name,
            [reading(after, used: 24)],
            modified: after,
          );
          await startsOn(day, name);
          await world.rollout(
            '2026/11/10',
            'rollout-2026-11-10T23-59-50-terminal.jsonl',
            [reading(last, used: 26)],
            modified: last,
          );
          clock = DateTime(2026, 11, 10, 23, 59, 55);
          world.turn();
          await until(
            () => events.last.machine?.at == clock.toUtc(),
            what: 'the reading of 23:59:55',
          );

          expect(events.last.machine!.remaining!.single.usedPercent, 26);
        },
      );
    },
  );

  group(
    'Given Codex\'s rollout of Nov 10, its session\'s instructions first, then a reading of its week 20% used at 08:30, '
    'and the app watching the machine, read once the rollout was written and only when the test reads it, the rollout\'s reads counted,',
    () {
      const day = '2026/11/10';
      const name = 'rollout-2026-11-10T08-00-00-a.jsonl';
      late MachineWorld world;
      late List<MachineEvent> events;
      late CountedReads reads;
      late int readTo;

      setUpAll(() async {
        reads = CountedReads(only: (path) => path.endsWith('/$name'));
        world = await reads.run(
          () => MachineWorld.start(now: () => now, turnsDriven: true),
        );
        await world.rollout(day, name, [
          {
            'timestamp': '2026-11-10T08:00:00Z',
            'type': 'session_meta',
            'payload': {'instructions': 'Keep each answer short.\n' * 1000},
          },
          tokenCount(
            DateTime.utc(2026, 11, 10, 8, 30),
            used: 20,
            resetsAt: DateTime.utc(2026, 11, 15, 2),
          ),
        ], modified: DateTime.utc(2026, 11, 10, 8, 30));
        readTo = await File('${world.codexSessions}/$day/$name').length();
        events = world.watching();
        world.turn();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
        );
      });

      group(
        'when the rollout goes on with a token_count reading 25% at 08:50, and the machine is read,',
        () {
          setUpAll(() async {
            reads.ranges.clear();
            await world.rolloutGoesOn(
              day,
              name,
              '${jsonEncode(tokenCount(DateTime.utc(2026, 11, 10, 8, 50), used: 25, resetsAt: DateTime.utc(2026, 11, 15, 2)))}\n',
              modified: DateTime.utc(2026, 11, 10, 8, 50),
            );
            world.turn();
            await until(
              () => events.last.machine!.remaining!.single.usedPercent == 25,
            );
          });

          test('then the app is told Codex\'s week at 25%, read at 08:50.', () {
            expect(
              events.last.machine!.remaining!.map(
                (window) => [window.usedPercent, window.readAt],
              ),
              [
                [25.0, DateTime.utc(2026, 11, 10, 8, 50)],
              ],
            );
          });

          test(
            'then the rollout is read on from where it was read, some of it read, but less than it held before.',
            () {
              expect(reads.bytes, allOf(greaterThan(0), lessThan(readTo)));
            },
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s rollout of Nov 10 reading its week 20% used at 08:30, '
    'and the app watching a Linux machine of 8 GiB at 09:00, read once the rollout was written and only when the test reads it,',
    () {
      const day = '2026/11/10';
      const name = 'rollout-2026-11-10T08-00-00-a.jsonl';
      late DateTime clock;
      late MachineWorld world;
      late List<MachineEvent> events;

      setUp(() async {
        clock = DateTime.utc(2026, 11, 10, 9);
        world = await MachineWorld.start(
          now: () => clock,
          vm: null,
          meminfo: meminfoOf(total: 8, available: 4),
          turnsDriven: true,
        );
        await world.rollout(day, name, [
          tokenCount(
            DateTime.utc(2026, 11, 10, 8, 30),
            used: 20,
            resetsAt: DateTime.utc(2026, 11, 15, 2),
          ),
        ], modified: DateTime.utc(2026, 11, 10, 8, 30));
        events = world.watching();
        world.turn();
        await until(
          () => events.lastOrNull?.machine?.remaining?.isNotEmpty ?? false,
        );
      });

      test(
        'when another rollout as long, reading 25% at 08:50, is put in its place, and the machine is read at 09:01, '
        'then the app is told Codex\'s week at 25%.',
        () async {
          await world.rolloutReplaced(day, name, [
            tokenCount(
              DateTime.utc(2026, 11, 10, 8, 50),
              used: 25,
              resetsAt: DateTime.utc(2026, 11, 15, 2),
            ),
          ], modified: DateTime.utc(2026, 11, 10, 8, 50));
          clock = DateTime.utc(2026, 11, 10, 9, 1);
          world.turn();
          await until(() => events.last.machine?.at == clock);

          expect(events.last.machine!.remaining!.single.usedPercent, 25);
        },
      );

      test(
        'when the rollout goes on with a tool\'s 300 KiB result, then a reading of 25% at 08:50, '
        'and the machine is read at 09:01, '
        'then the app is told Codex\'s week at 25%.',
        () async {
          await world.rolloutGoesOn(
            day,
            name,
            '${jsonEncode({
              'type': 'response_item',
              'payload': {'type': 'function_call_output', 'call_id': 'read', 'output': 'x' * (300 * 1024)},
            })}\n'
            '${jsonEncode(tokenCount(DateTime.utc(2026, 11, 10, 8, 50), used: 25, resetsAt: DateTime.utc(2026, 11, 15, 2)))}\n',
            modified: DateTime.utc(2026, 11, 10, 8, 50),
          );
          clock = DateTime.utc(2026, 11, 10, 9, 1);
          world.turn();
          await until(() => events.last.machine?.at == clock);

          expect(events.last.machine!.remaining!.single.usedPercent, 25);
        },
      );

      test(
        'when the rollout goes on with a reading of 25% at 08:50 and more than 4 MiB of a line still being written after it, in one write, '
        'and the machine is read at 09:01, '
        'then the app is told Codex\'s week at 20% still: a line still being written past 4 MiB leaves the reading last read.',
        () async {
          await world.rolloutGoesOn(
            day,
            name,
            '${jsonEncode(tokenCount(DateTime.utc(2026, 11, 10, 8, 50), used: 25, resetsAt: DateTime.utc(2026, 11, 15, 2)))}\n'
            '{"type":"event_msg","text":"${'x' * (4 * mib + 1)}',
            modified: DateTime.utc(2026, 11, 10, 8, 50),
          );
          clock = DateTime.utc(2026, 11, 10, 9, 1);
          world.turn();
          await until(() => events.last.machine?.at == clock);

          expect(events.last.machine!.remaining!.single.usedPercent, 20);
        },
      );

      group(
        'and the rollout gone on with a reading of 25% at 08:50, which the machine read at 09:01,',
        () {
          setUp(() async {
            await world.rolloutGoesOn(
              day,
              name,
              '${jsonEncode(tokenCount(DateTime.utc(2026, 11, 10, 8, 50), used: 25, resetsAt: DateTime.utc(2026, 11, 15, 2)))}\n',
              modified: DateTime.utc(2026, 11, 10, 8, 50),
            );
            clock = DateTime.utc(2026, 11, 10, 9, 1);
            world.turn();
            await until(
              () =>
                  events.last.machine?.at == clock &&
                  events.last.machine!.remaining!.single.usedPercent == 25,
            );
          });

          test(
            'when the rollout goes on with more than 4 MiB of a line still being written, '
            'and the machine is read at 09:02, '
            'then the app is told Codex\'s week at 25% still: a line still being written past 4 MiB leaves the reading last read.',
            () async {
              await world.rolloutGoesOn(
                day,
                name,
                '{"type":"event_msg","text":"${'x' * (4 * mib + 1)}',
                modified: DateTime.utc(2026, 11, 10, 8, 51),
              );
              clock = DateTime.utc(2026, 11, 10, 9, 2);
              world.turn();
              await until(() => events.last.machine?.at == clock);

              expect(events.last.machine!.remaining!.single.usedPercent, 25);
            },
          );
        },
      );
    },
  );

  test(
    'Given the loop\'s counters made in Windows\' PowerShell, '
    'when its CPU counter is read and named, '
    'then it is Processor Information\'s "% Processor Time" for "_Total", busy time as Process Explorer shows it.',
    () async {
      final named = await powershellWrites(
        MachineService.counters +
            r'''
$null = $cpu.NextValue()
$out.Write($cpu.CategoryName + '/' + $cpu.CounterName + '/' + $cpu.InstanceName)
''',
      );

      expect(named, 'Processor Information/% Processor Time/_Total');
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );
}
