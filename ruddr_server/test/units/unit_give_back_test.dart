import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A passed unit given back (S110): the coordinator's `ruddr unit
/// findings` on a passed unit that isn't landing, as after a land that
/// failed, gives it back to its member as a review's findings do, in
/// either lane; its next round goes to its reviewer, or to the
/// coordinator's gate, as any round does. One landing now is refused.
void main() {
  withServerpod(
    'A passed unit given back',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, checked by a command that fails, and S80, the server-implementer\'s, passed in round 3 by the server-reviewer, its land failed,',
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
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: echo "two tests fail"; exit 3
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 3,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
            await world.lineIn(coordinator, 'unit S80 not landed');
          });

          group(
            'when you give it back with the findings "blocker: two tests fail.",',
            () {
              late String printed;
              late List<String> line;
              late TeamUnit unit;
              late List<(UnitStepKind, String)> steps;
              late List<String> wakes;

              setUpAll(() async {
                printed = await world.units.findings(
                  coordinator.token,
                  'S80',
                  'blocker: two tests fail.',
                );
                line = await world.watchWith(
                  implementer,
                  'unit S80 findings, round 3',
                );
                unit = await world.unitOf(coordinator, 'S80');
                steps = await world.stepsOf(coordinator, 'S80');
                wakes = await world.wakesOf(coordinator);
              });

              test(
                'then it prints that they went to the server-implementer, round 3.',
                () {
                  expect(
                    printed,
                    'S80 · findings to server-implementer, round 3',
                  );
                },
              );

              test(
                'then the server-implementer is typed them at once, with the command to hand it on again.',
                () {
                  expect(line, [
                    'unit S80 findings, round 3, from coordinator · fix them, '
                        'then ruddr unit done S80 --patch <file>',
                    'blocker: two tests fail.',
                  ]);
                },
              );

              test(
                'then S80 is back with the server-implementer to fix, its findings a step by you.',
                () {
                  expect(
                    (unit.status, steps.last),
                    (UnitStatus.fixing, (UnitStepKind.findings, 'coordinator')),
                  );
                },
              );

              test(
                'then your own findings wake you for nothing, though its round is a third: only its pass and its land did.',
                () {
                  expect(wakes, [
                    startsWith('unit S80 passed, round 3'),
                    startsWith('unit S80 not landed'),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that fails, and S80, the server-implementer\'s, passed in round 1 by the server-reviewer, its land failed, given back by you with the findings "blocker: two tests fail.",',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: echo "two tests fail"; exit 3
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.endTurn(reviewer);
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
            await world.lineIn(coordinator, 'unit S80 not landed');
            await world.units.findings(
              coordinator.token,
              'S80',
              'blocker: two tests fail.',
            );
            await world.watchWith(implementer, 'unit S80 findings');
          });

          group('when the server-implementer hands it on again,', () {
            late String printed;
            late List<String> line;
            late TeamUnit unit;

            setUpAll(() async {
              printed = await world.units.done(
                implementer.token,
                'S80',
                await world.patchAdding(coordinator, 'S80 round 2'),
                '',
              );
              line = await world.watchWith(
                reviewer,
                'unit S80 to review, round 2',
              );
              unit = await world.unitOf(coordinator, 'S80');
            });

            test(
              'then it prints that it went to the server-reviewer, round 2.',
              () {
                expect(
                  printed,
                  startsWith('S80 · to server-reviewer, round 2 · sha256 '),
                );
              },
            );

            test(
              'then the server-reviewer is typed its round 2\'s line.',
              () {
                expect(line, [
                  'unit S80 to review, round 2, from server-implementer · '
                      'ruddr unit next',
                ]);
              },
            );

            test('then S80 is in review, round 2.', () {
              expect((unit.status, unit.round), (UnitStatus.review, 2));
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that fails, and L81, the light-implementer\'s, passed by you in round 1, its land failed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate light;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: echo "two tests fail"; exit 3
''');
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('L81', 'A light one'),
            );
            await world.watchWith(light, 'unit L81 is yours');
            await world.units.done(
              light.token,
              'L81',
              await world.patchAdding(coordinator, 'L81 round 1'),
              '',
            );
            await world.endTurn(light);
            await world.lineIn(coordinator, 'unit L81 done, light, round 1');
            await world.units.pass(coordinator.token, 'L81');
            await world.units.land(coordinator.token, [
              'L81',
            ], message: 'feat: Add L81\'s line');
            await world.units.lands;
            await world.lineIn(coordinator, 'unit L81 not landed');
          });

          group(
            'when you give it back with the findings "blocker: two tests fail.",',
            () {
              late List<String> line;
              late TeamUnit unit;

              setUpAll(() async {
                await world.units.findings(
                  coordinator.token,
                  'L81',
                  'blocker: two tests fail.',
                );
                line = await world.watchWith(light, 'unit L81 findings');
                unit = await world.unitOf(coordinator, 'L81');
              });

              test(
                'then the light-implementer is typed them at once, with the command to hand it on again.',
                () {
                  expect(line, [
                    'unit L81 findings, round 1, from coordinator · fix them, '
                        'then ruddr unit done L81 --patch <file>',
                    'blocker: two tests fail.',
                  ]);
                },
              );

              test('then L81 is back with the light-implementer to fix.', () {
                expect(unit.status, UnitStatus.fixing);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that fails, and L81, the light-implementer\'s, passed by you in round 1, its land failed, given back by you with the findings "blocker: two tests fail.",',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate light;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            light = await world.member(
              coordinator,
              'implementer',
              name: 'light-implementer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: echo "two tests fail"; exit 3
''');
            await world.units.add(
              coordinator.token,
              member: 'light-implementer',
              brief: briefOf('L81', 'A light one'),
            );
            await world.watchWith(light, 'unit L81 is yours');
            await world.units.done(
              light.token,
              'L81',
              await world.patchAdding(coordinator, 'L81 round 1'),
              '',
            );
            await world.endTurn(light);
            await world.lineIn(coordinator, 'unit L81 done, light, round 1');
            await world.units.pass(coordinator.token, 'L81');
            await world.units.land(coordinator.token, [
              'L81',
            ], message: 'feat: Add L81\'s line');
            await world.units.lands;
            await world.lineIn(coordinator, 'unit L81 not landed');
            await world.units.findings(
              coordinator.token,
              'L81',
              'blocker: two tests fail.',
            );
            await world.watchWith(light, 'unit L81 findings');
          });

          group('when the light-implementer hands it on again,', () {
            late List<String> wake;
            late TeamUnit unit;

            setUpAll(() async {
              await world.units.done(
                light.token,
                'L81',
                await world.patchAdding(coordinator, 'L81 round 2'),
                '',
              );
              wake = await world.lineIn(
                coordinator,
                'unit L81 done, light, round 2',
              );
              unit = await world.unitOf(coordinator, 'L81');
            });

            test(
              'then you are woken at your gate with its round 2, its patch and the calls that answer it.',
              () {
                expect(wake, [
                  'unit L81 done, light, round 2, by light-implementer · its '
                      'patch ${world.directory}/units/${coordinator.chatId}/'
                      'L81.r2.patch · sha256 ${unit.patchSha} · ruddr unit '
                      'findings L81, or unit pass L81',
                ]);
              },
            );

            test('then L81 is at your gate, round 2.', () {
              expect((unit.status, unit.round), (UnitStatus.review, 2));
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that waits for a gate, and S80 passed in round 1, its land running,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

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
            final scripts = await scratchFolder('give-back');
            final gate = await Process.run('mkfifo', ['$scripts/gate']);
            if (gate.exitCode != 0) throw StateError('${gate.stderr}');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: touch $scripts/started; read go < $scripts/gate
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await until(
              () => File('$scripts/started').existsSync(),
              within: const Duration(seconds: 30),
            );
            addTearDown(() async {
              await File('$scripts/gate').writeAsString('go\n');
              await world.units.lands;
            });
          });

          test(
            'when you give it back with findings, '
            'then it is refused: S80 lands now.',
            () async {
              final failure = await failureOf(
                () => world.units.findings(
                  coordinator.token,
                  'S80',
                  'blocker: two tests fail.',
                ),
              );

              expect(
                failure,
                agentError(AgentErrorKind.invalid, 'S80 lands now'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
