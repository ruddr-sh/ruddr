import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../roles/support/held_role_read.dart';
import '../support/executables.dart' show writeExecutable;
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/land_teams.dart';
import 'support/unit_world.dart';

/// A land's git runs outside the units' lock (S599): its units are checked
/// and its commits' start written within the lock, then its commits run
/// outside it, so every other unit's verb goes on meanwhile; from its
/// start on, its start guards it, as across a restart, so no hold or drop
/// takes a unit of it till it ends, and no move or findings either, as
/// for any land under way.
void main() {
  withServerpod(
    'A land\'s commit beside the units\' verbs',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, S80 passed in round 1, S81 in its implementer\'s hands, its patch writing s81.txt ready, '
        'and S80 landing, its commit waiting in its repository\'s pre-commit hook,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String patch;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            );
            coordinator = team.coordinator;
            implementer = team.implementer;
            await world.units.add(
              coordinator.token,
              member: world.memberNameOf(implementer),
              brief: briefOf('S81', 'Beside'),
            );
            await world.watchWith(implementer, 'unit S81 is yours');
            patch = await world.patchWriting(coordinator, {'s81.txt': 'S81\n'});
            scripts = await gatedFolder();
            writeExecutable(
              '${world.repositoryOf(coordinator)}/.git/hooks/pre-commit',
              '#!/bin/sh\n'
                  'case "\$PWD" in */.ruddr/land_*)\n'
                  '  touch $scripts/held\n'
                  '  read go < $scripts/gate\n'
                  ';; esac\n',
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await until(
              () => File('$scripts/held').existsSync(),
              what: 'S80\'s commit in its hook',
            );
          });

          group(
            'when, as the commit waits, S81\'s implementer hands it in, and you hold S80, drop it, move it first and give it back, '
            'and the hook then lets the commit go on,',
            () {
              late String done;
              late List<Object?> refusals;
              late TeamUnit landed;

              setUpAll(() async {
                // The hook lets the commit go on whatever these do, so a
                // wait that comes back ends here, not in the teardown.
                try {
                  done = await world.units
                      .done(implementer.token, 'S81', patch, '')
                      .timeout(hangAfter);
                  refusals = [
                    for (final verb in <Future<Object?> Function()>[
                      () => world.units.hold(coordinator.token, ['S80']),
                      () => world.units.drop(coordinator.token, 'S80'),
                      () => world.units.move(
                        coordinator.token,
                        'S80',
                        first: true,
                      ),
                      () => world.units.findings(
                        coordinator.token,
                        'S80',
                        'blocker: its words. meets: the owner reads them.',
                      ),
                    ])
                      switch (await failureOf(verb).timeout(hangAfter)) {
                        final AgentException refused => refused.message,
                        final other => other,
                      },
                  ];
                } finally {
                  await say(scripts, 'go');
                }
                await world.units.lands;
                landed = await world.unitOf(coordinator, 'S80');
              });

              test(
                'then S81 goes to its reviewer while S80\'s commit still waits (S599).',
                () {
                  expect(
                    done,
                    startsWith('S81 · to server-reviewer, round 1 · '),
                  );
                },
              );

              test(
                'then the hold, the drop, the move and the findings of S80 are each refused, as S80 lands now (S599).',
                () {
                  expect(refusals, [
                    'S80 lands now: hold it once its land ends',
                    'S80 lands now: drop it once its land ends',
                    'S80 lands now: only a land that waits its turn moves',
                    'S80 lands now',
                  ]);
                },
              );

              test('then S80 lands once its commit goes on (S599).', () {
                expect(landed.status, UnitStatus.landed);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S82 in its implementer\'s hands, its patch ready twice, once writing s82.txt as "first" and once as "second",',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String first;
          late String second;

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
              member: world.memberNameOf(implementer),
              brief: briefOf('S82', 'Twice'),
            );
            await world.watchWith(implementer, 'unit S82 is yours');
            first = await world.patchWriting(coordinator, {
              's82.txt': 'first\n',
            });
            second = await world.patchWriting(coordinator, {
              's82.txt': 'second\n',
            });
          });

          group('when its implementer hands it in with both at once,', () {
            late List<Object?> answers;
            late String taken;
            late TeamUnit unit;
            late String kept;
            late List<String> leftBeside;

            setUpAll(() async {
              answers = [
                for (final answer in await Future.wait([
                  failureOf(
                    () => world.units.done(implementer.token, 'S82', first, ''),
                  ),
                  failureOf(
                    () =>
                        world.units.done(implementer.token, 'S82', second, ''),
                  ),
                ]))
                  switch (answer) {
                    final AgentException refused => refused.message,
                    final other => other,
                  },
              ];
              // The patch of the hand-in that wasn't refused, as given.
              taken = await File(
                answers.first == null ? first : second,
              ).readAsString();
              unit = await world.unitOf(coordinator, 'S82');
              final folder = '${world.directory}/units/${coordinator.chatId}';
              kept = await File('$folder/S82.r1.patch').readAsString();
              leftBeside = [
                for (final entry in Directory(folder).listSync())
                  if (entry.path.endsWith('.part')) entry.path,
              ];
            });

            test(
              'then one is taken, in round 1, and the other refused, as S82 is in review by then (S599).',
              () {
                expect(
                  answers,
                  unorderedEquals([null, 'S82 is in review, round 1 now']),
                );
              },
            );

            test(
              'then S82\'s round 1 patch is the taken one, whole (S599).',
              () {
                expect([unit.round, kept], [1, taken]);
              },
            );

            test(
              'then S82\'s row holds the taken patch\'s sha256 (S599).',
              () {
                expect(
                  unit.patchSha,
                  sha256.convert(utf8.encode(taken)).toString(),
                );
              },
            );

            test(
              'then no copy of the refused one is left beside the unit\'s files (S599).',
              () {
                expect(leftBeside, isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and S84 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String patch;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final team = await passedUnit(
              world,
              'S84',
              round: 1,
              projects: '''
projects:
  app:
    branch: main
''',
            );
            coordinator = team.coordinator;
            patch = world.units.patchOf(
              await world.unitOf(coordinator, 'S84'),
              1,
            );
          });

          group(
            'when you land it by itself, held as its patch is read, and pass it to go in with the seventh part meanwhile, '
            'and the held read then goes on,',
            () {
              late Object? held;
              late TeamUnit unit;

              setUpAll(() async {
                final read = HeldRoleRead()..arm(patch);
                final delayed = failureOf(
                  () => read.run(
                    () => world.units.land(coordinator.token, [
                      'S84',
                    ], message: 'feat: Add S84'),
                  ),
                );
                try {
                  await until(
                    () => read.reached,
                    what: 'the land reading its patch',
                  );
                  await world.units
                      .passIn(
                        coordinator.token,
                        ['S84'],
                        goesInWith: 'the seventh part',
                        reader: 'server-reviewer',
                      )
                      .timeout(hangAfter);
                } finally {
                  read.release();
                }
                held = switch (await delayed.timeout(hangAfter)) {
                  final AgentException refused => refused.message,
                  final other => other,
                };
                await world.units.lands;
                unit = await world.unitOf(coordinator, 'S84');
              });

              test(
                'then its own land is refused, as its line lands it by then (S1031).',
                () {
                  expect(
                    held,
                    'S84 goes in with the seventh part: the line it was joined '
                    'into lands it, ruddr unit land --line <commit>',
                  );
                },
              );

              test('then S84 waits for its line still (S1031).', () {
                expect(
                  [unit.status, unit.goesInWith],
                  [UnitStatus.passed, 'the seventh part'],
                );
              });
            },
          );
        },
      );

      group(
        'Given a team whose S83 is fixing round 1\'s findings, and its patch writing s83.txt ready,',
        () {
          late UnitWorld world;
          late Teammate implementer;
          late Teammate reviewer;
          late Teammate coordinator;
          late String patch;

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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S83',
              round: 1,
            );
            await world.units.findings(
              reviewer.token,
              'S83',
              'blocker: The first line needs a change.',
            );
            patch = await world.patchWriting(coordinator, {
              's83.txt': 'S83\n',
            });
          });

          group(
            'when S83 is handed in, held as it reads its patch after its check, and meanwhile handed in again, which takes round 2 and gets findings, '
            'and the held read then goes on,',
            () {
              late Object? held;
              late TeamUnit unit;

              setUpAll(() async {
                // Past the read its check makes of it (S769).
                final read = HeldRoleRead()..arm(patch, passing: 1);
                final delayed = failureOf(
                  () => read.run(
                    () => world.units.done(implementer.token, 'S83', patch, ''),
                  ),
                );
                try {
                  await until(
                    () => read.reached,
                    what: 'the first hand-in reading its patch',
                  );
                  await world.units
                      .done(implementer.token, 'S83', patch, '')
                      .timeout(hangAfter);
                  await world.units.findings(
                    reviewer.token,
                    'S83',
                    'blocker: The second line needs a change. '
                        'meets: The owner reads the second line.',
                  );
                } finally {
                  read.release();
                }
                held = switch (await delayed.timeout(hangAfter)) {
                  final AgentException refused => refused.message,
                  final other => other,
                };
                unit = await world.unitOf(coordinator, 'S83');
              });

              test(
                'then the held hand-in is refused, as S83 is fixing round 2\'s findings by then (S599).',
                () {
                  expect(held, 'S83 is fixing round 2\'s findings now');
                },
              );

              test('then S83 stays fixing round 2\'s findings (S599).', () {
                expect([unit.status, unit.round], [UnitStatus.fixing, 2]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
