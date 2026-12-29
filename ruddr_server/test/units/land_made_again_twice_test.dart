import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/generated_pool.dart';
import 'support/harbor.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';

/// A land that makes its unit's patch again twice (S759): its migration
/// over the tip it's checked on, then its generated code alone as main moves
/// under its check. What it made first stays said, and a unit made over the
/// migration it replaced is still handed in with no round for it (S496).
void main() {
  withServerpod(
    'A patch made again twice',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose tables dock and buoy each have a name, with a generator that writes index.txt and out/ from words/, holding bollard, its lands\' check waiting at a gate of its own, '
        'and S80, adding dock\'s berth with its migration, landed, S81, adding buoy\'s depth with its migration and the word cleat, made before S80 landed, passed, and S82\'s patch, adding buoy\'s colour with its migration, made over S81\'s,',
        () {
          late LandPool pool;
          late String s80;
          late String s82;

          setUpAll(() async {
            final harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
            });
            final berth = await harbor.changing(
              'dock',
              'class: Dock\ntable: dock\nfields:\n'
                  '  name: String\n  berth: String?\n',
            );
            final depth = {
              ...await harbor.changing(
                'buoy',
                'class: Buoy\ntable: buoy\nfields:\n'
                    '  name: String\n  depth: int?\n',
              ),
              ...adds('cleat', to: ['bollard']),
            };
            final colour = await harbor.changing(
              'buoy',
              'class: Buoy\ntable: buoy\nfields:\n'
                  '  name: String\n  depth: int?\n  colour: String?\n',
              over: depth,
            );
            s80 = migrationsIn(berth).single;
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await harbor.remakes(),
              projects: (scripts) =>
                  '${generatorsOf(words)}'
                  '    check: \'${ownGateCheck(scripts, 'words')}\'\n',
              committed: {
                ...harbor.committed,
                ...holding(['bollard']),
              },
              passed: {'S80': berth, 'S81': depth},
            );
            s82 = await pool.world.patchWriting(
              pool.coordinator,
              colour,
              over: depth,
            );
            await pool.land('S80');
            await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
            await restedFrom(pool, 'S80');
          });

          group(
            'when S81 lands, a commit of your own adding the word dock to main as its check runs,',
            () {
              late List<String> shown;
              late List<String> registry;
              late LandEntry entry;

              setUpAll(() async {
                await pool.land('S81');
                final check = (await untilGated(pool.scripts, 2)).last;
                await commits(pool, adds('dock', to: ['bollard']));
                await sayAt(check, 'pass');
                await sayAt((await untilGated(pool.scripts, 3)).last, 'pass');
                await restedFrom(pool, 'S81');
                shown = (await pool.world.units.show(
                  pool.coordinator.token,
                  'S81',
                )).split('\n');
                registry = registryIn(
                  (await pool.onMain(
                    Harbor.sources,
                  ))['harbor_server/migrations/migration_registry.txt']!,
                );
                entry = (await pool.landOf('S81')).entries!.single;
              });

              test(
                'then S81 shows both made again, its migration as main has it, after S80\'s.',
                () {
                  expect(
                    shown.where((line) => line.startsWith('its ')),
                    [
                      'its generated code made again '
                          '· its migration made again as ${registry.last}, '
                          'after $s80 '
                          '· its land applies ${entry.remade?.patch} '
                          '· sha256 ${entry.remade?.sha}',
                    ],
                  );
                },
              );

              group('and S82 is handed in,', () {
                late String handed;

                setUpAll(() async {
                  await starts(pool, 'S82');
                  handed = await pool.world.units.done(
                    pool.implementer.token,
                    'S82',
                    s82,
                    '',
                  );
                });

                test('then its hand-in goes to server-reviewer.', () {
                  expect(
                    handed.split(' · ').take(2).toList(),
                    ['S82', 'to server-reviewer, round 1'],
                  );
                });
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
