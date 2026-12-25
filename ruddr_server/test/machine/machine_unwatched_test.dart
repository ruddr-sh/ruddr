import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// The machine with no app here to show it (S726): nothing else asks who
/// holds its memory and CPU, so its processes aren't read, and an app that
/// comes is given them as they are then, never as they were.
void main() {
  group(
    'Given sled-box, a Linux machine of its own, chat 5\'s agent holding 6 GiB on it, and no app here,',
    () {
      late int reads;
      late MachineWorld world;

      setUp(() async {
        reads = 0;
        world = await MachineWorld.start(
          vm: null,
          agents: {5: 200},
          appHere: false,
          turnsDriven: true,
          system: ScriptedReader((n) {
            reads = n;
            return _reading(agentTicks: 100 * n, at: n, agentHolds: 6);
          }),
        );
      });

      test('when three turns pass, '
          'then its processes are read at none.', () async {
        await _turns(world, 3);

        expect(reads, 0);
      });

      group('when an app opens three turns later, and stays for a turn,', () {
        late MachineEvent first;
        late Machine next;

        setUp(() async {
          await _turns(world, 3);
          final events = world.watching();
          await until(() => events.isNotEmpty, what: 'the first machine');
          first = events.first;
          await _turns(world, 1);
          await until(() => events.length > 1, what: 'the turn\'s machine');
          next = events.last.machine!;
        });

        test('then the first it is given names what the agent holds.', () {
          expect(agentOf(first.machine, 5)?.memory, 6 * gib);
        });

        test('then the turn gives the agent\'s CPU, 10%.', () {
          expect(agentOf(next, 5)?.cpu, 10.0);
        });
      });
    },
  );

  group(
    'Given an app that saw chat 5\'s agent idle, then left, the agent busy half of the time and holding 6 GiB more over the three turns since,',
    () {
      late int at;
      late MachineWorld world;

      setUp(() async {
        // The turn it is, and the agent busy only from the second on.
        at = 1;
        world = await MachineWorld.start(
          vm: null,
          agents: {5: 200},
          appHere: false,
          turnsDriven: true,
          system: ScriptedReader(
            (_) => _reading(
              agentTicks: 500 * (at - 1),
              at: at,
              agentHolds: at == 1 ? 1 : 7,
            ),
          ),
        );
        final events = <MachineEvent>[];
        final app = world.machine.watch().listen(events.add);
        await until(() => events.isNotEmpty, what: 'what the app saw');
        await app.cancel();
        for (var turn = 0; turn < 3; turn++) {
          at++;
          await _turns(world, 1);
        }
      });

      group('when it comes back,', () {
        late Machine first;

        setUp(() async {
          final events = world.watching();
          await until(() => events.isNotEmpty, what: 'the first machine');
          first = events.first.machine!;
        });

        test('then the first it is given has the agent\'s 7 GiB of now.', () {
          expect(agentOf(first, 5)?.memory, 7 * gib);
        });

        test(
          'then it has no CPU of the agent\'s yet, never one of the turns no one saw.',
          () {
            expect(agentOf(first, 5)?.cpu, isNull);
          },
        );
      });
    },
  );
}

/// [count] turns of [world]'s machine, each done (mechanics only).
Future<void> _turns(MachineWorld world, int count) async {
  for (var turn = 0; turn < count; turn++) {
    world.turn();
    await world.machine.tellNow();
  }
}

/// A machine of its own, 1000 ticks of its CPUs to each turn, [at] the turn
/// it is, whose process 200 holds [agentHolds] GiB and was busy [agentTicks]
/// since it started.
SystemReading _reading({
  required int agentTicks,
  required int at,
  required double agentHolds,
}) => SystemReading(
  processes: processesOf([
    processOf(200, parent: 1, memory: agentHolds, ticks: agentTicks),
  ]),
  busy: agentTicks,
  total: 1000 * at,
  cpus: 4,
  memoryTotal: 32 * gib,
  memoryAvailable: 20 * gib,
);
