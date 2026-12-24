import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart' show briefOf;

/// A unit built over others not landed, each with a migration, once main or
/// its base gained another (S719): what it's over has its migration made
/// again under another name, so the one it follows is in the patches put on
/// before it, or in an earlier round of its base, and in no tree.
void main() {
  withServerpod(
    'A migration made again',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose tables dock, buoy, ferry and crane each have a name, at its first migration,',
        () {
          late Harbor harbor;
          late MigrationRemakes remakes;
          late String first;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
              'ferry': 'class: Ferry\ntable: ferry\nfields:\n  name: String\n',
              'crane': 'class: Crane\ntable: crane\nfields:\n  name: String\n',
            });
            remakes = await harbor.remakes();
            first = migrationsIn(harbor.committed).single;
          });

          group(
            'and S80, adding dock\'s berth, passed, S82, adding buoy\'s depth, landed since, and S81, built over S80, yours with a patch adding ferry\'s capacity whose migration follows S80\'s,',
            () {
              late LandPool pool;
              late String patch;
              late String s82;
              late List<String> own;

              setUpAll(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
                final capacity = await harbor.changing(
                  'ferry',
                  _ferryWithCapacity,
                  over: berth,
                );
                final depth = await harbor.changing('buoy', _buoyWithDepth);
                s82 = migrationsIn(depth).single;
                own = [...migrationsIn(berth), ...migrationsIn(capacity)];
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S82': depth, 'S80': berth},
                );
                patch = await pool.world.patchWriting(
                  pool.coordinator,
                  capacity,
                  over: berth,
                );
                await _landed(pool, 'S82');
                await _yours(pool, 'S81', over: 'S80');
              });

              group('when S81 is handed in with that patch,', () {
                late String handed;
                late List<String> reviewed;

                setUpAll(() async {
                  handed = await pool.world.units.done(
                    pool.implementer.token,
                    'S81',
                    patch,
                    '',
                  );
                  reviewed = await _toReview(pool, 'S81');
                });

                test('then it goes to server-reviewer.', () {
                  expect(handed.split(' · ').take(2).toList(), [
                    'S81',
                    'to server-reviewer, round 1',
                  ]);
                });

                test(
                  'then its review\'s worktree has S80\'s migration and its own made again after S82\'s, neither as its patch wrote it.',
                  () {
                    expect(
                      [
                        reviewed.take(2).toList(),
                        reviewed.length,
                        reviewed.any(own.contains),
                      ],
                      [
                        [first, s82],
                        4,
                        false,
                      ],
                    );
                  },
                );
              });
            },
          );

          group(
            'and S80, adding dock\'s berth, and S81, built over it and adding ferry\'s capacity, passed, S82, adding buoy\'s depth, landed since, and S83, built over S81, yours with a patch adding crane\'s reach whose migration follows S81\'s,',
            () {
              late LandPool pool;
              late String patch;
              late String s82;
              late List<String> own;

              setUpAll(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
                final capacity = await harbor.changing(
                  'ferry',
                  _ferryWithCapacity,
                  over: berth,
                );
                final both = {...berth, ...capacity};
                final reach = await harbor.changing(
                  'crane',
                  'class: Crane\ntable: crane\nfields:\n'
                      '  name: String\n  reach: int?\n',
                  over: both,
                );
                final depth = await harbor.changing('buoy', _buoyWithDepth);
                s82 = migrationsIn(depth).single;
                own = [
                  for (final files in [berth, capacity, reach])
                    ...migrationsIn(files),
                ];
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S82': depth, 'S80': berth},
                );
                await _passedOver(pool, 'S81', capacity, over: ('S80', berth));
                patch = await pool.world.patchWriting(
                  pool.coordinator,
                  reach,
                  over: both,
                );
                await _landed(pool, 'S82');
                await _yours(pool, 'S83', over: 'S81');
              });

              test(
                'when S83 is handed in with that patch, '
                'then its review\'s worktree has the three units\' migrations made again after S82\'s, none as its patch wrote it.',
                () async {
                  await pool.world.units.done(
                    pool.implementer.token,
                    'S83',
                    patch,
                    '',
                  );
                  final reviewed = await _toReview(pool, 'S83');

                  expect(
                    [
                      reviewed.take(2).toList(),
                      reviewed.length,
                      reviewed.any(own.contains),
                    ],
                    [
                      [first, s82],
                      5,
                      false,
                    ],
                  );
                },
              );
            },
          );

          group(
            'and S80, adding dock\'s berth, and S81, built over it and adding ferry\'s capacity, passed while main held harbor\'s first migration alone, and S82, adding buoy\'s depth, landed since,',
            () {
              late LandPool pool;
              late String s82;

              setUp(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
                final capacity = await harbor.changing(
                  'ferry',
                  _ferryWithCapacity,
                  over: berth,
                );
                final depth = await harbor.changing('buoy', _buoyWithDepth);
                s82 = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S82': depth, 'S80': berth},
                );
                await _passedOver(pool, 'S81', capacity, over: ('S80', berth));
                await _landed(pool, 'S82');
              });

              test(
                'when you land S80 and S81 in one call, '
                'then main has both their migrations made again after S82\'s, and Serverpod finds nothing left to make.',
                () async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S80', 'S81'],
                    message: 'feat: Add S80\nfeat: Add S81',
                  );
                  await pool.world.units.lands;
                  final main = await pool.onMain(Harbor.sources);
                  final landed = registryIn(main[_registry]!);

                  expect(
                    [
                      landed.take(2).toList(),
                      landed.length,
                      await harbor.madeOver(main),
                    ],
                    [
                      [first, s82],
                      4,
                      null,
                    ],
                  );
                },
              );

              test(
                'when you land S80 alone, and then S81, '
                'then main has both their migrations made again after S82\'s, and Serverpod finds nothing left to make.',
                () async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S80'],
                    message: 'feat: Add S80',
                    alone: true,
                  );
                  await pool.world.units.lands;
                  await pool.land('S81');
                  await pool.world.units.lands;
                  final main = await pool.onMain(Harbor.sources);
                  final landed = registryIn(main[_registry]!);

                  expect(
                    [
                      landed.take(2).toList(),
                      landed.length,
                      await harbor.madeOver(main),
                    ],
                    [
                      [first, s82],
                      4,
                      null,
                    ],
                  );
                },
              );
            },
          );

          group(
            'and S80, adding dock\'s berth, passed, S82, adding buoy\'s depth, landed since, and S81, built over S80 and adding ferry\'s capacity, its migration following S80\'s, passed after that with its reviewer\'s tests patch, which adds harbor_server/test/ferry_test.dart,',
            () {
              late LandPool pool;
              late String s82;

              setUp(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
                final capacity = await harbor.changing(
                  'ferry',
                  _ferryWithCapacity,
                  over: berth,
                );
                final depth = await harbor.changing('buoy', _buoyWithDepth);
                s82 = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S82': depth, 'S80': berth},
                );
                await _landed(pool, 'S82');
                await _passedOver(
                  pool,
                  'S81',
                  capacity,
                  over: ('S80', berth),
                  tests: {
                    'harbor_server/test/ferry_test.dart': 'void main() {}\n',
                  },
                );
              });

              test(
                'when you land S80 and S81 in one call, '
                'then main has both their migrations made again after S82\'s, and Serverpod finds nothing left to make.',
                () async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S80', 'S81'],
                    message: 'feat: Add S80\nfeat: Add S81',
                  );
                  await pool.world.units.lands;
                  final main = await pool.onMain(Harbor.sources);
                  final landed = registryIn(main[_registry]!);

                  expect(
                    [
                      landed.take(2).toList(),
                      landed.length,
                      await harbor.madeOver(main),
                    ],
                    [
                      [first, s82],
                      4,
                      null,
                    ],
                  );
                },
              );

              test(
                'when you land S80 alone, and then S81, '
                'then main has both their migrations made again after S82\'s, and Serverpod finds nothing left to make.',
                () async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S80'],
                    message: 'feat: Add S80',
                    alone: true,
                  );
                  await pool.world.units.lands;
                  await pool.land('S81');
                  await pool.world.units.lands;
                  final main = await pool.onMain(Harbor.sources);
                  final landed = registryIn(main[_registry]!);

                  expect(
                    [
                      landed.take(2).toList(),
                      landed.length,
                      await harbor.madeOver(main),
                    ],
                    [
                      [first, s82],
                      4,
                      null,
                    ],
                  );
                },
              );
            },
          );

          group(
            'and S80, whose round 1 added dock\'s berth as text and whose round 2, passed, adds it as a number with another migration, and S81, built over S80, yours with a patch adding ferry\'s capacity whose migration follows round 1\'s,',
            () {
              late LandPool pool;
              late String patch;
              late String second;

              setUpAll(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
                final numbered = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: int?\n',
                );
                final capacity = await harbor.changing(
                  'ferry',
                  _ferryWithCapacity,
                  over: berth,
                );
                second = migrationsIn(numbered).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: const {},
                );
                await _yours(pool, 'S80');
                await pool.world.units.done(
                  pool.implementer.token,
                  'S80',
                  await pool.world.patchWriting(pool.coordinator, berth),
                  '',
                );
                await _toReview(pool, 'S80');
                await pool.world.units.findings(
                  pool.reviewer.token,
                  'S80',
                  'blocker: a berth is a number.',
                );
                await pool.world.endTurn(pool.reviewer);
                await pool.world.watchWith(
                  pool.implementer,
                  'unit S80 findings, round 1',
                );
                await pool.passedAgain('S80', numbered);
                patch = await pool.world.patchWriting(
                  pool.coordinator,
                  capacity,
                  over: berth,
                );
                await _yours(pool, 'S81', over: 'S80');
              });

              test(
                'when S81 is handed in with that patch, '
                'then its review\'s worktree has its migration made again after round 2\'s.',
                () async {
                  await pool.world.units.done(
                    pool.implementer.token,
                    'S81',
                    patch,
                    '',
                  );
                  final reviewed = await _toReview(pool, 'S81');

                  expect(
                    [reviewed.take(2).toList(), reviewed.length],
                    [
                      [first, second],
                      3,
                    ],
                  );
                },
              );
            },
          );

          group(
            'and S80, writing a note with no migration, passed, S82, adding buoy\'s depth, landed since, and S81, built over S80, yours with a patch adding ferry\'s capacity whose migration follows harbor\'s first,',
            () {
              late LandPool pool;
              late String patch;
              late String s82;

              setUpAll(() async {
                const note = {'harbor_server/NOTES.md': 'Moor by the stern.\n'};
                final capacity = await harbor.changing(
                  'ferry',
                  _ferryWithCapacity,
                );
                final depth = await harbor.changing('buoy', _buoyWithDepth);
                s82 = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S82': depth, 'S80': note},
                );
                patch = await pool.world.patchWriting(
                  pool.coordinator,
                  capacity,
                  over: note,
                );
                await _landed(pool, 'S82');
                await _yours(pool, 'S81', over: 'S80');
              });

              test(
                'when S81 is handed in with that patch, '
                'then its review\'s worktree has its migration alone made again after S82\'s.',
                () async {
                  await pool.world.units.done(
                    pool.implementer.token,
                    'S81',
                    patch,
                    '',
                  );
                  final reviewed = await _toReview(pool, 'S81');

                  expect(
                    [reviewed.take(2).toList(), reviewed.length],
                    [
                      [first, s82],
                      3,
                    ],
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

const _registry = 'harbor_server/migrations/migration_registry.txt';

const _dockWithBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';

const _buoyWithDepth =
    'class: Buoy\ntable: buoy\nfields:\n  name: String\n  depth: int?\n';

const _ferryWithCapacity =
    'class: Ferry\ntable: ferry\nfields:\n  name: String\n  capacity: int?\n';

/// Lands unit [name], and has each member rest from its ask to remove its
/// trees (mechanics only).
Future<void> _landed(LandPool pool, String name) async {
  await pool.land(name);
  await pool.untilLanded(name);
  await pool.world.units.lands;
  for (final member in [pool.implementer, pool.reviewer]) {
    await pool.world.watchWith(member, '$name landed as');
    await pool.world.endTurn(member);
  }
}

/// Adds unit [name], built over [over] when given, for server-implementer,
/// and waits for its line (mechanics only).
Future<void> _yours(LandPool pool, String name, {String? over}) async {
  await pool.world.units.add(
    pool.coordinator.token,
    member: 'server-implementer',
    brief: briefOf(name, 'Reviewed'),
    over: over,
  );
  await pool.world.watchWith(pool.implementer, 'unit $name is yours');
}

/// Unit [name] passed after its one round, writing [files], built over the
/// unit [over] names, on the files that one writes, with a tests patch of its
/// reviewer's that writes [tests], when given (mechanics only).
Future<void> _passedOver(
  LandPool pool,
  String name,
  Map<String, String> files, {
  required (String, Map<String, String>) over,
  Map<String, String>? tests,
}) async => pool.world.passedWith(
  pool.coordinator,
  pool.implementer,
  pool.reviewer,
  name,
  await pool.world.patchWriting(pool.coordinator, files, over: over.$2),
  over: over.$1,
  tests: tests == null
      ? null
      : await pool.world.patchWriting(pool.coordinator, tests),
);

/// Ends server-implementer's turn, waits for unit [name]'s first review to
/// be handed on, and returns the migrations its worktree's registry lists
/// (mechanics only).
Future<List<String>> _toReview(LandPool pool, String name) async {
  await pool.world.endTurn(pool.implementer);
  await pool.world.lineIn(pool.reviewer, 'unit $name to review, round 1');
  final review = await pool.world.units.worktrees.pathOf(
    pool.repository,
    name,
  );
  return registryIn(await File('$review/$_registry').readAsString());
}
