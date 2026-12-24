import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_pulls.dart';

/// Pull requests in a row that add migrations (S670; S496): each made over
/// those ahead of it has its migration made again after theirs, as theirs
/// land. GitHub can't squash the two registries' last lines, side by side,
/// so its head is made again at its turn, its migration and its tree those
/// its run passed on, which its next run needs no part for; and one over a
/// land whose migration was made again over others is over them too, as
/// that land's patch is made on them.
void main() {
  withServerpod(
    'Migrations in a row',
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
            'and a team whose project app lands on main by pull request, pushed to its remote, with a part server, of harbor_server/, with a check of its own, '
            'and S80, adding dock\'s berth with its migration, and S81, adding buoy\'s depth with its migration, each over harbor\'s first, passed, each landed by pull request in that order,',
            () {
              late PullLands lands;
              late String s80;
              late List<String> heads;

              setUpAll(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
                s80 = migrationsIn(berth).single;
                lands = await PullLands.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) =>
                      'projects:\n  app:\n    branch: main\n'
                      '    push: [main]\n    parts:\n'
                      '      server: { paths: [harbor_server/], check: \'true\' }\n',
                  committed: harbor.committed,
                  passed: {
                    'S80': berth,
                    'S81': await harbor.changing(
                      'buoy',
                      'class: Buoy\ntable: buoy\nfields:\n'
                          '  name: String\n  depth: int?\n',
                    ),
                  },
                );
                await lands.land('S80');
                await lands.land('S81');
                heads = [
                  await lands.headOf('unit/S80'),
                  await lands.headOf('unit/S81'),
                ];
              });

              group('when both their CI runs pass, and S81\'s new run,', () {
                late List<String> checked;
                late String again;
                late List<String> trees;
                late List<String> landed;
                late List<String> registry;

                setUpAll(() async {
                  final world = lands.pool.world;
                  checked = registryIn(
                    await world.git(lands.remote, [
                      'show',
                      '${heads[1]}:harbor_server/migrations/migration_registry.txt',
                    ]),
                  );
                  await lands.gh.checksOn(heads[0], {'server': 'pass'});
                  await lands.gh.checksOn(heads[1], {'server': 'pass'});
                  await lands.aMinutePasses();
                  again = await lands.headOf('unit/S81');
                  trees = [
                    for (final head in [heads[1], again])
                      await world.git(lands.remote, [
                        'rev-parse',
                        '$head^{tree}',
                      ]),
                  ];
                  await lands.gh.checksOn(again, {'server': 'skipping'});
                  await lands.aMinutePasses();
                  landed = await lands.pool.landed();
                  registry = registryIn(
                    (await lands.pool.onMain(
                      Harbor.sources,
                    ))['harbor_server/migrations/migration_registry.txt']!,
                  );
                });

                test(
                  'then S81\'s run was on its migration made again after S80\'s (S670).',
                  () {
                    expect(checked, hasLength(3));
                    expect(checked[1], s80);
                  },
                );

                test(
                  'then S81\'s head was made again on S80\'s merge, of the tree its first run passed on, its migration never made a second time.',
                  () {
                    expect(again, isNot(heads[1]));
                    expect(trees.first, trees.last);
                  },
                );

                test(
                  'then main holds both, its migrations those S81\'s run was on.',
                  () {
                    expect(landed, ['feat: Add S80', 'feat: Add S81']);
                    expect(registry, checked);
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main by pull request, pushed to its remote, with a part server, of harbor_server/, with a check of its own, '
            'and S80, adding dock\'s berth with its migration, and S81, adding buoy\'s depth with its migration, each over harbor\'s first, passed, each landed by pull request in that order, S81\'s migration made again after S80\'s,',
            () {
              late PullLands lands;
              late String first;
              late String s81;

              setUpAll(() async {
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                first = migrationsIn(harbor.committed).single;
                s81 = migrationsIn(depth).single;
                lands = await PullLands.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) =>
                      'projects:\n  app:\n    branch: main\n'
                      '    push: [main]\n    parts:\n'
                      '      server: { paths: [harbor_server/], check: \'true\' }\n',
                  committed: harbor.committed,
                  passed: {
                    'S80': await harbor.changing('dock', _dockWithBerth),
                    'S81': depth,
                  },
                );
                await lands.land('S80');
                await lands.land('S81');
              });

              group('when S80\'s CI fails, and S81\'s new run passes,', () {
                late List<UnitStatus> stand;
                late List<String> landed;
                late List<String> registry;

                setUpAll(() async {
                  await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                    'server': 'fail',
                  }, run: '80');
                  await lands.gh.failedLogOf('80', 'server\tIts tests\tfailed');
                  await lands.aMinutePasses();
                  stand = [
                    for (final name in ['S80', 'S81'])
                      (await lands.pool.world.unitOf(
                        lands.pool.coordinator,
                        name,
                      )).status,
                  ];
                  await lands.gh.checksOn(await lands.headOf('unit/S81'), {
                    'server': 'pass',
                  });
                  await lands.aMinutePasses();
                  landed = await lands.pool.landed();
                  registry = registryIn(
                    (await lands.pool.onMain(
                      Harbor.sources,
                    ))['harbor_server/migrations/migration_registry.txt']!,
                  );
                });

                test('then S80 alone goes back to its member (S670).', () {
                  expect(stand, [UnitStatus.fixing, UnitStatus.passed]);
                });

                test(
                  'then main holds S81 alone, its migration as S81\'s own patch has it, after main\'s.',
                  () {
                    expect(landed, ['feat: Add S81']);
                    expect(registry, [first, s81]);
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main by pull request, three at once, pushed to its remote, with parts server, of harbor_server/, and app, of app/, each with a check of its own, '
            'and S80, adding dock\'s berth with its migration, S81, adding buoy\'s depth with its migration and app/s81.txt, and S82, writing app/s82.txt, passed, each landed by pull request in that order,',
            () {
              late PullLands lands;

              setUpAll(() async {
                lands = await PullLands.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) =>
                      'projects:\n  app:\n    branch: main\n'
                      '    push: [main]\n    prs_at_once: 3\n    parts:\n'
                      '      server: { paths: [harbor_server/], check: \'true\' }\n'
                      '      app: { paths: [app/], check: \'true\' }\n',
                  committed: harbor.committed,
                  passed: {
                    'S80': await harbor.changing('dock', _dockWithBerth),
                    'S81': {
                      ...await harbor.changing(
                        'buoy',
                        'class: Buoy\ntable: buoy\nfields:\n'
                            '  name: String\n  depth: int?\n',
                      ),
                      'app/s81.txt': 'S81\n',
                    },
                    'S82': {'app/s82.txt': 'S82\n'},
                  },
                );
                await lands.land('S80');
                await lands.land('S81');
                await lands.land('S82');
              });

              group('when each\'s CI passes, and S81\'s new run,', () {
                late List<String> under81;
                late List<String> under82;
                late String head82;
                late String merged82;
                late List<String> landed;

                setUpAll(() async {
                  final world = lands.pool.world;
                  const registry =
                      'harbor_server/migrations/migration_registry.txt';
                  final heads = [
                    await lands.headOf('unit/S80'),
                    await lands.headOf('unit/S81'),
                    await lands.headOf('unit/S82'),
                  ];
                  under81 = registryIn(
                    await world.git(lands.remote, [
                      'show',
                      '${heads[1]}:$registry',
                    ]),
                  );
                  under82 = registryIn(
                    await world.git(lands.remote, [
                      'show',
                      '${heads[2]}:$registry',
                    ]),
                  );
                  await lands.gh.checksOn(heads[0], {'server': 'pass'});
                  await lands.gh.checksOn(heads[1], {'server': 'pass'});
                  await lands.gh.checksOn(heads[2], {'app': 'pass'});
                  await lands.aMinutePasses();
                  await lands.gh.checksOn(await lands.headOf('unit/S81'), {
                    'server': 'skipping',
                  });
                  await lands.aMinutePasses();
                  head82 = heads[2];
                  merged82 = lands.gh.callsOf('pr merge').last.last;
                  landed = await lands.pool.landed();
                });

                test(
                  'then S82, which shares no part with S80, is over it too, as S81\'s migration was made again on it (S670).',
                  () {
                    expect(under82, hasLength(3));
                    expect(under82, under81);
                  },
                );

                test('then main holds the three, in their order.', () {
                  expect(landed, [
                    'feat: Add S80',
                    'feat: Add S81',
                    'feat: Add S82',
                  ]);
                });

                test(
                  'then S82 merged at the head its one run passed on.',
                  () {
                    expect(merged82, head82);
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

const _dockWithBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';
