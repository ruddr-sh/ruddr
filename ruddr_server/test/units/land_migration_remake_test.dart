import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart' show briefOf;

/// A unit whose migration a sibling's land made stale (S496): its patch's
/// one conflict is its Serverpod server package's migration registry, as
/// each adds its line at the end, so its migration, the generator's output,
/// is made again over the tree it applies to by the project's own
/// `serverpod_cli`. Its hand-in makes it again to know it applies, keeping
/// nothing; its review worktree and its land make it again over theirs.
/// Its land keeps the patch it made, its migration and the one it follows
/// on its entry, the sha256 its pass named kept. One queued behind the
/// land that made it stale is land_migration_remake_queue_test.dart's, what
/// main and a pull request then hold land_migration_remake_main_test.dart's,
/// and a hand-in over a migration made again itself, or that can't be made
/// again, unit_done_migration_remake_test.dart's and
/// unit_done_migration_refused_test.dart's.
void main() {
  withServerpod(
    'A migration made again',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose tables dock and buoy each have a name, at its first migration,',
        () {
          late Harbor harbor;
          late MigrationRemakes remakes;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
            });
            remakes = await harbor.remakes();
          });

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80, adding dock\'s berth with its migration, landed, and S81\'s patch, adding buoy\'s depth with its migration, made before S80 landed,',
            () {
              late LandPool pool;
              late String patch;
              late String first;
              late String s80;
              late String s81;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                first = migrationsIn(harbor.committed).single;
                s80 = migrationsIn(berth).single;
                s81 = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S80': berth},
                );
                patch = await pool.world.patchWriting(pool.coordinator, depth);
                await pool.land('S80');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
                // Each rests from S80's ask to remove its trees.
                for (final member in [pool.implementer, pool.reviewer]) {
                  await pool.world.watchWith(member, 'S80 landed as');
                  await pool.world.endTurn(member);
                }
                await pool.world.units.add(
                  pool.coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S81', 'Reviewed'),
                );
                await pool.world.watchWith(
                  pool.implementer,
                  'unit S81 is yours',
                );
              });

              group(
                'when S81 is handed in with that patch, and its review is handed on,',
                () {
                  late String handed;
                  late List<String> line;
                  late List<String> reviewed;
                  late String made;

                  setUpAll(() async {
                    handed = await pool.world.units.done(
                      pool.implementer.token,
                      'S81',
                      patch,
                      '',
                    );
                    await pool.world.endTurn(pool.implementer);
                    line = await pool.world.lineIn(
                      pool.reviewer,
                      'unit S81 to review, round 1',
                    );
                    final review = await pool.world.units.worktrees.pathOf(
                      pool.repository,
                      'S81',
                    );
                    reviewed = registryIn(
                      await File(
                        '$review/harbor_server/migrations/'
                        'migration_registry.txt',
                      ).readAsString(),
                    );
                    made = reviewed.last;
                  });

                  test('then its hand-in goes to server-reviewer.', () {
                    expect(
                      handed.split(' · ').take(2).toList(),
                      ['S81', 'to server-reviewer, round 1'],
                    );
                  });

                  test(
                    'then its reviewer is told its migration was made again, after S80\'s.',
                    () {
                      expect(line, [
                        'unit S81 to review, round 1, from server-implementer '
                            '· its migration made again as $made, after $s80 '
                            '· ruddr unit next',
                      ]);
                    },
                  );

                  test(
                    'then its review worktree holds harbor\'s first migration, S80\'s, and the one made again after it, S81\'s own gone.',
                    () {
                      expect(
                        [reviewed, reviewed.contains(s81)],
                        [
                          [first, s80, made],
                          false,
                        ],
                      );
                    },
                  );

                  group('and S81 passes, and you land it,', () {
                    late List<String> landed;
                    late String definition;
                    late Map<String, String> files;
                    late String shown;
                    late LandEntry entry;
                    late TeamUnit unit;

                    setUpAll(() async {
                      await pool.world.units.pass(pool.reviewer.token, 'S81');
                      await pool.world.endTurn(pool.reviewer);
                      await pool.land('S81');
                      await pool.untilLanded('S81');
                      await pool.world.units.lands;
                      files = await pool.onMain(Harbor.sources);
                      landed = registryIn(
                        files['harbor_server/migrations/'
                            'migration_registry.txt']!,
                      );
                      definition =
                          files['harbor_server/migrations/${landed.last}/'
                              'definition.json']!;
                      shown = await pool.world.units.show(
                        pool.coordinator.token,
                        'S81',
                      );
                      entry = (await pool.landOf('S81')).entries!.single;
                      unit = await pool.world.unitOf(pool.coordinator, 'S81');
                    });

                    test(
                      'then main\'s registry lists harbor\'s first migration, S80\'s, and one made again after S80\'s, not S81\'s own.',
                      () {
                        expect(
                          [
                            landed.take(2).toList(),
                            landed.length,
                            landed.contains(s81),
                          ],
                          [
                            [first, s80],
                            3,
                            false,
                          ],
                        );
                      },
                    );

                    test(
                      'then main\'s last migration holds both columns, dock\'s berth and buoy\'s depth.',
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

                    test(
                      'then S81 shows its migration made again after S80\'s, and the patch its land applied, its pass\'s sha256 kept on its entry.',
                      () {
                        expect(
                          [
                            [
                              for (final line in shown.split('\n'))
                                if (line.startsWith('its migration')) line,
                            ],
                            entry.sha,
                          ],
                          [
                            [
                              'its migration made again as ${landed.last}, '
                                  'after $s80 · its land applies '
                                  '${entry.remade?.patch} · sha256 '
                                  '${entry.remade?.sha}',
                            ],
                            unit.patchSha,
                          ],
                        );
                      },
                    );

                    group('and harbor checks main for another migration,', () {
                      late String? nextMigration;

                      setUpAll(() async {
                        nextMigration = await harbor.madeOver(files);
                      });

                      test('then Serverpod finds no schema changes.', () {
                        expect(nextMigration, isNull);
                      });
                    });
                  });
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
