import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_holders.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/processes.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// What the units tell Machine (S163; machine.md, An agent's parts, Server
/// and hc's parts): the unit each member has in hand, which its tests and
/// builds name, and each land's runs, which the server's Land checks hold
/// by its units, as Machine reads this system's own processes.
void main() {
  withServerpod('What the units tell Machine', (sessionBuilder, _) {
    group(
      'Given a team whose project app lands on main, checked by `flutter test`, a script of its own that waits until it is let go, and S80 passed, with Machine reading this system, the server\'s own process the test\'s,',
      () {
        late UnitWorld world;
        late MachineWorld machine;
        late Teammate coordinator;
        late String scripts;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          final implementer = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          final reviewer = await world.member(
            coordinator,
            'reviewer',
            name: 'server-reviewer',
          );
          scripts = await scratchFolder('land');
          final gate = await Process.run('mkfifo', ['$scripts/gate']);
          if (gate.exitCode != 0) throw StateError('${gate.stderr}');
          final flutter = File('$scripts/flutter');
          await flutter.writeAsString(
            '#!/bin/sh\ntouch "$scripts/started"\nread go < "$scripts/gate"\n',
          );
          await Process.run('chmod', ['+x', flutter.path]);
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: $scripts/flutter test
''');
          await world.inReview(
            coordinator,
            implementer,
            reviewer,
            'S80',
            round: 1,
          );
          await world.units.pass(reviewer.token, 'S80');
          machine = await MachineWorld.start(
            vm: null,
            proc: '/proc',
            serverPid: pid,
            every: const Duration(milliseconds: 200),
            known: () => MachineKnown(lands: world.units.landRuns),
          );
        });

        group(
          'when you land it, and the app watches the machine while its check runs, then lets it go,',
          () {
            late MachinePart lands;
            late Map<String, ({List<String> units, String command})> after;

            setUpAll(() async {
              final events = machine.watching();
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              try {
                await until(
                  () => File('$scripts/started').existsSync(),
                  within: const Duration(seconds: 30),
                );
                MachinePart? checking() => partOf(
                  holderOf(
                    events.lastOrNull?.machine,
                    MachineHolderKind.server,
                    inVm: false,
                  ),
                  MachinePartKind.landChecks,
                );
                // A reading taken whole once its flutter runs: the second
                // to come after.
                final seen = events.length;
                await until(
                  () => events.length > seen + 1 && checking() != null,
                  within: const Duration(seconds: 30),
                );
                lands = checking()!;
              } finally {
                // Its check goes on, whatever was read, once it waits.
                if (File('$scripts/started').existsSync()) {
                  await File('$scripts/gate').writeAsString('go\n');
                }
              }
              await world.units.lands;
              after = world.units.landRuns;
            });

            test(
              "then the server's Land checks hold its check, and read S80 · flutter test.",
              () {
                expect(factOf(lands), {
                  'units': ['S80'],
                  'commands': ['flutter test'],
                });
              },
            );

            test('then, once it ends, the units tell of no land running.', () {
              expect(after, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a team whose member server-implementer is handed S80, its reviewer server-reviewer,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          implementer = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(
            coordinator,
            'reviewer',
            name: 'server-reviewer',
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S80', 'Machine reads its unit'),
          );
          await world.watchWith(implementer, 'unit S80 is yours');
        });

        test(
          "when Machine asks which unit each chat has in hand, then server-implementer's is S80, and its coordinator's none.",
          () {
            expect(
              [
                world.units.inHandOf(implementer.chatId),
                world.units.inHandOf(coordinator.chatId),
              ],
              ['S80', null],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
