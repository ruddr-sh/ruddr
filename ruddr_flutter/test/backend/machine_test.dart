import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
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
      'then the machine has its CPU, its RAM really used and its own, what WSL holds and uses, and C: as read.',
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
        expect(
          (machine.ramTotal, machine.ramUsed, machine.windowsRamUsed),
          (80 * gb, 44 * gb, 53 * gb),
        );
        expect((machine.wslHolds, machine.wslUses), (22 * gb, 13 * gb));
        expect((machine.diskTotal, machine.diskFree), (930 * gb, 124 * gb));
      },
    );

    test(
      "when a reading comes with WSL's disk image's size on C: and its disk's use inside, "
      'then the machine has what the image holds of C: and what the disk uses inside, as read.',
      () async {
        await api.tellMachine(
          reading(wire.Machine(wslDiskHolds: 486 * gb, wslDiskUses: 346 * gb)),
        );
        final machine = machines.said.single;

        expect(
          (machine.wslDiskHolds, machine.wslDiskUses),
          (486 * gb, 346 * gb),
        );
      },
    );

    test('when a reading comes before Windows has any figure, '
        'then none of its figures is there, rather than 0.', () async {
      await api.tellMachine(reading(wire.Machine(remaining: [])));
      final machine = machines.said.single;

      expect([
        machine.cpu,
        machine.ramTotal,
        machine.ramUsed,
        machine.windowsRamUsed,
        machine.wslHolds,
        machine.wslUses,
        machine.diskTotal,
        machine.diskFree,
        machine.wslDiskHolds,
        machine.wslDiskUses,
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
      "when a reading comes with Codex's week beside windows of a kind or a vendor the app doesn't know, one with no share and a model's with no name, "
      "then the machine has Codex's week alone.",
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
          [(AgentKind.codex, UsageWindowKind.week, 72)],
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
  });
}
