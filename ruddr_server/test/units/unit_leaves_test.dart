import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// Nothing put off without its unit (S373; checks.md, check 2): a done's
/// or a pass's `Leaves:` line names what it leaves for later and the unit
/// of its team that takes it, any but a dropped one, a landed one too,
/// which took it already (L474); `Leaves: none` leaves nothing. The done
/// and the pass refuse a line that names none, and the land refuses a
/// unit whose done's or pass's line names none now, saying why, as it's
/// queued. A drop writes what becomes of what's left to its unit into those
/// lines (S721; unit_drop_left_test.dart), so only a line kept from before
/// it can name a dropped one alone.
void main() {
  withServerpod(
    'What a unit leaves',
    (sessionBuilder, _) {
      group(
        "Given a team whose project app lands on main, its check passing, S80 assigned to its server-implementer to write s80.txt, "
        'and S81 held and S79 landed in its queue,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late String patch;

          setUp(() async {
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
            await File(world.teamYaml).writeAsString(
              "$quietTeam\nprojects:\n  app:\n    branch: main\n    check: 'true'\n",
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'The desktop half'),
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', "The phone's half"),
              hold: true,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'Built before'),
              hold: true,
            );
            await world.units.landed(coordinator.chatId, ['S79']);
            // Its land asks its reviewer to remove what it made: that turn
            // ends before S80's review comes (mechanics only).
            await world.watchWith(reviewer, 'S79 landed');
            await world.endTurn(reviewer);
            await world.watchWith(implementer, 'unit S80 is yours');
            patch = await world.patchWriting(coordinator, {
              's80.txt': 'S80\n',
            });
          });

          /// Hands S80's round 1 in with [note], and has its reviewer pass
          /// it with [passNote], each resting after (mechanics only).
          Future<void> passed(String note, {String passNote = ''}) async {
            await world.units.done(implementer.token, 'S80', patch, note);
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S80 to review, round 1');
            await world.units.pass(reviewer.token, 'S80', note: passNote);
            await world.endTurn(reviewer);
          }

          test(
            "when S80's done says Leaves: the phone's half, S81, its reviewer passes it and you land it, "
            'then S80 lands.',
            () async {
              await passed("done: S80 ready\nLeaves: the phone's half, S81");
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: The desktop half');
              await world.units.lands;

              final unit = await world.unitOf(coordinator, 'S80');

              expect(unit.status, UnitStatus.landed);
            },
          );

          test(
            "when S80's done says Leaves: the phone's half, naming no unit, "
            'then the done is refused, saying what S80 leaves to no unit, and S80 stays in hand.',
            () async {
              final failure = await failureOf(
                () => world.units.done(
                  implementer.token,
                  'S80',
                  patch,
                  "done: S80 ready\n- Leaves: the phone's half",
                ),
              );
              final unit = await world.unitOf(coordinator, 'S80');

              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'S80 leaves "the phone\'s half" to no unit of the team: '
                      'name the unit that takes it, or ask for one with '
                      'ruddr unit ask S80; Leaves: none when nothing is left',
                ),
              );
              expect(unit.status, UnitStatus.working);
            },
          );

          test(
            "when S80's done says Leaves: the rest, S79, which landed, "
            'then it goes to its reviewer: S79 took the rest (L474).',
            () async {
              final printed = await world.units.done(
                implementer.token,
                'S80',
                patch,
                'done: S80 ready\nLeaves: the rest, S79',
              );

              expect(printed, startsWith('S80 · to server-reviewer, round 1'));
            },
          );

          test(
            "when S80's done says Leaves: the rest, S80, its own name, "
            'then the done is refused, saying what S80 leaves to no unit.',
            () async {
              final failure = await failureOf(
                () => world.units.done(
                  implementer.token,
                  'S80',
                  patch,
                  'Leaves: the rest, S80',
                ),
              );

              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  startsWith(
                    'S80 leaves "the rest, S80" to no unit of the team:',
                  ),
                ),
              );
            },
          );

          test(
            "when S80's done says Leaves: none, "
            'then it goes to its reviewer.',
            () async {
              final printed = await world.units.done(
                implementer.token,
                'S80',
                patch,
                'done: S80 ready\nLeaves: none',
              );

              expect(printed, startsWith('S80 · to server-reviewer, round 1'));
            },
          );

          group(
            "and S80's reviewer has its done saying Leaves: none,",
            () {
              setUp(() async {
                await world.units.done(
                  implementer.token,
                  'S80',
                  patch,
                  'Leaves: none',
                );
                await world.endTurn(implementer);
                await world.watchWith(reviewer, 'unit S80 to review, round 1');
              });

              test(
                'when the reviewer passes S80 with Leaves: the edge on a slow disk, naming no unit, '
                'then the pass is refused, saying what S80 leaves to no unit, and S80 stays in review.',
                () async {
                  final failure = await failureOf(
                    () => world.units.pass(
                      reviewer.token,
                      'S80',
                      note: 'nit: a comment.\nLeaves: the edge on a slow disk',
                    ),
                  );
                  final unit = await world.unitOf(coordinator, 'S80');

                  expect(
                    failure,
                    isA<AgentException>().having(
                      (error) => error.message,
                      'message',
                      'S80 leaves "the edge on a slow disk" to no unit of the '
                          'team: name the unit that takes it, one of the '
                          'team\'s not dropped; Leaves: none when nothing is '
                          'left',
                    ),
                  );
                  expect(unit.status, UnitStatus.review);
                },
              );
            },
          );

          group(
            "and S80 passed with its done saying Leaves: the phone's half, S81, and S81 was dropped before a drop looked at such lines,",
            () {
              setUp(() async {
                await passed('Leaves: none');
                await world.units.drop(coordinator.token, 'S81');
                await world.doneNoted(
                  coordinator,
                  'S80',
                  "Leaves: the phone's half, S81",
                );
              });

              test(
                'when you land S80, '
                'then the land is refused, saying what S80 leaves to no unit, and S80 stays passed.',
                () async {
                  final failure = await failureOf(
                    () => world.units.land(coordinator.token, [
                      'S80',
                    ], message: 'feat: The desktop half'),
                  );
                  final unit = await world.unitOf(coordinator, 'S80');

                  expect(
                    failure,
                    isA<AgentException>().having(
                      (error) => error.message,
                      'message',
                      'S80 leaves "the phone\'s half, S81" to no unit of the '
                          'team: add the unit that takes it, then give S80 '
                          "back for a done that names it: ruddr unit findings "
                          "S80 <<'MD'",
                    ),
                  );
                  expect(unit.status, UnitStatus.passed);
                },
              );
            },
          );

          group(
            "and S80 passed with its done saying Leaves: the phone's half, S81, and S81 landed since,",
            () {
              setUp(() async {
                await passed("Leaves: the phone's half, S81");
                await world.units.landed(coordinator.chatId, ['S81']);
              });

              test(
                'when you land S80, '
                'then S80 lands, its commit on main with s80.txt: S81 took the phone\'s half (L474).',
                () async {
                  await world.units.land(coordinator.token, [
                    'S80',
                  ], message: 'feat: The desktop half');
                  await world.units.lands;

                  final unit = await world.unitOf(coordinator, 'S80');
                  final paths = await world.git(
                    world.repositoryOf(coordinator),
                    ['ls-tree', '--name-only', 'main'],
                  );

                  expect(
                    (unit.status, paths.split('\n').contains('s80.txt')),
                    (UnitStatus.landed, true),
                  );
                },
              );
            },
          );

          group(
            "and S80 passed with its done saying Leaves: the phone's half, S81, and its land queued, its check held at a gate,",
            () {
              late String gates;

              setUp(() async {
                gates = await gatedFolder();
                await File(world.teamYaml).writeAsString(
                  '$quietTeam\nprojects:\n  app:\n    branch: main\n'
                  "    check: '${gatedCheck(gates, passingWord: 'pass', failureExit: 3)}'\n",
                );
                await passed("Leaves: the phone's half, S81");
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: The desktop half');
                await untilChecking(gates);
              });

              test(
                'when you drop S81 as unbuilt while the check runs, and the check passes, '
                'then S80 lands, and main holds s80.txt (S721).',
                () async {
                  await world.units.drop(
                    coordinator.token,
                    'S81',
                    unbuilt: true,
                  );
                  await say(gates, 'pass');
                  await world.units.lands;

                  final unit = await world.unitOf(coordinator, 'S80');
                  final paths = await world.git(
                    world.repositoryOf(coordinator),
                    ['ls-tree', '--name-only', 'main'],
                  );

                  expect(
                    (unit.status, paths.split('\n').contains('s80.txt')),
                    (UnitStatus.landed, true),
                  );
                },
              );
            },
          );

          group(
            'and the reviewer passed S80 with Leaves: the edge on a slow disk, S81, and S81 was dropped before a drop looked at such lines,',
            () {
              setUp(() async {
                await passed('Leaves: none', passNote: 'Leaves: none');
                await world.units.drop(coordinator.token, 'S81');
                await world.doneNoted(
                  coordinator,
                  'S80',
                  'Leaves: the edge on a slow disk, S81',
                  kind: UnitStepKind.passed,
                );
              });

              test(
                'when you land S80, '
                "then the land is refused, saying what S80's pass leaves to no unit.",
                () async {
                  final failure = await failureOf(
                    () => world.units.land(coordinator.token, [
                      'S80',
                    ], message: 'feat: The desktop half'),
                  );

                  expect(
                    failure,
                    isA<AgentException>().having(
                      (error) => error.message,
                      'message',
                      startsWith(
                        'S80 leaves "the edge on a slow disk, S81" to no unit of '
                        'the team:',
                      ),
                    ),
                  );
                },
              );
            },
          );

          group(
            "and S80 passed with a done saying Leaves: the phone's half, naming no unit, saved before Leaves: was checked,",
            () {
              setUp(() async {
                await passed('Leaves: none');
                await world.doneNoted(
                  coordinator,
                  'S80',
                  "Leaves: the phone's half",
                );
              });

              test(
                'when you land S80, '
                'then the land is refused, saying what S80 leaves to no unit.',
                () async {
                  final failure = await failureOf(
                    () => world.units.land(coordinator.token, [
                      'S80',
                    ], message: 'feat: The desktop half'),
                  );

                  expect(
                    failure,
                    isA<AgentException>().having(
                      (error) => error.message,
                      'message',
                      startsWith(
                        'S80 leaves "the phone\'s half" to no unit of the team:',
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
