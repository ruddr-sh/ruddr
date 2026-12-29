@Timeout(Duration(minutes: 5))
library;

import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/generated_pool.dart';
import 'support/harbor.dart';
import 'support/land_pool.dart';

/// Two units of a Serverpod project that meet in what Serverpod generates
/// (S759): each adds a model, a call, or both with a column, and the second
/// lands with no round for it, its generated code what the project's own
/// `serverpod_cli` writes of the two, its migration made after it (S496).
/// What any generator's patch goes through is land_generated_test.dart's.
void main() {
  withServerpod(
    'Serverpod\'s code made again',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose table dock has a name, with the code its generator writes, and a team whose project app lands it on main,',
        () {
          late Harbor harbor;
          late MigrationRemakes remakes;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
            }, generates: true);
            remakes = await harbor.remakes();
          });

          /// The team, S80, writing [s80], landed, and S81, writing [s81],
          /// handed in as made before S80 landed: its reviewer's line, and
          /// what's generated in its review's worktree.
          Future<({LandPool pool, String line, Map<String, String> reviewed})>
          handedIn({
            required Map<String, String> s80,
            required Map<String, String> s81,
          }) async {
            final pool = await LandPool.start(
              sessionBuilder,
              remakes: remakes,
              projects: (_) => _settings,
              committed: harbor.committed,
              passed: {'S80': s80},
            );
            final patch = await pool.world.patchWriting(pool.coordinator, s81);
            await landed(pool, 'S80');
            await starts(pool, 'S81');
            final (:line, :reviewed, registry: _) = await _reviewedOf(
              pool,
              patch,
            );
            return (pool: pool, line: line, reviewed: reviewed);
          }

          /// What harbor's generator writes with [sources] in it.
          Future<Map<String, String>> writtenOf(
            Map<String, String> sources,
          ) async => {
            for (final MapEntry(key: path, value: text) in {
              ...harbor.committed,
              ...await harbor.generating(sources),
            }.entries)
              if (Harbor.generated.any((each) => path.startsWith('$each/')))
                path: text,
          };

          group(
            'when S80, adding a model Buoy, lands, and S81, adding a model Cleat over the same main, is handed in,',
            () {
              const buoy = {
                'harbor_server/lib/src/buoy.spy.yaml':
                    'class: Buoy\nfields:\n  depth: int\n',
              };
              const cleat = {
                'harbor_server/lib/src/cleat.spy.yaml':
                    'class: Cleat\nfields:\n  load: int\n',
              };
              late String line;
              late Map<String, String> reviewed;
              late Map<String, String> written;

              setUpAll(() async {
                (pool: _, :line, :reviewed) = await handedIn(
                  s80: await harbor.generating(buoy),
                  s81: await harbor.generating(cleat),
                );
                written = await writtenOf({...buoy, ...cleat});
              });

              test(
                'then its reviewer is told its generated code was made again.',
                () {
                  expect(line, contains(' · its generated code made again · '));
                },
              );

              test(
                'then its review worktree holds what Serverpod writes of both models.',
                () {
                  expect(reviewed, written);
                },
              );
            },
          );

          group(
            'when S80, adding a call that counts, lands, and S81, adding a call that names over the same main, is handed in,',
            () {
              const counts = {
                'harbor_server/lib/src/counts_endpoint.dart': _counts,
              };
              const names = {
                'harbor_server/lib/src/names_endpoint.dart': _names,
              };
              late String line;
              late Map<String, String> reviewed;
              late Map<String, String> written;

              setUpAll(() async {
                (pool: _, :line, :reviewed) = await handedIn(
                  s80: await harbor.generating(counts),
                  s81: await harbor.generating(names),
                );
                written = await writtenOf({...counts, ...names});
              });

              test(
                'then its reviewer is told its generated code was made again.',
                () {
                  expect(line, contains(' · its generated code made again · '));
                },
              );

              test(
                'then its review worktree holds what Serverpod writes of both calls.',
                () {
                  expect(reviewed, written);
                },
              );
            },
          );

          group(
            'when S80, adding a table buoy and a call that counts, lands, and S81, adding a table cleat and a call that names over the same main, is handed in, passes and lands,',
            () {
              const buoy = {
                'harbor_server/lib/src/buoy.spy.yaml':
                    'class: Buoy\ntable: buoy\nfields:\n  depth: int\n',
                'harbor_server/lib/src/counts_endpoint.dart': _counts,
              };
              const cleat = {
                'harbor_server/lib/src/cleat.spy.yaml':
                    'class: Cleat\ntable: cleat\nfields:\n  load: int\n',
                'harbor_server/lib/src/names_endpoint.dart': _names,
              };
              late String line;
              late String s80;
              late List<String> registry;
              late Map<String, String> onMain;
              late Map<String, String> written;
              late String? nextMigration;

              setUpAll(() async {
                final first = await harbor.generating(buoy);
                s80 = migrationsIn(first).single;
                final handed = await handedIn(
                  s80: first,
                  s81: await harbor.generating(cleat),
                );
                line = handed.line;
                final pool = handed.pool;
                await pool.world.units.pass(pool.reviewer.token, 'S81');
                await pool.world.endTurn(pool.reviewer);
                await landed(pool, 'S81');
                final onMainNow = await mainOf(pool);
                onMain = await generatedIn(onMainNow);
                registry = registryIn(
                  await File(
                    '$onMainNow/harbor_server/migrations/'
                    'migration_registry.txt',
                  ).readAsString(),
                );
                written = await writtenOf({...buoy, ...cleat});
                nextMigration = await harbor.madeOver(
                  await pool.onMain(Harbor.sources),
                );
              });

              test(
                'then its reviewer is told its generated code and its migration were made again, that after S80\'s.',
                () {
                  expect(
                    line,
                    allOf(
                      contains(
                        ' · its generated code made again '
                        '· its migration made again as ',
                      ),
                      contains(', after $s80 · '),
                    ),
                  );
                },
              );

              test(
                'then main holds what Serverpod writes of both tables and both calls.',
                () {
                  expect(onMain, written);
                },
              );

              test(
                'then main\'s migrations are harbor\'s first, S80\'s and one after it.',
                () {
                  expect(
                    [registry.length, registry.first, registry[1]],
                    [3, migrationsIn(harbor.committed).single, s80],
                  );
                },
              );

              test('then Serverpod finds no schema changes on main.', () {
                expect(nextMigration, isNull);
              });
            },
          );

          group(
            'when S80, adding a table buoy, lands, S81, adding a table cleat and a call that names, is made over it, its migration, older than S80\'s, put before that one by hand, S82, adding a call that counts, lands, and S81 is handed in,',
            () {
              const buoy = {
                'harbor_server/lib/src/buoy.spy.yaml':
                    'class: Buoy\ntable: buoy\nfields:\n  depth: int\n',
              };
              const cleat = {
                'harbor_server/lib/src/cleat.spy.yaml':
                    'class: Cleat\ntable: cleat\nfields:\n  load: int\n',
                'harbor_server/lib/src/names_endpoint.dart': _names,
              };
              const counts = {
                'harbor_server/lib/src/counts_endpoint.dart': _counts,
              };
              late String first;
              late String s80;
              late String line;
              late List<String> registry;
              late Map<String, String> reviewed;
              late Map<String, String> written;

              setUpAll(() async {
                final cleats = await harbor.generating(cleat);
                final buoys = await harbor.generating(buoy);
                first = migrationsIn(harbor.committed).single;
                s80 = migrationsIn(buoys).single;
                final pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => _settings,
                  committed: harbor.committed,
                  passed: {
                    'S80': buoys,
                    'S82': await harbor.generating(counts),
                  },
                );
                await landed(pool, 'S80');
                final patch = await pool.world.patchWriting(pool.coordinator, {
                  ...cleats,
                  ...await writtenOf({...buoy, ...cleat}),
                  ...harbor.registryByHand([
                    first,
                    migrationsIn(cleats).single,
                    s80,
                  ]),
                });
                await landed(pool, 'S82');
                await starts(pool, 'S81');
                (:line, :reviewed, :registry) = await _reviewedOf(pool, patch);
                written = await writtenOf({...buoy, ...cleat, ...counts});
              });

              test(
                'then its reviewer is told its generated code and its migration were made again, that after S80\'s (S769).',
                () {
                  expect(
                    line,
                    contains(
                      ' · its generated code made again '
                      '· its migration made again as ${registry.last}, after '
                      '$s80 · ',
                    ),
                  );
                },
              );

              test(
                'then its review worktree has harbor\'s first migration, S80\'s and one after it.',
                () {
                  expect(
                    [registry.take(2).toList(), registry.length],
                    [
                      [first, s80],
                      3,
                    ],
                  );
                },
              );

              test(
                'then its review worktree holds what Serverpod writes of the three.',
                () {
                  expect(reviewed, written);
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

/// The settings of project app, which lands on main, and whose generator is
/// Serverpod's (mechanics only).
final _settings =
    'projects:\n'
    '  app:\n'
    '    branch: main\n'
    '    generators:\n'
    '      serverpod:\n'
    '        paths: [${Harbor.generated.map((each) => '$each/').join(', ')}]\n'
    '        run: ${Harbor.generates}\n';

/// S81 handed in with [patch]: its reviewer's line, and what's generated in
/// its review's worktree and the migrations its registry lists (mechanics
/// only).
Future<({String line, Map<String, String> reviewed, List<String> registry})>
_reviewedOf(LandPool pool, String patch) async {
  await pool.world.units.done(pool.implementer.token, 'S81', patch, '');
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
    line: line.single,
    reviewed: await generatedIn(review),
    registry: registryIn(
      await File(
        '$review/harbor_server/migrations/migration_registry.txt',
      ).readAsString(),
    ),
  );
}

const _counts =
    "import 'package:serverpod/serverpod.dart';\n\n"
    'class CountsEndpoint extends Endpoint {\n'
    '  Future<int> count(Session session) async => 3;\n'
    '}\n';

const _names =
    "import 'package:serverpod/serverpod.dart';\n\n"
    'class NamesEndpoint extends Endpoint {\n'
    "  Future<String> nameOf(Session session) async => 'pier';\n"
    '}\n';
