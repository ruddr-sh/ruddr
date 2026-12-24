import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/stand_in_hosts.dart';

/// A unit queued behind the land that makes its migration stale (S496):
/// the queue's tries on a new tip only sort it, never running the
/// generator; as its turn comes, its land makes it again over the new tip,
/// so its check, here or on another machine, and its commit take the same
/// tree. One whose migration holds SQL a person wrote goes back, saying
/// so; one that conflicts anywhere else goes back as before.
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
            'and a team whose project app lands on main, its one checker mac, on host mac-host, checking in its folder checker there, its check waiting at a gate of its own, main holding harbor, '
            'and S80, adding dock\'s berth, and S81, adding buoy\'s depth, each with its migration over harbor\'s first, passed, '
            'and S80 landing, its check waiting at its gate on mac, and S81 queued behind it,',
            () {
              late LandPool pool;
              late GatedCheck checking;
              late String s80;
              late String s81;

              setUpAll(() async {
                final hosts = await StandInHosts.make();
                final home = await hosts.host(
                  'mac-host',
                  load: '0.40',
                  free: 6000,
                );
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
                s80 = migrationsIn(berth).single;
                s81 = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  landSsh: hosts.ssh,
                  projects: (scripts) =>
                      '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'harbor_server/migrations')}'
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
                  committed: harbor.committed,
                  passed: {'S80': berth, 'S81': depth},
                );
                await writeStandInGuard(pool.scripts);
                await pool.land('S80');
                checking = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
              });

              group('when S80\'s check passes,', () {
                late List<(String, bool)> queue;
                late GatedCheck check;
                late String made;
                late String checkedTree;

                setUpAll(() async {
                  await sayAt(checking, 'pass');
                  // S81's check takes the checker S80's pass freed (S456),
                  // as S80 commits, and S80's land leaves the queue once
                  // it ended.
                  check = (await untilGated(pool.scripts, 2)).last;
                  checkedTree = await pool.world.git(check.worktree, [
                    'write-tree',
                  ]);
                  await pool.untilPhase('S80', LandPhase.landed);
                  queue = pool.queue();
                  made = (await pool.landOf(
                    'S81',
                  )).entries!.single.remade!.migration!;
                });

                test(
                  'then S81 stays queued on main\'s new tip, its check under way.',
                  () {
                    expect(queue, [('S81', true)]);
                  },
                );

                test(
                  'then S81\'s check on mac has harbor\'s migrations with its own made again after S80\'s, not as its patch wrote it.',
                  () {
                    expect(
                      [
                        check.worktree.endsWith('/checker'),
                        check.files.length,
                        check.files.contains(s80),
                        check.files.contains(made),
                        check.files.contains(s81),
                      ],
                      [true, 4, true, true, false],
                    );
                  },
                );

                group('and S81\'s check passes,', () {
                  late List<String> landed;
                  late String landedTree;

                  setUpAll(() async {
                    await sayAt(check, 'pass');
                    await pool.untilLanded('S81');
                    await pool.world.units.lands;
                    landedTree = await pool.world.git(pool.repository, [
                      'rev-parse',
                      'main^{tree}',
                    ]);
                    landed = registryIn(
                      (await pool.onMain(
                        Harbor.sources,
                      ))['harbor_server/migrations/'
                          'migration_registry.txt']!,
                    );
                  });

                  test(
                    'then main holds the migration S81\'s check was on, last, after S80\'s.',
                    () {
                      expect(landed.skip(1).toList(), [s80, made]);
                    },
                  );

                  test('then main has the exact tree that mac checked.', () {
                    expect(landedTree, checkedTree);
                  });
                });
              });
            },
          );

          group(
            'and a team whose project app lands on main, its check waiting at a gate of its own, main holding harbor, '
            'and S80, adding dock\'s berth, and S81, adding buoy\'s depth and setting each buoy\'s depth to 0 in its migration, as a person writes it, each with its migration over harbor\'s first, passed, '
            'and S80 landing, its check waiting at its gate, and S81 queued behind it,',
            () {
              late LandPool pool;
              late GatedCheck checking;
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
                  sql: 'UPDATE "buoy" SET "depth" = 0;',
                );
                s80 = migrationsIn(berth).single;
                s81 = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (scripts) =>
                      '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'harbor_server/migrations')}'
''',
                  committed: harbor.committed,
                  passed: {'S80': berth, 'S81': depth},
                );
                await pool.land('S80');
                checking = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
              });

              group('when S80\'s check passes,', () {
                late TeamUnit back;
                late List<String> findings;

                setUpAll(() async {
                  await sayAt(checking, 'pass');
                  await pool.untilLanded('S80');
                  await pool.untilBack('S81');
                  back = await pool.world.unitOf(pool.coordinator, 'S81');
                  findings = await pool.world.lineIn(
                    pool.implementer,
                    'unit S81 findings',
                  );
                });

                test(
                  'then S81 goes back to server-implementer, its findings saying its migration holds SQL the generator doesn\'t make, so it isn\'t made again over S80\'s.',
                  () {
                    expect(
                      [
                        back.status,
                        findings.any(
                          (line) => line.contains(
                            'its migration $s81 holds SQL the generator '
                            'doesn\'t make, so it isn\'t made again over $s80',
                          ),
                        ),
                      ],
                      [UnitStatus.fixing, true],
                    );
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main, its check waiting at a gate of its own, main holding harbor, '
            'and S80, adding dock\'s berth, and S82, adding dock\'s pier where S80 adds berth, each with its migration over harbor\'s first, passed, '
            'and S80 landing, its check waiting at its gate, and S82 queued behind it,',
            () {
              late LandPool pool;
              late GatedCheck checking;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final pier = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  pier: String?\n',
                );
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (scripts) =>
                      '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'harbor_server/migrations')}'
''',
                  committed: harbor.committed,
                  passed: {'S80': berth, 'S82': pier},
                );
                await pool.land('S80');
                checking = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S82');
              });

              group('when S80\'s check passes,', () {
                late String landed;
                late List<String> findings;

                setUpAll(() async {
                  await sayAt(checking, 'pass');
                  await pool.untilBack('S82');
                  landed = await pool.world.git(pool.repository, [
                    'rev-parse',
                    'main',
                  ]);
                  findings = await pool.world.lineIn(
                    pool.implementer,
                    'unit S82 findings',
                  );
                });

                test(
                  'then S82 goes back to server-implementer before its turn, as a conflict always did, its findings naming both files it conflicts in.',
                  () {
                    expect(findings.skip(1).take(2).toList(), [
                      'blocker: its patch doesn\'t apply on main at '
                          '${landed.substring(0, 7)}',
                      'conflicts in harbor_server/lib/src/dock.spy.yaml and '
                          'harbor_server/migrations/migration_registry.txt',
                    ]);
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
