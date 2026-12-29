import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart' show briefOf;

/// A hand-in whose patch doesn't apply, or whose migration isn't the last
/// (S769), and whose migration can't be made again (S496), refused with the
/// words that say why.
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
            'and S82, adding buoy\'s depth, landed, and S80, adding dock\'s berth, passed and not landed, '
            'and S81\'s patch, adding ferry\'s capacity with its migration, made over S80\'s,',
            () {
              late LandPool pool;
              late String patch;
              late String s80;

              setUpAll(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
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
                s80 = migrationsIn(berth).single;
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
                await pool.land('S82');
                await pool.untilLanded('S82');
                await pool.world.units.lands;
                // Each rests from S82's ask to remove its trees.
                for (final member in [pool.implementer, pool.reviewer]) {
                  await pool.world.watchWith(member, 'S82 landed as');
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

              test(
                'when S81 is handed in with that patch, '
                'then it\'s refused, saying the migration it follows, S80\'s, isn\'t in main, in a patch before it or in a land that made it again (S496; S496\'s ruling of round 4, 3; S719).',
                () async {
                  final refused = await _refusal(
                    pool.world.units.done(
                      pool.implementer.token,
                      'S81',
                      patch,
                      '',
                    ),
                  );

                  expect(
                    refused,
                    // S80, which it applies over, may be named after it.
                    contains(
                      'and its migration can\'t be made again here: the '
                      'migration it follows, $s80, isn\'t in this tree, in a '
                      'patch before it or in a land that made it again',
                    ),
                  );
                },
              );
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor and the migration of buoy\'s depth, '
            'and S81\'s patch, adding dock\'s berth, its migration, made before that one and holding a person\'s UPDATE, put before it by hand,',
            () {
              late LandPool pool;
              late String patch;
              late String s81;
              late String last;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  _dockWithBerth,
                  sql: 'UPDATE "dock" SET "berth" = \'A\';',
                );
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                s81 = migrationsIn(berth).single;
                last = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: {...harbor.committed, ...depth},
                  passed: const {},
                );
                patch = await pool.world.patchWriting(pool.coordinator, {
                  ...berth,
                  ...harbor.registryByHand([
                    migrationsIn(harbor.committed).single,
                    s81,
                    last,
                  ]),
                });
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

              test(
                'when S81 is handed in with that patch, '
                'then it\'s refused, saying its migration holds SQL the generator doesn\'t make, so it isn\'t made again over main\'s last (S769).',
                () async {
                  final refused = await _refusal(
                    pool.world.units.done(
                      pool.implementer.token,
                      'S81',
                      patch,
                      '',
                    ),
                  );

                  expect(
                    refused,
                    endsWith(
                      ': its migration $s81 holds SQL the generator doesn\'t '
                      'make, so it isn\'t made again over $last',
                    ),
                  );
                },
              );
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80, adding dock\'s berth, landed, '
            'and S81\'s patch, adding buoy\'s depth with its migration made before S80 landed, its definition.json cut to {,',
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
                s81 = migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S80': berth},
                );
                patch = await pool.world.patchWriting(pool.coordinator, {
                  ...depth,
                  'harbor_server/migrations/$s81/definition.json': '{',
                });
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

              test(
                'when S81 is handed in with that patch, '
                'then it\'s refused with the words that say why its migration couldn\'t be judged, and the log that keeps them whole (S496, L540).',
                () async {
                  final refused = await _refusal(
                    pool.world.units.done(
                      pool.implementer.token,
                      'S81',
                      patch,
                      '',
                    ),
                  );

                  expect(
                    refused,
                    endsWith(
                      'and its migration can\'t be made again here: its '
                      'migration $s81 couldn\'t be judged: FormatException: '
                      'Unexpected end of input (at character 2) · its log '
                      '${pool.world.units.files.logOf(pool.coordinator.chatId, 'S81')}',
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 yours, its patch a file holding one newline,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              passed: const {},
            );
            await pool.world.units.add(
              pool.coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'A changed note'),
            );
            await pool.world.watchWith(pool.implementer, 'unit S80 is yours');
            patch = '${pool.scripts}/s80.patch';
            await File(patch).writeAsString('\n');
          });

          test(
            'when you hand it in, '
            'then it is refused, as a patch git reads no change in, not applied as nothing (S496).',
            () async {
              final refused = await _refusal(
                pool.world.units.done(pool.implementer.token, 'S80', patch, ''),
              );

              expect(refused, startsWith('S80\'s patch doesn\'t apply on '));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// What [call] was refused with, as its [AgentException]'s message; null
/// when it wasn't refused (mechanics only).
Future<String?> _refusal(Future<String> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}

const _dockWithBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';
