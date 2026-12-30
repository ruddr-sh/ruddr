import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show machineOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

/// A GB, as Windows counts them.
const gb = 1 << 30;

/// A reading as the server sends it: the whole machine, at each change.
wire.MachineEvent reading(wire.Machine machine) =>
    wire.MachineEvent(kind: wire.MachineEventKind.reading, machine: machine);

void main() {
  group("Given the machine's stream,", () {
    late FakeApi api;
    late Heard<Machine> machines;

    setUp(() {
      api = FakeApi();
      machines = Heard(backendOver(api).watchMachine());
    });

    test(
      "when a reading comes with Windows' figures and WSL's, "
      'then the machine has its CPU, its RAM and what of it is really used, what WSL holds, and C: as read.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              cpu: 48.2,
              ramTotal: 80 * gb,
              ramUsed: 44 * gb,
              windowsRamUsed: 53 * gb,
              wslHolds: 22 * gb,
              wslUses: 13 * gb,
              diskTotal: 930 * gb,
              diskFree: 124 * gb,
              remaining: [],
            ),
          ),
        );
        final machine = machines.said.single;

        expect(machine.cpu, 48.2);
        expect((machine.ramTotal, machine.ramUsed), (80 * gb, 44 * gb));
        expect(machine.wslHolds, 22 * gb);
        expect((machine.diskTotal, machine.diskFree), (930 * gb, 124 * gb));
      },
    );

    test("when a reading comes with WSL's disk image's size on C:, "
        'then the machine has what the image holds of C:, as read.', () async {
      await api.tellMachine(reading(wire.Machine(wslDiskHolds: 486 * gb)));

      expect(machines.said.single.wslDiskHolds, 486 * gb);
    });

    test(
      "when a reading comes with WSL's disk on L: and Windows on C:, "
      "then the machine has L: as its own disk, and C: as Windows' (S920).",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              diskName: 'L:',
              diskTotal: 2000 * gb,
              diskFree: 1504 * gb,
              windowsDrive: wire.MachineDrive(
                name: 'C:',
                total: 1000 * gb,
                free: 602 * gb,
              ),
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          (machine.diskName, machine.diskTotal, machine.diskFree),
          ('L:', 2000 * gb, 1504 * gb),
        );
        expect(
          machine.windowsDrive,
          const MachineDrive(name: 'C:', total: 1000 * gb, free: 602 * gb),
        );
      },
    );

    test(
      "when a reading comes with L: that can't be read, and Windows on C:, "
      'then the machine names L: as the disk it could not read, with no figure of it (S920).',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              diskUnread: 'L:',
              windowsDrive: wire.MachineDrive(
                name: 'C:',
                total: 1000 * gb,
                free: 602 * gb,
              ),
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          (machine.diskUnread, machine.diskName, machine.diskTotal),
          ('L:', null, null),
        );
      },
    );

    test("when a reading comes with a Mac's disk, Macintosh HD, "
        'then the machine names its disk Macintosh HD.', () async {
      await api.tellMachine(
        reading(
          wire.Machine(
            diskTotal: 1000 * gb,
            diskFree: 430 * gb,
            diskName: 'Macintosh HD',
            os: 'macOS 27',
          ),
        ),
      );

      expect(machines.said.single.diskName, 'Macintosh HD');
    });

    test('when a reading comes before Windows has any figure, '
        'then none of its figures is there, rather than 0.', () async {
      await api.tellMachine(reading(wire.Machine(remaining: [])));
      final machine = machines.said.single;

      expect([
        machine.cpu,
        machine.ramTotal,
        machine.ramUsed,
        machine.wslHolds,
        machine.diskTotal,
        machine.diskFree,
        machine.wslDiskHolds,
      ], everyElement(isNull));
    });

    test(
      "when a reading comes with Claude's five hours, its week and Fable's, and Codex's week, "
      'then the machine has each window with its vendor, its kind, its name, its share used and its reset.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              remaining: [
                wire.UsageWindow(
                  vendor: wire.AgentKind.claude,
                  kind: wire.UsageWindowKind.fiveHours,
                  usedPercent: 34,
                  resetsAt: DateTime.utc(2026, 11, 6, 16, 41),
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.claude,
                  kind: wire.UsageWindowKind.week,
                  usedPercent: 61,
                  resetsAt: DateTime.utc(2026, 11, 9, 8, 31),
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.claude,
                  kind: wire.UsageWindowKind.model,
                  name: 'Fable',
                  usedPercent: 29,
                  resetsAt: DateTime.utc(2026, 11, 9, 8, 31),
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.codex,
                  kind: wire.UsageWindowKind.week,
                  usedPercent: 72,
                  resetsAt: DateTime.utc(2026, 11, 9, 6, 31),
                ),
              ],
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          [
            for (final window in machine.remaining)
              (
                window.vendor,
                window.kind,
                window.name,
                window.usedPercent,
                window.resetsAt,
              ),
          ],
          [
            (
              AgentKind.claude,
              UsageWindowKind.fiveHours,
              null,
              34,
              DateTime.utc(2026, 11, 6, 16, 41),
            ),
            (
              AgentKind.claude,
              UsageWindowKind.week,
              null,
              61,
              DateTime.utc(2026, 11, 9, 8, 31),
            ),
            (
              AgentKind.claude,
              UsageWindowKind.model,
              'Fable',
              29,
              DateTime.utc(2026, 11, 9, 8, 31),
            ),
            (
              AgentKind.codex,
              UsageWindowKind.week,
              null,
              72,
              DateTime.utc(2026, 11, 9, 6, 31),
            ),
          ],
        );
      },
    );

    test(
      "when a reading comes with Claude's Main and Second, its tokens, and Grok's Main and Spare, its login files, "
      'then the machine has all four, each named by its own agent, and Spare read apart from its agent\'s account (S383).',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.claude,
                  subscriptions: [
                    wire.ProviderSubscription(name: 'Main'),
                    wire.ProviderSubscription(id: 1, name: 'Second'),
                  ],
                ),
                wire.ProviderReading(
                  vendor: wire.AgentKind.grok,
                  loginSubscriptions: [
                    wire.ProviderSubscription(name: 'Main'),
                    wire.ProviderSubscription(id: 2, name: 'Spare'),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions)
              (each.vendor, each.name, each.readApart),
          ],
          [
            (AgentKind.claude, 'Main', false),
            (AgentKind.claude, 'Second', false),
            (const AgentKind('grok'), 'Main', false),
            (const AgentKind('grok'), 'Spare', true),
          ],
        );
      },
    );

    test(
      "when a reading comes with Claude's Main, out of its week until Mon 09:00, and Second, a token with its week 19% used and 8 chats on it, "
      'then the machine has both in order, Main the stored login, each with its windows, its chats, its token\'s end and when it is out until.',
      () async {
        final mainBack = DateTime.utc(2026, 11, 9, 9);
        final readAt = DateTime.utc(2026, 11, 6, 14, 28);
        final tokenEnds = DateTime.utc(2027, 11, 5, 10);
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.claude,
                  subscriptions: [
                    wire.ProviderSubscription(
                      name: 'Main',
                      windows: [
                        wire.UsageWindow(
                          vendor: wire.AgentKind.claude,
                          kind: wire.UsageWindowKind.week,
                          usedPercent: 100,
                        ),
                      ],
                      chats: 0,
                      outUntil: mainBack,
                    ),
                    wire.ProviderSubscription(
                      id: 1,
                      name: 'Second',
                      windows: [
                        wire.UsageWindow(
                          vendor: wire.AgentKind.claude,
                          kind: wire.UsageWindowKind.week,
                          usedPercent: 19,
                        ),
                      ],
                      readAt: readAt,
                      chats: 8,
                      tokenEndsAt: tokenEnds,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions)
              (
                each.name,
                each.login,
                each.windows.single.usedPercent,
                each.readAt,
                each.chats,
                each.tokenEnds,
                each.outUntil,
              ),
          ],
          [
            ('Main', true, 100, null, 0, null, mainBack),
            ('Second', false, 19, readAt, 8, tokenEnds, null),
          ],
        );
      },
    );

    test(
      "when a reading comes with Claude's Second, whose last look brought figures at 14:30, and Spare, whose last look brought none at 14:29, "
      'then the machine has when each look ended, as what it brought (L660).',
      () async {
        final brought = DateTime.utc(2026, 11, 6, 14, 30);
        final bare = DateTime.utc(2026, 11, 6, 14, 29);
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.claude,
                  subscriptions: [
                    wire.ProviderSubscription(
                      id: 1,
                      name: 'Second',
                      broughtAt: brought,
                    ),
                    wire.ProviderSubscription(
                      id: 2,
                      name: 'Spare',
                      lookedAt: bare,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions)
              (each.name, each.broughtAt, each.lookedAt),
          ],
          [('Second', brought, null), ('Spare', null, bare)],
        );
      },
    );

    test(
      "when a reading comes with Claude's Main, out of its week until Mon 09:00, and Second, out of its five hours until 13:00 with its week's room, "
      'then the machine has Main out of its week until Mon 09:00, and Second out until 13:00 with its week left.',
      () async {
        final mainBack = DateTime.utc(2026, 11, 9, 9);
        final secondBack = DateTime.utc(2026, 11, 6, 13);
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.claude,
                  subscriptions: [
                    wire.ProviderSubscription(
                      name: 'Main',
                      outUntil: mainBack,
                      weekOutUntil: mainBack,
                    ),
                    wire.ProviderSubscription(
                      id: 1,
                      name: 'Second',
                      outUntil: secondBack,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions)
              (each.name, each.outUntil, each.weekOutUntil),
          ],
          [('Main', mainBack, mainBack), ('Second', secondBack, null)],
        );
      },
    );

    test(
      "when a reading comes as the server's JSON with Grok's Second out of its month until Mon 09:00, Third out of its week until Sun 02:31, and Fourth out of a window this app doesn't know until Tue 10:00, "
      'then the machine has Second out of its month, and Third and Fourth out of their week (S421).',
      () async {
        final secondBack = DateTime.utc(2026, 11, 9, 9);
        final thirdBack = DateTime.utc(2026, 11, 8, 2, 31);
        final fourthBack = DateTime.utc(2026, 11, 10, 10);
        await api.tellMachine(
          wire.MachineEvent.fromJson({
            'kind': 'reading',
            'machine': {
              'providers': [
                {
                  'vendor': 'grok',
                  'loginSubscriptions': [
                    {'name': 'Main'},
                    {
                      'id': 2,
                      'name': 'Second',
                      'outUntil': secondBack.toIso8601String(),
                      'weekOutUntil': secondBack.toIso8601String(),
                      'weekOutWindow': 'month',
                    },
                    {
                      'id': 3,
                      'name': 'Third',
                      'outUntil': thirdBack.toIso8601String(),
                      'weekOutUntil': thirdBack.toIso8601String(),
                      'weekOutWindow': 'week',
                    },
                    {
                      'id': 4,
                      'name': 'Fourth',
                      'outUntil': fourthBack.toIso8601String(),
                      'weekOutUntil': fourthBack.toIso8601String(),
                      'weekOutWindow': 'fortnight',
                    },
                  ],
                },
              ],
            },
          }),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions.skip(1))
              (each.name, each.weekOutUntil, each.weekOutWindow),
          ],
          [
            ('Second', secondBack, RoomWindow.month),
            ('Third', thirdBack, RoomWindow.week),
            ('Fourth', fourthBack, RoomWindow.week),
          ],
        );
      },
    );

    test(
      "when a reading comes as the JSON of a server before S421 with Claude's Second out of its week until Mon 09:00, naming no window, "
      'then the machine has Second out of its week.',
      () async {
        final secondBack = DateTime.utc(2026, 11, 9, 9);
        await api.tellMachine(
          wire.MachineEvent.fromJson({
            'kind': 'reading',
            'machine': {
              'providers': [
                {
                  'vendor': 'claude',
                  'subscriptions': [
                    {'name': 'Main'},
                    {
                      'id': 1,
                      'name': 'Second',
                      'outUntil': secondBack.toIso8601String(),
                      'weekOutUntil': secondBack.toIso8601String(),
                    },
                  ],
                },
              ],
            },
          }),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions.skip(1))
              (each.name, each.weekOutUntil, each.weekOutWindow),
          ],
          [('Second', secondBack, RoomWindow.week)],
        );
      },
    );

    test(
      "when a reading comes as the server's JSON with Claude's Second held out of Fable's own week until Sat 18:31, and Main naming no model's week out, as a server before A378 names none, "
      "then the machine has Second's Fable week out until Sat 18:31, and none of Main's (A378).",
      () async {
        final fableBack = DateTime.utc(2026, 11, 7, 18, 31);
        await api.tellMachine(
          wire.MachineEvent.fromJson({
            'kind': 'reading',
            'machine': {
              'providers': [
                {
                  'vendor': 'claude',
                  'subscriptions': [
                    {'name': 'Main'},
                    {
                      'id': 1,
                      'name': 'Second',
                      'modelsOutUntil': {'Fable': fableBack.toIso8601String()},
                    },
                  ],
                },
              ],
            },
          }),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions)
              [each.name, each.modelsOutUntil],
          ],
          [
            ['Main', <String, DateTime>{}],
            [
              'Second',
              {'Fable': fableBack},
            ],
          ],
        );
      },
    );

    test(
      "when a reading comes with Claude's Main on Ultra, Second on Max, Third on a plan this app doesn't know and Fourth with none set, "
      'then the machine has Main on Ultra, Second on Max, and Third and Fourth with no plan.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.claude,
                  subscriptions: [
                    wire.ProviderSubscription(
                      name: 'Main',
                      plan: wire.SubscriptionPlan.ultra,
                    ),
                    wire.ProviderSubscription(
                      id: 1,
                      name: 'Second',
                      plan: wire.SubscriptionPlan.max,
                    ),
                    wire.ProviderSubscription(
                      id: 2,
                      name: 'Third',
                      plan: wire.SubscriptionPlan.unknown,
                    ),
                    wire.ProviderSubscription(id: 3, name: 'Fourth'),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final each in machines.said.single.subscriptions)
              (each.name, each.plan),
          ],
          [
            ('Main', SubscriptionPlan.ultra),
            ('Second', SubscriptionPlan.max),
            ('Third', null),
            ('Fourth', null),
          ],
        );
      },
    );

    test(
      "when a reading comes with Codex's week beside the week of an agent the app doesn't know, and windows it can't show: one with no share, a model's with no name, and one of a kind it doesn't know with no length, "
      "then the machine has the other agent's week and Codex's, alone.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              remaining: [
                wire.UsageWindow(
                  vendor: wire.AgentKind.codex,
                  kind: wire.UsageWindowKind.unknown,
                  usedPercent: 10,
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.unknown,
                  kind: wire.UsageWindowKind.week,
                  usedPercent: 20,
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.claude,
                  kind: wire.UsageWindowKind.week,
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.claude,
                  kind: wire.UsageWindowKind.model,
                  usedPercent: 30,
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.codex,
                  kind: wire.UsageWindowKind.week,
                  usedPercent: 72,
                ),
              ],
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          [
            for (final window in machine.remaining)
              (window.vendor, window.kind, window.usedPercent),
          ],
          [
            (AgentKind.unknown, UsageWindowKind.week, 20),
            (AgentKind.codex, UsageWindowKind.week, 72),
          ],
        );
      },
    );

    test(
      "when a reading comes with Antigravity's Auto pool of a 30-day billing period, and a Codex window of 3 days of a kind the server doesn't name, "
      "then the machine has Antigravity's pool by its own name, and Codex's as a window of another length.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              remaining: [
                wire.UsageWindow(
                  vendor: wire.AgentKind.antigravity,
                  kind: wire.UsageWindowKind.model,
                  name: 'Auto',
                  usedPercent: 62,
                  minutes: 30 * 24 * 60,
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.codex,
                  kind: wire.UsageWindowKind.unknown,
                  usedPercent: 10,
                  minutes: 3 * 24 * 60,
                ),
              ],
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          [
            for (final window in machine.remaining)
              (window.vendor, window.kind, window.name, window.minutes),
          ],
          [
            (
              const AgentKind('antigravity'),
              UsageWindowKind.model,
              'Auto',
              30 * 24 * 60,
            ),
            (AgentKind.codex, UsageWindowKind.other, null, 3 * 24 * 60),
          ],
        );
      },
    );

    test(
      "when an event of a kind the app doesn't know comes with CPU at 99%, before a reading with CPU at 12%, "
      'then only the reading gives a machine.',
      () async {
        await api.tellMachine(
          wire.MachineEvent(
            kind: wire.MachineEventKind.unknown,
            machine: wire.Machine(cpu: 99, remaining: []),
          ),
        );
        await api.tellMachine(reading(wire.Machine(cpu: 12, remaining: [])));

        expect([for (final machine in machines.said) machine.cpu], [12]);
      },
    );

    test(
      'when the connection drops after a reading, '
      "then the server's next reading gives the machine again, whole.",
      () async {
        await api.tellMachine(reading(wire.Machine(cpu: 48, remaining: [])));
        final opened = api.machineOpened;
        await api.close();
        await opened;
        await api.tellMachine(reading(wire.Machine(cpu: 12, remaining: [])));

        expect([for (final machine in machines.said) machine.cpu], [48, 12]);
      },
    );

    test(
      'when a reading comes with its name, its system, its VM and who holds it, '
      "then the machine has them, each holder as the app's own.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              host: 'desk',
              os: 'Windows 11',
              vm: 'WSL',
              holders: [
                wire.MachineHolder(
                  group: wire.MachineGroup.work,
                  kind: wire.MachineHolderKind.agent,
                  inVm: true,
                  chatId: 1,
                  memory: 6 * gb,
                  cpu: 6.5,
                  processes: 41,
                ),
                wire.MachineHolder(
                  group: wire.MachineGroup.held,
                  kind: wire.MachineHolderKind.cache,
                  inVm: true,
                  memory: 24 * gb,
                ),
              ],
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          (machine.host, machine.os, machine.vm),
          ('desk', 'Windows 11', 'WSL'),
        );
        expect(
          [
            for (final holder in machine.holders!)
              (
                holder.group,
                holder.kind,
                holder.inVm,
                holder.chat,
                holder.memory,
                holder.cpu,
                holder.processes,
              ),
          ],
          [
            (
              MachineGroup.work,
              HolderKind.agent,
              true,
              const ChatId(1),
              6 * gb,
              6.5,
              41,
            ),
            (
              MachineGroup.held,
              HolderKind.cache,
              true,
              null,
              24 * gb,
              null,
              null,
            ),
          ],
        );
      },
    );

    test('when a reading comes with the name a phone calls it, Studio-PC, '
        'then the machine has that name.', () async {
      await api.tellMachine(
        reading(wire.Machine(host: 'desk', name: 'Studio-PC')),
      );

      expect(machines.said.single.name, 'Studio-PC');
    });

    test('when a reading comes from a server before S448, with its host alone, '
        'then the machine has no name a phone calls it.', () async {
      await api.tellMachine(reading(wire.Machine(host: 'desk')));

      expect(machines.said.single.name, isNull);
    });

    test("when a reading comes saying hc's core doesn't answer the server, "
        "then the machine says hc's core doesn't answer.", () async {
      await api.tellMachine(reading(wire.Machine(coreAnswers: false)));

      expect(machines.said.single.coreAnswers, isFalse);
    });

    test(
      "when a reading comes saying hc's core didn't start, as no systemd user manager answers, "
      "then the machine says why, in the server's words.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              coreAnswers: false,
              coreFailure: 'No systemd user manager answers.',
            ),
          ),
        );

        expect(
          machines.said.single.coreFailure,
          'No systemd user manager answers.',
        );
      },
    );

    test(
      "when a reading comes from a server before L554, its JSON saying hc's core doesn't answer and nothing of why, "
      "then the machine says hc's core doesn't answer, with no reason.",
      () async {
        await api.tellMachine(
          wire.MachineEvent.fromJson({
            'kind': 'reading',
            'machine': {'coreAnswers': false},
          }),
        );
        final machine = machines.said.single;

        expect(
          (answers: machine.coreAnswers, why: machine.coreFailure),
          (answers: false, why: null),
        );
      },
    );

    test("when a reading comes saying Windows' figures stopped, and why, "
        "then the machine says they stopped, in the server's words.", () async {
      await api.tellMachine(
        reading(
          wire.Machine(
            windowsStopped:
                "Windows' PowerShell isn't at "
                '/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe',
          ),
        ),
      );

      expect(
        machines.said.single.windowsStopped,
        "Windows' PowerShell isn't at "
        '/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe',
      );
    });

    test(
      "when a reading comes with Claude read, Codex's last read failed at 14:29 in its reader's words, and Antigravity not on this machine, "
      "then the machine says Claude's read, Codex's failed, why and since 14:29, and Antigravity isn't here.",
      () async {
        final failedAt = DateTime.utc(2026, 11, 6, 14, 29);
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.claude,
                  state: wire.ProviderReadState.read,
                ),
                wire.ProviderReading(
                  vendor: wire.AgentKind.codex,
                  state: wire.ProviderReadState.failed,
                  failure:
                      "Codex's usage answered in a form Ruddr doesn't read",
                  failedAt: failedAt,
                ),
                wire.ProviderReading(
                  vendor: wire.AgentKind.antigravity,
                  state: wire.ProviderReadState.notHere,
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final each in machines.said.single.providers)
              (each.vendor.name, each.state, each.failure, each.failedAt),
          ],
          [
            ('claude', ProviderReadState.read, null, null),
            (
              'codex',
              ProviderReadState.failed,
              "Codex's usage answered in a form Ruddr doesn't read",
              failedAt,
            ),
            ('antigravity', ProviderReadState.notHere, null, null),
          ],
        );
      },
    );

    test(
      "when a reading comes from a server before S270, its JSON with CPU at 48.2% and nothing of Windows' figures stopping, "
      "then the machine reads CPU at 48.2%, saying they didn't stop.",
      () async {
        await api.tellMachine(
          wire.MachineEvent.fromJson({
            'kind': 'reading',
            'machine': {'cpu': 48.2},
          }),
        );
        final machine = machines.said.single;

        expect(
          (cpu: machine.cpu, stopped: machine.windowsStopped),
          (cpu: 48.2, stopped: null),
        );
      },
    );

    test('when a reading comes with the WSL distro its server runs in, '
        'then the machine names that distro.', () async {
      await api.tellMachine(reading(wire.Machine(wslDistro: 'Ubuntu-24.04')));

      expect(machines.said.single.wslDistro, 'Ubuntu-24.04');
    });

    test(
      "when a reading comes with the server's proxy for localhost links at 8743, "
      "then the machine names the proxy's port.",
      () async {
        await api.tellMachine(reading(wire.Machine(proxyPort: 8743)));

        expect(machines.said.single.proxyPort, 8743);
      },
    );

    test(
      "when a reading comes with a holder of a group the app doesn't know, one of a kind it doesn't know, and an agent with no chat, "
      'then the machine leaves the three out.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              holders: [
                wire.MachineHolder(
                  group: wire.MachineGroup.unknown,
                  kind: wire.MachineHolderKind.other,
                  inVm: false,
                ),
                wire.MachineHolder(
                  group: wire.MachineGroup.other,
                  kind: wire.MachineHolderKind.unknown,
                  inVm: false,
                ),
                wire.MachineHolder(
                  group: wire.MachineGroup.work,
                  kind: wire.MachineHolderKind.agent,
                  inVm: true,
                ),
              ],
            ),
          ),
        );

        expect(machines.said.single.holders, isEmpty);
      },
    );

    test(
      "when a reading comes with an agent's own process, its tests for A131 and a part of a kind the app doesn't know, "
      "then the agent's holder has its own process and its tests, as read, and nothing of the other.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              holders: [
                wire.MachineHolder(
                  group: wire.MachineGroup.work,
                  kind: wire.MachineHolderKind.agent,
                  inVm: true,
                  chatId: 7,
                  memory: 4 * gb,
                  parts: [
                    wire.MachinePart(
                      kind: wire.MachinePartKind.agent,
                      memory: gb,
                      cpu: 1.5,
                      processes: 1,
                      commands: [],
                      units: [],
                      reviews: [],
                      folders: [],
                    ),
                    wire.MachinePart(
                      kind: wire.MachinePartKind.tests,
                      memory: 3 * gb,
                      cpu: 4,
                      processes: 5,
                      commands: ['flutter test'],
                      units: ['A131'],
                      reviews: [],
                      folders: [],
                    ),
                    wire.MachinePart(
                      kind: wire.MachinePartKind.unknown,
                      memory: gb,
                      processes: 1,
                      commands: ['zig test'],
                      units: [],
                      reviews: [],
                      folders: [],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final part in machines.said.single.holders!.single.parts)
              (
                part.kind,
                part.memory,
                part.cpu,
                part.processes,
                part.commands.join(', '),
                part.units.join(', '),
              ),
          ],
          [
            (MachinePartKind.agent, gb, 1.5, 1, '', ''),
            (MachinePartKind.tests, 3 * gb, 4.0, 5, 'flutter test', 'A131'),
          ],
        );
      },
    );

    test("when a reading comes where the machine's processes weren't read, "
        'then the machine has no holders, rather than none of them.', () async {
      await api.tellMachine(reading(wire.Machine()));

      expect(machines.said.single.holders, isNull);
    });

    test(
      "when a reading comes with Claude's and Codex's readings, Codex's with its account's 2 resets, and an agent's the app doesn't know, "
      'then the machine has Claude read when it was, Codex read with its 2 resets, and the other agent read when it was.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.claude,
                  readAt: DateTime.utc(2026, 11, 6, 14, 29),
                ),
                wire.ProviderReading(
                  vendor: wire.AgentKind.codex,
                  readAt: DateTime.utc(2026, 11, 6, 14, 30),
                  resetsLeft: 2,
                ),
                wire.ProviderReading(
                  vendor: wire.AgentKind.unknown,
                  readAt: DateTime.utc(2026, 11, 6, 14, 30),
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final reading in machines.said.single.providers)
              (reading.vendor, reading.readAt, reading.resetsLeft),
          ],
          [
            (AgentKind.claude, DateTime.utc(2026, 11, 6, 14, 29), null),
            (AgentKind.codex, DateTime.utc(2026, 11, 6, 14, 30), 2),
            (AgentKind.unknown, DateTime.utc(2026, 11, 6, 14, 30), null),
          ],
        );
      },
    );

    test(
      "when a reading comes with Codex's account's 2 resets, the first expiring at 18:00 on Thursday 12 November, "
      "then Codex has its 2 resets, the first expiring at 18:00 on Thursday 12 November.",
      () async {
        final thursday = DateTime.utc(2026, 11, 12, 18);
        await api.tellMachine(
          reading(
            wire.Machine(
              providers: [
                wire.ProviderReading(
                  vendor: wire.AgentKind.codex,
                  readAt: DateTime.utc(2026, 11, 6, 14, 30),
                  resetsLeft: 2,
                  firstResetExpiresAt: thursday,
                ),
              ],
            ),
          ),
        );

        final codex = machines.said.single.providers.single;
        expect(
          (left: codex.resetsLeft, firstExpires: codex.firstResetExpires),
          (left: 2, firstExpires: thursday),
        );
      },
    );

    test(
      "when a reading comes with Claude's five hours and Codex's week, each with its length and when it was read, "
      'then each window has its length in minutes and when it was read.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              remaining: [
                wire.UsageWindow(
                  vendor: wire.AgentKind.claude,
                  kind: wire.UsageWindowKind.fiveHours,
                  usedPercent: 18,
                  resetsAt: DateTime.utc(2026, 11, 6, 17, 43),
                  minutes: 300,
                  readAt: DateTime.utc(2026, 11, 6, 14, 29),
                ),
                wire.UsageWindow(
                  vendor: wire.AgentKind.codex,
                  kind: wire.UsageWindowKind.week,
                  usedPercent: 32,
                  resetsAt: DateTime.utc(2026, 11, 12, 21, 31),
                  minutes: 10080,
                  readAt: DateTime.utc(2026, 11, 6, 14, 30),
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final window in machines.said.single.remaining)
              (window.minutes, window.readAt),
          ],
          [
            (300, DateTime.utc(2026, 11, 6, 14, 29)),
            (10080, DateTime.utc(2026, 11, 6, 14, 30)),
          ],
        );
      },
    );
    test(
      "when a reading comes from a server that adds what's missing, hc and Antigravity's agy among it, "
      'then each gap names the agent whose command it is, and hc none.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              missing: [
                wire.MachineGap(
                  what: 'hc',
                  words: "There's no hc on your login shell's PATH.",
                ),
                wire.MachineGap(
                  what: 'agy',
                  words: "There's no agy on your login shell's PATH.",
                  agent: wire.AgentKind.antigravity,
                ),
              ],
            ),
          ),
        );

        expect(
          [
            for (final gap in machines.said.single.missing)
              (gap.what, gap.agent),
          ],
          [('hc', null), ('agy', const AgentKind('antigravity'))],
        );
      },
    );

    test(
      "when a reading comes saying Codex's second try failed, curl: (6) Could not resolve host: chatgpt.com, "
      "then the machine is adding codex, its second try, failed in its installer's words.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              adding: wire.MachineAdding(
                what: 'codex',
                failed: 'curl: (6) Could not resolve host: chatgpt.com',
                attempt: 2,
              ),
            ),
          ),
        );

        expect(
          machines.said.single.adding,
          const MachineAdding(
            'codex',
            failed: 'curl: (6) Could not resolve host: chatgpt.com',
            attempt: 2,
          ),
        );
      },
    );

    test(
      "when a reading comes with Claude and Grok Build signed out, Grok Build's sign-in waiting in your browser, "
      'then the machine names both signed out, and Grok Build signing in.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              signedOut: [wire.AgentKind.claude, wire.AgentKind.grok],
              signingIn: wire.AgentKind.grok,
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          [machine.signedOut, machine.signingIn],
          [
            [AgentKind.claude, const AgentKind('grok')],
            const AgentKind('grok'),
          ],
        );
      },
    );

    test(
      'when a reading comes whose list for older apps has Claude and Codex signed out, and where Codex alone says so, Claude taking too long to answer, '
      "then the machine names Codex alone signed out, and Claude as not known, with why.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              signedOut: [wire.AgentKind.claude, wire.AgentKind.codex],
              signIns: [
                wire.AgentSignIn(
                  agent: wire.AgentKind.claude,
                  why: 'it took too long to answer',
                ),
                wire.AgentSignIn(agent: wire.AgentKind.codex, signedIn: false),
                wire.AgentSignIn(agent: wire.AgentKind.grok, signedIn: true),
              ],
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          [machine.signedOut, machine.signInUnread],
          [
            [AgentKind.codex],
            [
              const AgentSignInUnread(
                AgentKind.claude,
                why: 'it took too long to answer',
              ),
            ],
          ],
        );
      },
    );

    test(
      "when a reading comes with Grok Build's two kinds of account, a Cursor account and a Grok account, "
      'then Grok Build signs in with both, in its order.',
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              signedOut: [wire.AgentKind.grok],
              signInWays: [
                wire.AgentSignInWay(
                  agent: wire.AgentKind.grok,
                  id: 'cursor',
                  name: 'Cursor account',
                ),
                wire.AgentSignInWay(
                  agent: wire.AgentKind.grok,
                  id: 'grok',
                  name: 'Grok account',
                ),
              ],
            ),
          ),
        );

        expect(machines.said.single.waysOf(const AgentKind('grok')), const [
          AgentSignInWay(
            agent: AgentKind('grok'),
            id: 'cursor',
            name: 'Cursor account',
          ),
          AgentSignInWay(
            agent: AgentKind('grok'),
            id: 'grok',
            name: 'Grok account',
          ),
        ]);
      },
    );

    test(
      "when a reading comes from a server before S580, Codex's command missing, "
      "then it tells no agents' logins, nothing being added, no kinds of account, and no agent for the gap.",
      () async {
        await api.tellMachine(
          reading(
            wire.Machine(
              missing: [
                wire.MachineGap(
                  what: 'codex',
                  words: "There's no codex on your login shell's PATH.",
                ),
              ],
            ),
          ),
        );
        final machine = machines.said.single;

        expect(
          [
            machine.signedOut,
            machine.adding,
            machine.signInWays,
            machine.missing.single.agent,
          ],
          [null, null, isEmpty, null],
        );
      },
    );
  });

  group("Given the disk's stream,", () {
    late FakeApi api;
    late Heard<DiskWatch> disks;

    setUp(() {
      api = FakeApi();
      disks = Heard(backendOver(api).watchDisk());
    });

    test(
      'when a reading comes, '
      "then the disk has each project's parts, its worktrees with their branches, Ruddr's data and the rest, as read.",
      () async {
        final at = DateTime.utc(2026, 11, 6, 14, 17);
        await api.tellDisk(
          wire.DiskEvent(
            kind: wire.DiskEventKind.reading,
            disk: wire.DiskReading(
              at: at,
              projects: [
                wire.ProjectDisk(
                  projectId: 3,
                  folder: 2 * gb,
                  worktrees: [
                    wire.WorktreeDisk(
                      path: '/home/you/code/kestrel-cloud',
                      branch: 'cloud',
                      size: 15 * gb,
                    ),
                    wire.WorktreeDisk(path: '/home/you/code/s136-wt'),
                  ],
                  checkouts: 1 * gb,
                  checkoutCount: 7,
                  scratchpads: 8 * gb,
                  scratchpadFolders: 3,
                  claudeSessions: 6 * gb,
                  codexSessions: 2 * gb,
                ),
              ],
              ruddr: 210 << 20,
              wslOther: 184 * gb,
              windowsOther: 398 * gb,
              wslFree: 213 * gb,
            ),
          ),
        );
        final disk = disks.said.single.reading!;
        final project = disk.projects.single;

        expect(disk.at, at);
        expect(
          (
            project.project.value,
            project.folder,
            project.checkouts,
            project.checkoutCount,
            project.scratchpads,
            project.scratchpadFolders,
            project.sessions,
          ),
          (3, 2 * gb, 1 * gb, 7, 8 * gb, 3, 8 * gb),
        );
        expect(
          [
            for (final worktree in project.worktrees)
              (worktree.path, worktree.branch, worktree.size),
          ],
          [
            ('/home/you/code/kestrel-cloud', 'cloud', 15 * gb),
            ('/home/you/code/s136-wt', null, null),
          ],
        );
        expect(
          (disk.ruddr, disk.vmOther, disk.hostOther, disk.vmFree, disk.other),
          (210 << 20, 184 * gb, 398 * gb, 213 * gb, null),
        );
      },
    );

    test('when a reading comes of L:, with 12 GB on it outside WSL, '
        'then the reading names L: as the disk that was on (S920).', () async {
      await api.tellDisk(
        wire.DiskEvent(
          kind: wire.DiskEventKind.reading,
          disk: wire.DiskReading(
            at: DateTime.utc(2026, 11, 6, 14, 17),
            diskName: 'L:',
            projects: [],
            windowsOther: 12 * gb,
          ),
        ),
      );
      final disk = disks.said.single.reading!;

      expect((disk.diskName, disk.hostOther), ('L:', 12 * gb));
    });

    test(
      "when a reading comes with a worktree's parts, one of a kind the app doesn't know, when it was last used, and its project's folder's parts, "
      'then the worktree and the folder have their parts, as read, and when each was last used, and nothing of the other part.',
      () async {
        final used = DateTime.utc(2026, 11, 6, 13, 2);
        final folderUsed = DateTime.utc(2026, 10, 27, 9, 40);
        await api.tellDisk(
          wire.DiskEvent(
            kind: wire.DiskEventKind.reading,
            disk: wire.DiskReading(
              at: DateTime.utc(2026, 11, 6, 14, 17),
              projects: [
                wire.ProjectDisk(
                  projectId: 3,
                  folder: 2 * gb,
                  folderParts: [
                    wire.DiskPart(
                      kind: wire.DiskPartKind.gitHistory,
                      size: gb,
                      names: ['.git'],
                      count: 1,
                    ),
                  ],
                  folderUsedAt: folderUsed,
                  worktrees: [
                    wire.WorktreeDisk(
                      path: '/home/you/code/kestrel-cloud',
                      branch: 'cloud',
                      size: 15 * gb,
                      parts: [
                        wire.DiskPart(
                          kind: wire.DiskPartKind.scratch,
                          size: 14 * gb,
                          names: ['.fidelity'],
                          count: 104,
                        ),
                        wire.DiskPart(
                          kind: wire.DiskPartKind.unknown,
                          size: gb,
                          names: ['.zig-cache'],
                          count: 1,
                        ),
                      ],
                      usedAt: used,
                    ),
                  ],
                  checkoutCount: 0,
                  scratchpadFolders: 0,
                ),
              ],
            ),
          ),
        );
        final project = disks.said.single.reading!.projects.single;
        final worktree = project.worktrees.single;

        expect(
          [
            for (final part in project.folderParts!)
              (part.kind, part.size, part.names.join(', '), part.count),
          ],
          [(DiskPartKind.gitHistory, gb, '.git', 1)],
        );
        expect(project.folderUsedAt, folderUsed);
        expect(
          [
            for (final part in worktree.parts!)
              (part.kind, part.size, part.names.join(', '), part.count),
          ],
          [(DiskPartKind.scratch, 14 * gb, '.fidelity', 104)],
        );
        expect(worktree.usedAt, used);
      },
    );

    test("when an event of a kind the app doesn't know comes, "
        'then the disk has no reading from it.', () async {
      await api.tellDisk(wire.DiskEvent(kind: wire.DiskEventKind.unknown));

      expect(disks.said, isEmpty);
    });

    test(
      'when a measure starts, told with the last reading, measured at 14:17, '
      'then the disk has its reading measured at 14:17, with a measure running.',
      () async {
        final at = DateTime.utc(2026, 11, 6, 14, 17);
        await api.tellDisk(
          wire.DiskEvent(
            kind: wire.DiskEventKind.reading,
            disk: wire.DiskReading(at: at, projects: []),
            measuring: true,
          ),
        );

        final disk = disks.said.single;
        expect(
          (at: disk.reading?.at, measuring: disk.measuring),
          (at: at, measuring: true),
        );
      },
    );

    test('when a measure starts before any reading, '
        'then the disk has no reading, with a measure running.', () async {
      await api.tellDisk(
        wire.DiskEvent(kind: wire.DiskEventKind.reading, measuring: true),
      );

      final disk = disks.said.single;
      expect(
        (reading: disk.reading, measuring: disk.measuring),
        (reading: null, measuring: true),
      );
    });

    test(
      'when a reading comes from a server before S363, telling nothing of a measure, '
      'then no measure runs.',
      () async {
        await api.tellDisk(
          wire.DiskEvent(
            kind: wire.DiskEventKind.reading,
            disk: wire.DiskReading(
              at: DateTime.utc(2026, 11, 6, 14, 17),
              projects: [],
            ),
          ),
        );

        expect(disks.said.single.measuring, isFalse);
      },
    );
  });

  test('Given the machine, '
      'when the app asks to measure the disk, '
      'then the server is asked to.', () async {
    final api = FakeApi();

    await backendOver(api).measureDisk();

    expect(api.calls, [
      ['measureDisk'],
    ]);
  });

  test('Given the machine, '
      "when the app asks to start hc's core, "
      'then the server is asked to.', () async {
    final api = FakeApi();

    await backendOver(api).startCore();

    expect(api.calls, [
      ['startCore'],
    ]);
  });

  test(
    "Given a server that can't start hc's core, as no systemd user manager answers, "
    "when the app asks to start hc's core, "
    "then it fails as the server's refusal, in its words.",
    () async {
      final api = FakeApi()
        ..coreStartFailure = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'no systemd user manager answers',
        );

      final failure = await backendOver(api).startCore().then<Object?>(
        (_) => null,
        onError: (Object error) => error,
      );

      expect(switch (failure) {
        Refused(:final reason) => reason,
        _ => failure,
      }, 'No systemd user manager answers.');
    },
  );

  test('Given the machine, '
      'when the app adds codex, '
      'then the server is asked to add codex.', () async {
    final api = FakeApi();

    await backendOver(api).addToMachine('codex');

    expect(api.calls, [
      ['addToMachine', 'codex'],
    ]);
  });

  test('Given a server that refuses to add Codex, Codex being here already, '
      'when the app adds codex, '
      "then it fails as the server's refusal, in its words.", () async {
    final api = FakeApi()
      ..addFailure = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'Codex is on this machine already',
      );

    final failure = await backendOver(api)
        .addToMachine('codex')
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(switch (failure) {
      Refused(:final reason) => reason,
      _ => failure,
    }, 'Codex is on this machine already.');
  });

  test(
    "Given a server whose Grok Build's sign-in gives its page, https://accounts.x.ai/sign-in?made=up, "
    'when the app signs Grok Build in with a Grok account, '
    "then the server is asked for Grok Build's sign-in with a Grok account, and the app gets its page.",
    () async {
      final api = FakeApi()
        ..agentSignInPage = 'https://accounts.x.ai/sign-in?made=up';

      final page = await backendOver(
        api,
      ).signInAgent(const AgentKind('grok'), way: 'grok');

      expect(
        [api.calls, page],
        [
          [
            ['signInAgent', wire.AgentKind.grok, 'grok'],
          ],
          'https://accounts.x.ai/sign-in?made=up',
        ],
      );
    },
  );

  test(
    "Given a server whose Codex's sign-in waits in your browser, refusing another, "
    'when the app signs Claude in, '
    "then it fails as the server's refusal, in its words.",
    () async {
      final api = FakeApi()
        ..agentSignInFailure = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: "Codex's sign-in waits in your browser: cancel it first",
        );

      final failure = await backendOver(api)
          .signInAgent(AgentKind.claude)
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(switch (failure) {
        Refused(:final reason) => reason,
        _ => failure,
      }, "Codex's sign-in waits in your browser: cancel it first.");
    },
  );

  test('Given the machine, '
      'when the app asks Claude again whether its login is in, '
      'then the server is asked to.', () async {
    final api = FakeApi();

    await backendOver(api).readAgentSignIn(AgentKind.claude);

    expect(api.calls, [
      ['readAgentSignIn', wire.AgentKind.claude],
    ]);
  });

  test('Given the machine, '
      'when the app has it look for the agents, '
      'then the server is asked to.', () async {
    final api = FakeApi();

    await backendOver(api).lookForAgents();

    expect(api.agentLooks, 1);
  });

  test('Given the machine, '
      "when the app cancels the agent's sign-in under way, "
      'then the server is asked to.', () async {
    final api = FakeApi();

    await backendOver(api).cancelAgentSignIn();

    expect(api.calls, [
      ['cancelAgentSignIn'],
    ]);
  });

  test('Given the machine, '
      "when the app asks to start Windows' PowerShell loop again, "
      'then the server is asked to.', () async {
    final api = FakeApi();

    await backendOver(api).startLoop();

    expect(api.calls, [
      ['startLoop'],
    ]);
  });

  test('Given the machine, '
      "when Providers opens and asks to read each vendor's account, "
      'then the server is asked to.', () async {
    final api = FakeApi();

    await backendOver(api).readProviders();

    expect(api.calls, [
      ['readProviders'],
    ]);
  });

  test('Given the machine, '
      'when you add Second on Max with its token, '
      'then the server is given its name, its token and its plan.', () async {
    final api = FakeApi();

    await backendOver(api).addSubscription(
      name: 'Second',
      token: 'sk-ant-oat01-probe',
      plan: SubscriptionPlan.max,
    );

    expect(api.calls, [
      [
        'keepSubscription',
        'Second',
        'sk-ant-oat01-probe',
        wire.SubscriptionPlan.max,
      ],
    ]);
  });

  test(
    "Given a server that keeps Second unconfirmed since 18:00, Claude not answering, "
    'when Second is added, '
    'then the app is given it by its id, unconfirmed since 18:00 (S779).',
    () async {
      final since = DateTime.utc(2026, 12, 25, 18);
      final api = FakeApi()
        ..subscriptionKept = wire.ProviderSubscription(
          id: 2,
          name: 'Second',
          unconfirmedSince: since,
        );

      final kept = await backendOver(api).addSubscription(
        name: 'Second',
        token: 'sk-ant-oat01-probe',
        plan: SubscriptionPlan.max,
      );

      expect((kept?.id, kept?.unconfirmedSince), (2, since));
    },
  );

  test(
    'Given a server from before S779, which has no call that tells what it kept, '
    'when Second is added, '
    'then it is given Second by the call it has.',
    () async {
      final api = FakeApi()..lacks.add('machine.keepSubscription');

      final kept = await backendOver(api).addSubscription(
        name: 'Second',
        token: 'sk-ant-oat01-probe',
        plan: SubscriptionPlan.max,
      );

      expect(
        [kept, api.calls.last],
        [
          null,
          [
            'addSubscription',
            'Second',
            'sk-ant-oat01-probe',
            wire.SubscriptionPlan.max,
          ],
        ],
      );
    },
  );

  test(
    "Given Claude's reading with Second unconfirmed since 18:00, and Third, on Max, refused with 401, "
    'when the app maps the machine, '
    'then Second alone is a subscription, unconfirmed since 18:00, and Third is told as refused, on Max, with 401 (S779).',
    () {
      final since = DateTime.utc(2026, 12, 25, 18);
      final machine = machineOf(
        wire.Machine(
          providers: [
            wire.ProviderReading(
              vendor: wire.AgentKind.claude,
              subscriptions: [
                wire.ProviderSubscription(
                  id: 2,
                  name: 'Second',
                  unconfirmedSince: since,
                ),
              ],
              refusedSubscriptions: [
                wire.ProviderSubscription(
                  id: 3,
                  name: 'Third',
                  plan: wire.SubscriptionPlan.max,
                  refusedWith: 401,
                ),
              ],
            ),
          ],
        ),
      );

      expect(
        [
          for (final each in machine.subscriptions)
            (each.name, each.unconfirmedSince),
          ...machine.providers.single.refused,
        ],
        [
          ('Second', since),
          (id: 3, name: 'Third', plan: SubscriptionPlan.max, status: 401),
        ],
      );
    },
  );

  test('Given Second, the subscription with id 2, '
      'when its plan is set to Ultra, '
      "then the server is given Second's id and Ultra.", () async {
    final api = FakeApi();

    await backendOver(api).setSubscriptionPlan(2, SubscriptionPlan.ultra);

    expect(api.calls, [
      ['setSubscriptionPlan', 2, wire.SubscriptionPlan.ultra],
    ]);
  });

  test('Given Second, the subscription with id 2, removed on another device, '
      'when its plan is set to Ultra, '
      "then it fails as the server's refusal, in its words.", () async {
    final api = FakeApi()
      ..planFailure = wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no subscription 2',
      );

    final failure = await backendOver(api)
        .setSubscriptionPlan(2, SubscriptionPlan.ultra)
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(switch (failure) {
      Refused(:final reason) => reason,
      _ => failure,
    }, 'No subscription 2.');
  });

  test('Given a token Claude refuses, '
      'when you add Second with it, '
      "then it fails as the server's refusal, in its words.", () async {
    final api = FakeApi()
      ..subscriptionFailure = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message:
            "Claude didn't accept the token: 401 OAuth access token is invalid",
      );

    final failure = await backendOver(api)
        .addSubscription(
          name: 'Second',
          token: 'sk-ant-oat01-wrong',
          plan: SubscriptionPlan.max,
        )
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(switch (failure) {
      Refused(:final reason) => reason,
      _ => failure,
    }, "Claude didn't accept the token: 401 OAuth access token is invalid.");
  });

  test('Given the machine, '
      'when Reset now resets Codex, '
      "then the server is asked to reset Codex's usage.", () async {
    final api = FakeApi();

    await backendOver(api).resetUsage(AgentKind.codex);

    expect(api.calls, [
      ['resetUsage', wire.AgentKind.codex],
    ]);
  });

  test(
    "Given Codex's account holding no reset, "
    'when Reset now resets Codex, '
    "then it fails as the server's refusal, in its words, that trying again won't change.",
    () async {
      final api = FakeApi()
        ..resetFailure = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: "Codex's account holds no reset",
        );

      final failure = await backendOver(api)
          .resetUsage(AgentKind.codex)
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        switch (failure) {
          Refused(:final reason, :final passes) => (reason, passes),
          _ => failure,
        },
        ("Codex's account holds no reset.", false),
      );
    },
  );

  test("Given the machine's stream, "
      "when the server says it's restarting, and one of the app's streams then fails to open again, "
      'then no reading comes of it, and the server stands reached.', () async {
    final api = FakeApi();
    final backend = backendOver(api);
    addTearDown(backend.reach.dispose);
    final machines = Heard(backend.watchMachine());

    await api.tellMachine(
      wire.MachineEvent(kind: wire.MachineEventKind.restarting),
    );
    backend.reach.waits(
      Object(),
      after: const Duration(seconds: 1),
      gone: true,
      now: () {},
    );

    expect(
      (readings: machines.said.length, lost: backend.reach.value.lost),
      (readings: 0, lost: false),
    );
  });
}
