import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_pool.dart';
import 'support/land_pulls.dart';
import 'support/stand_in_gh.dart';

/// What main and a pull request hold once a land made a unit's migration
/// again (S496): nothing new where a sibling's land made the unit's whole
/// change, a patch over the registry applied after the migration made again
/// in the same land, and a pull request pushed again with it once the one
/// before it merged (S620).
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
            'and a team whose project app lands on main by pull request, main holding harbor and pushed, '
            'and S80 and S81 passed, each adding dock\'s berth with a migration of its own over harbor\'s first, and S80 landed,',
            () {
              late LandPool pool;
              late String remote;

              setUpAll(() async {
                const berth =
                    'class: Dock\ntable: dock\nfields:\n'
                    '  name: String\n  berth: String?\n';
                final first = await harbor.changing('dock', berth);
                final second = await harbor.changing('dock', berth);
                final gh = await StandInGh.make();
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) =>
                      'projects:\n  app:\n    branch: main\n'
                      '    push: [main]\n',
                  committed: harbor.committed,
                  passed: {'S80': first, 'S81': second},
                  landGh: gh.gh,
                );
                remote = await pool.world.remoteOf(pool.coordinator);
                await pool.land('S80');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
              });

              group('when you land S81 by pull request,', () {
                late UnitLand land;
                late List<String> changed;
                late String parent;
                late String main;

                setUpAll(() async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S81'],
                    message: 'feat: Add S81',
                    pr: true,
                  );
                  await pool.world.units.lands;
                  land = await pool.landOf('S81');
                  final branch = land.pullRequest!.branch;
                  main = await pool.world.git(remote, ['rev-parse', 'main']);
                  parent = await pool.world.git(remote, [
                    'rev-parse',
                    '$branch~1',
                  ]);
                  changed = (await pool.world.git(remote, [
                    'diff',
                    '--name-only',
                    'main',
                    branch,
                  ])).split('\n').where((line) => line.isNotEmpty).toList();
                });

                test(
                  'then its branch is pushed with a commit on main that changes nothing, its whole change S80\'s, and its land goes on (S496).',
                  () {
                    expect(
                      [land.phase, parent, changed],
                      [isNot(LandPhase.failed), main, isEmpty],
                    );
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80 and S81 passed, each adding dock\'s berth with a migration of its own over harbor\'s first,',
            () {
              late LandPool pool;
              late String s80;

              setUpAll(() async {
                const berth =
                    'class: Dock\ntable: dock\nfields:\n'
                    '  name: String\n  berth: String?\n';
                final first = await harbor.changing('dock', berth);
                final second = await harbor.changing('dock', berth);
                s80 = migrationsIn(first).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S80': first, 'S81': second},
                );
              });

              group('when S80 lands, and then S81,', () {
                late UnitLand land;
                late List<String> changed;
                late List<String> landed;

                setUpAll(() async {
                  await pool.land('S80');
                  await pool.untilLanded('S80');
                  await pool.world.units.lands;
                  await pool.land('S81');
                  await pool.world.units.lands;
                  land = await pool.landOf('S81');
                  changed = (await pool.world.git(pool.repository, [
                    'diff',
                    '--name-only',
                    'main~1',
                    'main',
                  ])).split('\n').where((line) => line.isNotEmpty).toList();
                  landed = registryIn(
                    (await pool.onMain(
                      Harbor.sources,
                    ))['harbor_server/migrations/migration_registry.txt']!,
                  );
                });

                test(
                  'then S81 lands as a commit that changes nothing, its whole change S80\'s (S496).',
                  () {
                    expect(
                      [land.phase, land.commit, changed],
                      [
                        LandPhase.landed,
                        isNotNull,
                        isEmpty,
                      ],
                    );
                  },
                );

                test(
                  'then main\'s last migration is S80\'s, and S81\'s land says its migration needs none after it.',
                  () {
                    final remade = land.entries!.single.remade;
                    expect(
                      [landed.last, remade?.migration, remade?.follows],
                      [s80, null, s80],
                    );
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80, adding dock\'s berth with its migration, landed, '
            'and S81, adding buoy\'s depth with its migration, and S82, changing the note at the top of the migration registry, each made before S80 landed, passed,',
            () {
              late LandPool pool;
              late String note;

              setUpAll(() async {
                const registry =
                    'harbor_server/migrations/migration_registry.txt';
                final committed = harbor.committed[registry]!;
                final [_, ...rest] = committed.split('\n');
                note = '### Made by harbor\'s own generator, never by hand';
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {
                    'S80': await harbor.changing('dock', _dockWithBerth),
                    'S81': await harbor.changing(
                      'buoy',
                      'class: Buoy\ntable: buoy\nfields:\n'
                          '  name: String\n  depth: int?\n',
                    ),
                    'S82': {
                      registry: [note, ...rest].join('\n'),
                    },
                  },
                );
                await pool.land('S80');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
              });

              group('when you land S81 and S82 together,', () {
                late List<(int, LandPhase)> lands;
                late List<String> registry;

                setUpAll(() async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S81', 'S82'],
                    message: 'feat: Add S81\nfeat: Add S82',
                  );
                  await pool.world.units.lands;
                  lands = [
                    for (final land in await pool.world.landsOf(
                      pool.coordinator,
                    ))
                      (land.units.length, land.phase),
                  ];
                  registry =
                      (await pool.onMain(
                            Harbor.sources,
                          ))['harbor_server/migrations/migration_registry.txt']!
                          .split(
                            '\n',
                          );
                });

                test(
                  'then both land in the one land, never split, S82\'s patch applied after S81\'s migration was made again, whose registry it changes (S620).',
                  () {
                    expect(lands, [
                      (1, LandPhase.landed),
                      (2, LandPhase.landed),
                    ]);
                  },
                );

                test(
                  'then main\'s registry holds S82\'s note at its top, and three migrations, the last made again for S81.',
                  () {
                    expect(registry.first, note);
                    expect(registryIn(registry.join('\n')), hasLength(3));
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main by pull request, pushed to its remote, with a part app, of app/, with a check of its own, '
            'and S80, adding dock\'s berth with its migration, and S81, adding buoy\'s depth with its migration, each over harbor\'s first, passed, each landed by pull request in that order,',
            () {
              late PullLands lands;
              late String head81;

              setUpAll(() async {
                lands = await PullLands.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) =>
                      'projects:\n  app:\n    branch: main\n'
                      '    push: [main]\n    parts:\n'
                      '      app: { paths: [app/], check: \'true\' }\n',
                  committed: harbor.committed,
                  passed: {
                    'S80': await harbor.changing('dock', _dockWithBerth),
                    'S81': await harbor.changing(
                      'buoy',
                      'class: Buoy\ntable: buoy\nfields:\n'
                          '  name: String\n  depth: int?\n',
                    ),
                  },
                );
                await lands.land('S80');
                await lands.land('S81');
                head81 = await lands.headOf('unit/S81');
              });

              group(
                'when S80\'s CI passes and a minute passes, and after it S81\'s,',
                () {
                  late String main;
                  late String again;
                  late String parent;
                  late UnitLand land;
                  late int merges;

                  setUpAll(() async {
                    await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                      'project': 'pass',
                    });
                    await lands.aMinutePasses();
                    await lands.gh.checksOn(head81, {'project': 'pass'});
                    await lands.aMinutePasses();
                    final world = lands.pool.world;
                    main = await world.git(lands.remote, ['rev-parse', 'main']);
                    again = await lands.headOf('unit/S81');
                    parent = await world.git(lands.remote, [
                      'rev-parse',
                      '$again^',
                    ]);
                    land = await lands.pool.landOf('S81');
                    merges = lands.gh.callsOf('pr merge').length;
                  });

                  test(
                    'then S81 was pushed again on S80\'s merge, its migration made again, though S80 touches none of its parts (S620).',
                    () {
                      expect(again, isNot(head81));
                      expect(parent, main);
                      expect(land.entries!.single.remade?.migration, isNotNull);
                    },
                  );

                  test('then S81 runs its CI again, unmerged.', () {
                    expect(land.phase, LandPhase.checking);
                    expect(merges, 1);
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

const _dockWithBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';
