import 'dart:io';

import 'package:ruddr_server/src/machine/machine_adds.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/stand_in_installs.dart';

/// The installer each system runs (S580; startup.md, The first minutes):
/// the makers' own scripts, as the list Ruddr ships names them
/// (`config/installers`), the one install.sh offers from too, each run in
/// your login shell. Here that shell is the test's, which keeps what it's
/// asked to run and runs none of it.
void main() {
  /// The list Ruddr ships.
  final shipped = File('config/installers').absolute.path;

  /// Each maker's own script, as its documentation gives it.
  const makers = [
    'curl -fsSL https://releases.herdr.dev/core/install.sh | sh',
    'curl -fsSL https://claude.ai/install.sh | bash',
    'curl -fsSL https://chatgpt.com/codex/install.sh | sh',
    'curl -fsSL https://x.ai/cli/unified/install.sh | bash',
    'curl -fsSL https://antigravity.google/cli/install.sh | bash',
  ];

  /// Adds hc, then each agent, waiting for each to end (mechanics only).
  Future<void> addEach(MachineAdds adds) async {
    for (final what in ['hc', 'claude', 'codex', 'grok', 'agy']) {
      await adds.add(what);
      await until(
        () => adds.adding?.failed != null,
        what: '$what\'s add to end',
      );
    }
  }

  group(
    'Given Linux with none of hc, Claude, Codex, Grok and Antigravity, the list Ruddr ships, and a login shell that runs nothing it\'s asked,',
    () {
      late InstallWorld world;

      setUpAll(() async {
        world = await InstallWorld.make(recording: true);
        final adds = world.adds(await world.machine(), list: shipped);
        await addEach(adds);
      });

      test(
        'when each is added in turn, then it\'s asked to run each maker\'s own script, as its documentation gives it.',
        () {
          expect(world.asked, makers);
        },
      );
    },
  );

  group(
    'Given WSL with none of hc, Claude, Codex, Grok and Antigravity, the list Ruddr ships, and a login shell that runs nothing it\'s asked,',
    () {
      late InstallWorld world;
      late ThisMachine machine;

      setUpAll(() async {
        world = await InstallWorld.make(recording: true);
        await world.inWsl();
        machine = await world.machine();
        await addEach(world.adds(machine, list: shipped));
      });

      test(
        'when each is added in turn, then it\'s asked to run each maker\'s own script for Linux, in WSL.',
        () {
          expect([machine.vm, world.asked], ['WSL', makers]);
        },
      );
    },
  );

  group(
    'Given macOS with none of hc, Claude, Codex, Grok and Antigravity, the list Ruddr ships, and a login shell that runs nothing it\'s asked,',
    () {
      late InstallWorld world;

      setUpAll(() async {
        world = await InstallWorld.make(recording: true);
        final adds = world.adds(
          await world.machine(os: MachineOs.macOS),
          list: shipped,
        );
        await addEach(adds);
      });

      test(
        'when each is added in turn, then it\'s asked to run each maker\'s own script, the same as on Linux.',
        () {
          expect(world.asked, makers);
        },
      );
    },
  );
}
