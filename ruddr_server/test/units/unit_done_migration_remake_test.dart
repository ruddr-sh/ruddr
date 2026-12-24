import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart' show briefOf;

/// A unit handed in over a sibling's migration that the sibling's land made
/// again (S496): the migration it follows is no longer on main, so it's
/// judged on its own files, as the sibling passed, and made again after the
/// sibling's as it landed.
void main() {
  withServerpod(
    'A migration made again',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose tables dock, buoy and ferry each have a name, at its first migration,',
        () {
          late Harbor harbor;
          late MigrationRemakes remakes;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
              'ferry': 'class: Ferry\ntable: ferry\nfields:\n  name: String\n',
            });
            remakes = await harbor.remakes();
          });

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S82, adding buoy\'s depth, and S80, adding dock\'s berth, landed in that order, S80\'s migration made again after S82\'s, '
            'and S81\'s patch, adding ferry\'s capacity with its migration, made over S80\'s as S80 passed,',
            () {
              late LandPool pool;
              late String patch;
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
                final capacity = await harbor.changing(
                  'ferry',
                  'class: Ferry\ntable: ferry\nfields:\n'
                      '  name: String\n  capacity: int?\n',
                  over: berth,
                );
                s81 = migrationsIn(capacity).single;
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
                for (final sibling in ['S82', 'S80']) {
                  await pool.land(sibling);
                  await pool.untilLanded(sibling);
                  await pool.world.units.lands;
                  // Each rests from its ask to remove its trees.
                  for (final member in [pool.implementer, pool.reviewer]) {
                    await pool.world.watchWith(member, '$sibling landed as');
                    await pool.world.endTurn(member);
                  }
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

              group('when S81 is handed in with that patch,', () {
                late String handed;
                late List<String> reviewed;
                late List<String> landed;

                setUpAll(() async {
                  handed = await pool.world.units.done(
                    pool.implementer.token,
                    'S81',
                    patch,
                    '',
                  );
                  await pool.world.endTurn(pool.implementer);
                  await pool.world.lineIn(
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
                  landed = registryIn(
                    (await pool.onMain(
                      Harbor.sources,
                    ))['harbor_server/migrations/migration_registry.txt']!,
                  );
                });

                test(
                  'then its hand-in goes to server-reviewer, its migration judged on its own files, not on S80\'s as it passed (S496).',
                  () {
                    expect(handed.split(' · ').take(2).toList(), [
                      'S81',
                      'to server-reviewer, round 1',
                    ]);
                  },
                );

                test(
                  'then its review\'s worktree has its migration made again after S80\'s as it landed, not its own.',
                  () {
                    expect(
                      [
                        reviewed.take(landed.length).toList(),
                        reviewed.length,
                        reviewed.contains(s81),
                      ],
                      [landed, landed.length + 1, false],
                    );
                  },
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
