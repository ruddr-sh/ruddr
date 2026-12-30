import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:test/test.dart';

import '../agents/support/fake_proc.dart';
import '../hc/support/waits.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// The file watchers Linux lets an account have, 128 unless it's told otherwise
/// (S972): Ruddr counts what all its programs hold together, and tells the app
/// once they're nearly gone. Each `/proc` is made up.
void main() {
  /// What an inotify instance's descriptor links to.
  const watcher = 'anon_inode:inotify';

  test(
    'Given a Linux that lets an account have 128 file watchers, its editor holding two beside a file and an event of its own, and an agent one, '
    'when the system is read, '
    'then it holds three of 128.',
    () async {
      final proc = await FakeProc.create();
      await proc.allowsWatchers(128);
      await proc.process(
        10,
        command: ['editor'],
        holding: [
          watcher,
          '/work/atlas/notes.md',
          watcher,
          'anon_inode:[eventfd]',
        ],
      );
      await proc.process(20, holding: [watcher]);
      await proc.process(30, command: ['sleep']);

      expect(proc.reader.fileWatchers, (held: 3, most: 128));
    },
  );

  test(
    'Given a Linux that says nothing of how many file watchers an account may have, '
    'when the system is read, '
    'then none are told.',
    () async {
      final proc = await FakeProc.create();
      await proc.process(20, holding: [watcher]);

      expect(proc.reader.fileWatchers, isNull);
    },
  );

  group('Given a Linux that lets an account have 20 file watchers,', () {
    late FakeProc proc;

    /// The machine as the app reads it off the wire, once it's read.
    Future<wire.Machine> read(MachineWorld world) async {
      final events = world.watching();
      await until(
        () => events.lastOrNull?.machine?.ramTotal != null,
        what: 'the machine to be read',
      );
      return onTheWire(events.last);
    }

    Future<MachineWorld> started({DateTime Function()? now}) =>
        MachineWorld.start(
          vm: null,
          os: 'Ubuntu 24.04',
          proc: proc.root,
          meminfo: meminfoOf(total: 32, available: 20),
          now: now,
        );

    setUp(() async {
      proc = await FakeProc.create();
      await proc.allowsWatchers(20);
    });

    test(
      'when its programs hold 18, and the app reads the machine, '
      'then it\'s told 18 of 20.',
      () async {
        await proc.process(10, holding: List.filled(18, watcher));

        final machine = await read(await started());

        expect(
          [machine.fileWatchers?.held, machine.fileWatchers?.most],
          [18, 20],
        );
      },
    );

    test(
      'when its programs hold 17, and the app reads the machine, '
      'then it\'s told of none.',
      () async {
        await proc.process(10, holding: List.filled(17, watcher));

        final machine = await read(await started());

        expect(machine.fileWatchers, isNull);
      },
    );

    test(
      'when its programs hold 18, one that held 10 ends, and the app reads the machine a minute later, '
      'then it\'s told of none any more.',
      () async {
        var now = DateTime.utc(2026, 12, 29, 10);
        await proc.process(10, holding: List.filled(8, watcher));
        await proc.process(20, holding: List.filled(10, watcher));
        final world = await started(now: () => now);
        final events = world.watching();
        await until(
          () => events.lastOrNull?.machine?.fileWatchers != null,
          what: 'the app to be told of 18',
        );

        await proc.ends(20);
        now = now.add(const Duration(minutes: 1));
        await until(
          () => events.last.machine?.fileWatchers == null,
          what: 'the app to be told of room',
        );

        expect(onTheWire(events.last).fileWatchers, isNull);
      },
    );
  });
}
