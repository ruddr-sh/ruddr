import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/generated_pool.dart' show restedFrom, starts;
import 'support/harbor.dart';
import 'support/land_pool.dart';

/// A unit whose migration a person merged in by hand among main's (S769):
/// its registry's lines merge, so git finds no conflict, yet it isn't the
/// last by its name, the order Serverpod reads them in, and a new database,
/// made from the last one's definition, would have none of its columns. It's
/// made again as one whose registry conflicts is (S496;
/// land_migration_remake_test.dart). One a person wrote SQL in goes back
/// (unit_done_migration_refused_test.dart).
void main() {
  withServerpod(
    'A migration out of its place',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose tables dock, buoy and ferry each have a name, at its first migration, '
        'and three made after it, in this order: of dock\'s berth, over the first, of buoy\'s depth, over the first too, and of ferry\'s capacity, over berth\'s,',
        () {
          late Harbor harbor;
          late MigrationRemakes remakes;
          late Map<String, String> berth;
          late Map<String, String> depth;
          late Map<String, String> capacity;
          late String first;
          late String berths;
          late String depths;
          late String capacitys;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
              'ferry': 'class: Ferry\ntable: ferry\nfields:\n  name: String\n',
            });
            remakes = await harbor.remakes();
            berth = await harbor.changing(
              'dock',
              'class: Dock\ntable: dock\nfields:\n'
                  '  name: String\n  berth: String?\n',
            );
            depth = await harbor.changing(
              'buoy',
              'class: Buoy\ntable: buoy\nfields:\n'
                  '  name: String\n  depth: int?\n',
            );
            capacity = await harbor.changing(
              'ferry',
              'class: Ferry\ntable: ferry\nfields:\n'
                  '  name: String\n  capacity: int?\n',
              over: berth,
            );
            first = migrationsIn(harbor.committed).single;
            berths = migrationsIn(berth).single;
            depths = migrationsIn(depth).single;
            capacitys = migrationsIn(capacity).single;
          });

          /// S81, server-implementer's, handed in with a patch that writes
          /// [writing] on main, which holds [main], in a team that lands on
          /// it: its reviewer's line, and the migrations its review
          /// worktree's registry lists.
          Future<({LandPool pool, String line, List<String> reviewed})>
          handedIn({
            required Map<String, String> main,
            required Map<String, String> writing,
          }) async {
            final pool = await LandPool.start(
              sessionBuilder,
              remakes: remakes,
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: main,
              passed: const {},
            );
            await starts(pool, 'S81');
            await pool.world.units.done(
              pool.implementer.token,
              'S81',
              await pool.world.patchWriting(pool.coordinator, writing),
              '',
            );
            await pool.world.endTurn(pool.implementer);
            final line = await pool.world.lineIn(
              pool.reviewer,
              'unit S81 to review, round 1',
            );
            final review = await pool.world.units.worktrees.pathOf(
              pool.repository,
              'S81',
            );
            return (
              pool: pool,
              line: line.single,
              reviewed: registryIn(
                await File('$review/$_registry').readAsString(),
              ),
            );
          }

          group(
            'and main at the first and depth\'s, '
            'when S81, adding dock\'s berth, its migration put between main\'s two by hand, is handed in,',
            () {
              late LandPool pool;
              late String line;
              late List<String> reviewed;

              setUpAll(() async {
                (:pool, :line, :reviewed) = await handedIn(
                  main: {...harbor.committed, ...depth},
                  writing: {
                    ...berth,
                    ...harbor.registryByHand([first, berths, depths]),
                  },
                );
              });

              test(
                'then its reviewer is told its migration was made again, after main\'s last.',
                () {
                  expect(
                    line,
                    'unit S81 to review, round 1, from server-implementer '
                    '· its migration made again as ${reviewed.last}, after '
                    '$depths · ruddr unit next',
                  );
                },
              );

              test(
                'then its review worktree has main\'s two and the one made again after them, its own gone.',
                () {
                  expect(
                    [reviewed.take(2).toList(), reviewed.length],
                    [
                      [first, depths],
                      3,
                    ],
                  );
                  expect(reviewed.last, isNot(berths));
                },
              );

              group('and it passes and lands,', () {
                late List<String> landed;
                late String definition;
                late String? nextMigration;

                setUpAll(() async {
                  await pool.world.units.pass(pool.reviewer.token, 'S81');
                  await pool.world.endTurn(pool.reviewer);
                  await pool.land('S81');
                  await restedFrom(pool, 'S81');
                  final files = await pool.onMain(Harbor.sources);
                  landed = registryIn(files[_registry]!);
                  definition =
                      files['harbor_server/migrations/${landed.last}/'
                          'definition.json']!;
                  nextMigration = await harbor.madeOver(files);
                });

                test(
                  'then main has its own two and one made again after them.',
                  () {
                    expect(
                      [landed.take(2).toList(), landed.length],
                      [
                        [first, depths],
                        3,
                      ],
                    );
                    expect(landed.last, isNot(berths));
                  },
                );

                test(
                  'then main\'s last, which a new database is made from, has dock\'s berth and buoy\'s depth.',
                  () {
                    expect(
                      [
                        columnsOf(definition, 'dock'),
                        columnsOf(definition, 'buoy'),
                      ],
                      [
                        ['id', 'name', 'berth'],
                        ['id', 'name', 'depth'],
                      ],
                    );
                  },
                );

                test('then Serverpod finds nothing left to make on main.', () {
                  expect(nextMigration, isNull);
                });
              });
            },
          );

          group(
            'and main at the first and depth\'s, '
            'when S81, adding dock\'s berth, its migration put after main\'s two by hand, though it was made before the second, is handed in,',
            () {
              late List<String> reviewed;

              setUpAll(() async {
                (pool: _, line: _, :reviewed) = await handedIn(
                  main: {...harbor.committed, ...depth},
                  writing: {
                    ...berth,
                    ...harbor.registryByHand([first, depths, berths]),
                  },
                );
              });

              test(
                'then its review worktree has main\'s two and the one made again after them, its own gone.',
                () {
                  expect(
                    [reviewed.take(2).toList(), reviewed.length],
                    [
                      [first, depths],
                      3,
                    ],
                  );
                  expect(reviewed.last, isNot(berths));
                },
              );
            },
          );

          group(
            'and main at the first, berth\'s and capacity\'s, '
            'when S81, adding buoy\'s depth, its migration put by hand after berth\'s, which it was not made over, is handed in,',
            () {
              late List<String> reviewed;

              setUpAll(() async {
                (pool: _, line: _, :reviewed) = await handedIn(
                  main: {...harbor.committed, ...berth, ...capacity},
                  writing: {
                    ...depth,
                    ...harbor.registryByHand([
                      first,
                      berths,
                      depths,
                      capacitys,
                    ]),
                  },
                );
              });

              test(
                'then its review worktree has main\'s three and the one made again after them, its own never taken for a person\'s.',
                () {
                  expect(
                    [reviewed.take(3).toList(), reviewed.length],
                    [
                      [first, berths, capacitys],
                      4,
                    ],
                  );
                  expect(reviewed.last, isNot(depths));
                },
              );
            },
          );

          group(
            'and main at the first and depth\'s, '
            'when S81 is handed in with two migrations, of dock\'s berth, put between main\'s two by hand, and of ferry\'s capacity, which Serverpod made over depth\'s, the last there,',
            () {
              late String capacityOverDepth;
              late List<String> reviewed;
              late String definition;

              setUpAll(() async {
                final after = await harbor.changing(
                  'ferry',
                  'class: Ferry\ntable: ferry\nfields:\n'
                      '  name: String\n  capacity: int?\n',
                  over: {
                    ...berth,
                    ...depth,
                    ...harbor.registryByHand([first, berths, depths]),
                  },
                );
                capacityOverDepth = migrationsIn(after).single;
                final LandPool pool;
                (:pool, line: _, :reviewed) = await handedIn(
                  main: {...harbor.committed, ...depth},
                  writing: {...berth, ...after},
                );
                final review = await pool.world.units.worktrees.pathOf(
                  pool.repository,
                  'S81',
                );
                definition = await File(
                  '$review/harbor_server/migrations/${reviewed.last}/'
                  'definition.json',
                ).readAsString();
              });

              test(
                'then its review worktree has main\'s two and one made again after them, its own two gone, neither taken for a person\'s.',
                () {
                  expect(
                    [reviewed.take(2).toList(), reviewed.length],
                    [
                      [first, depths],
                      3,
                    ],
                  );
                  expect(
                    [berths, capacityOverDepth],
                    isNot(contains(reviewed.last)),
                  );
                },
              );

              test(
                'then the one made again has dock\'s berth, buoy\'s depth and ferry\'s capacity.',
                () {
                  expect(
                    [
                      columnsOf(definition, 'dock'),
                      columnsOf(definition, 'buoy'),
                      columnsOf(definition, 'ferry'),
                    ],
                    [
                      ['id', 'name', 'berth'],
                      ['id', 'name', 'depth'],
                      ['id', 'name', 'capacity'],
                    ],
                  );
                },
              );
            },
          );

          group(
            'and main at the first and berth\'s, '
            'when S81, adding ferry\'s capacity, its migration already the last, is handed in,',
            () {
              late String line;
              late List<String> reviewed;

              setUpAll(() async {
                (pool: _, :line, :reviewed) = await handedIn(
                  main: {...harbor.committed, ...berth},
                  writing: capacity,
                );
              });

              test(
                'then its reviewer is told of nothing made again.',
                () {
                  expect(
                    line,
                    'unit S81 to review, round 1, from server-implementer '
                    '· ruddr unit next',
                  );
                },
              );

              test(
                'then its review worktree has its own migration, as it was handed in.',
                () {
                  expect(reviewed, [first, berths, capacitys]);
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
