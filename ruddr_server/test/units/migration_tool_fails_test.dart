import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/starts/limits.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/land_pool.dart';
import 'support/unit_world.dart' show briefOf;

/// A patch's migration that can't be made again, as one of the tools that
/// make it fails (L540): its refusal gives the tool's own reason, the last
/// line of its errors, or of its output where it wrote none, and names the
/// log that keeps all it printed. A tool that ended with Ruddr's own stop
/// says nothing of the patch: its hand-in is asked for again, and its
/// review and its land go on once Ruddr is back.
void main() {
  withServerpod(
    'A migration\'s tool that fails',
    (sessionBuilder, _) {
      group(
        'Given S81, whose migration must be made again over main\'s, '
        'and a dart pub get that never answers, which has a second,',
        () {
          late LandPool pool;
          late String patch;

          setUp(() async {
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await _remakesWith(
                pubGet: 'exec sleep 600',
                within: const Duration(seconds: 1),
              ),
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: _first,
              passed: const {},
            );
            patch = await pool.world.patchWriting(pool.coordinator, _ownThird);
            await _commit(pool, _second);
            await _startsS81(pool);
          });

          test(
            'when S81 is handed in, '
            'then it\'s refused, saying why.',
            () async {
              final refused = await _refusal(
                pool.world.units.done(pool.implementer.token, 'S81', patch, ''),
              );

              expect(
                refused,
                endsWith(
                  'and its migration can\'t be made again here: dart pub get: '
                  'it took more than 1 s, and was ended · its log '
                  '${_logOfS81(pool)}',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S81, whose migration must be made again over main\'s, '
        'and a dart pub get that prints "Resolving dependencies..." on its output and "Because tide_server depends on ferry ^0.2.0 which doesn\'t match any versions, version solving failed." in its errors, and fails,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await _remakesWith(
                pubGet: '''
echo "Resolving dependencies..."
echo "Because tide_server depends on ferry ^0.2.0 which doesn't match any versions, version solving failed." >&2
exit 65''',
              ),
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: _first,
              passed: const {},
            );
            patch = await pool.world.patchWriting(pool.coordinator, _ownThird);
            await _commit(pool, _second);
            await _startsS81(pool);
          });

          group('when S81 is handed in,', () {
            late String? refused;

            setUpAll(() async {
              refused = await _refusal(
                pool.world.units.done(
                  pool.implementer.token,
                  'S81',
                  patch,
                  '',
                ),
              );
            });

            test(
              'then the refusal\'s reason is what pub said in its errors, and it names its log.',
              () {
                expect(
                  refused,
                  endsWith(
                    'and its migration can\'t be made again here: dart pub '
                    'get: Because tide_server depends on ferry ^0.2.0 which '
                    'doesn\'t match any versions, version solving failed. · '
                    'its log ${_logOfS81(pool)}',
                  ),
                );
              },
            );

            test('then its log holds all that pub printed.', () {
              expect(
                File(_logOfS81(pool)).readAsLinesSync().skip(1),
                [
                  'Resolving dependencies...',
                  'Because tide_server depends on ferry ^0.2.0 which doesn\'t '
                      'match any versions, version solving failed.',
                ],
              );
            });
          });
        },
      );

      group(
        'Given S81, whose migration must be made again over main\'s, '
        'and a dart pub get that prints "Resolving dependencies..." and then "The lock file is held." on its output, nothing in its errors, and fails,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await _remakesWith(
                pubGet: '''
echo "Resolving dependencies..."
echo "The lock file is held."
exit 1''',
              ),
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: _first,
              passed: const {},
            );
            patch = await pool.world.patchWriting(pool.coordinator, _ownThird);
            await _commit(pool, _second);
            await _startsS81(pool);
          });

          test(
            'when S81 is handed in, '
            'then the refusal\'s reason is the last line of pub\'s output.',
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
                contains(
                  'and its migration can\'t be made again here: dart pub get: '
                  'The lock file is held. · its log ',
                ),
              );
            },
          );
        },
      );

      group(
        'Given S81, passed, whose migration must be made again over main\'s since, '
        'and a dart pub get that prints "Resolving dependencies..." on its output and "No package ferry in the cache." in its errors, and fails,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await _remakesWith(
                pubGet: '''
echo "Resolving dependencies..."
echo "No package ferry in the cache." >&2
exit 66''',
              ),
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: _first,
              passed: {'S81': _ownThird},
            );
            await _commit(pool, _second);
          });

          group('when you land S81,', () {
            late String findings;
            late String log;

            setUpAll(() async {
              await pool.land('S81');
              await pool.untilBack('S81');
              findings = (await pool.world.lineIn(
                pool.implementer,
                'unit S81 findings',
              )).join('\n');
              log = '${(await pool.landOf('S81')).worktree}.log';
            });

            test(
              'then S81 goes back with what pub said in its errors, and its land\'s log named.',
              () {
                expect(
                  findings,
                  allOf(
                    contains('dart pub get: No package ferry in the cache.'),
                    contains('its log $log'),
                  ),
                );
              },
            );

            test('then its land\'s log holds all that pub printed.', () {
              expect(File(log).readAsLinesSync().skip(1), [
                'Resolving dependencies...',
                'No package ferry in the cache.',
              ]);
            });
          });
        },
      );

      group(
        'Given S81, whose migration must be made again over main\'s, '
        'and a dart pub get that ends with Ruddr\'s own stop, as it resolves,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await _remakesWith(pubGet: _endsWithRuddr),
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: _first,
              passed: const {},
            );
            patch = await pool.world.patchWriting(pool.coordinator, _ownThird);
            await _commit(pool, _second);
            await _startsS81(pool);
          });

          test(
            'when S81 is handed in, '
            'then it\'s asked for again once Ruddr is back, and no conflict is told.',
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
                'Ruddr is restarting, so S81 wasn\'t handed in: hand it in '
                'again once it\'s back',
              );
            },
          );
        },
      );

      group(
        'Given S81, passed, whose migration must be made again over main\'s since, '
        'and its land under way, whose dart pub get ended with Ruddr\'s own stop,',
        () {
          late LandPool pool;
          late File stopping;

          setUpAll(() async {
            final tools = await scratchFolder('tools');
            stopping = await File('$tools/stopping').create();
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await _remakesWith(
                pubGet:
                    '''
if [ -e '${stopping.path}' ]; then
  : > '$tools/ended'
  $_endsWithRuddr
fi''',
              ),
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: _first,
              passed: {'S81': _ownThird},
            );
            await _commit(pool, _second);
            await pool.land('S81');
            await until(
              File('$tools/ended').existsSync,
              what: 'pub get ended with Ruddr',
            );
            // Whatever its land made of it is written before Ruddr is back.
            await pool.world.units.lands;
          });

          group('when Ruddr is back,', () {
            late String registry;

            setUpAll(() async {
              await stopping.delete();
              await pool.world.restart();
              await pool.untilLanded('S81');
              registry = await pool.world.git(pool.repository, [
                'show',
                'main:$_registry',
              ]);
            });

            test(
              'then S81 lands, its migration made again after main\'s last.',
              () {
                expect(registry.trim().split('\n'), [
                  '20260101000000000',
                  '20260102000000000',
                  _madeAgain,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given S81, handed in, whose migration must be made again over main\'s for its review\'s worktree, '
        'and a dart pub get there that ended with Ruddr\'s own stop,',
        () {
          late LandPool pool;
          late File stopping;

          setUpAll(() async {
            final tools = await scratchFolder('tools');
            stopping = await File('$tools/stopping').create();
            pool = await LandPool.start(
              sessionBuilder,
              remakes: await _remakesWith(
                // Its hand-in's own make, in the checks' folder, works.
                pubGet:
                    '''
case "\$PWD" in
  */checks/*) ;;
  *)
    if [ -e '${stopping.path}' ]; then
      : > '$tools/ended'
      $_endsWithRuddr
    fi ;;
esac''',
              ),
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              committed: _first,
              passed: const {},
            );
            final patch = await pool.world.patchWriting(
              pool.coordinator,
              _ownThird,
            );
            await _commit(pool, _second);
            await _startsS81(pool);
            await pool.world.units.done(
              pool.implementer.token,
              'S81',
              patch,
              '',
            );
            await until(
              File('$tools/ended').existsSync,
              what: 'pub get ended with Ruddr',
            );
          });

          group('when Ruddr is back,', () {
            late TeamUnit unit;

            setUpAll(() async {
              await stopping.delete();
              await pool.world.restart();
              await pool.world.watchWith(
                pool.reviewer,
                'unit S81 to review, round 1',
              );
              unit = await pool.world.unitOf(pool.coordinator, 'S81');
            });

            test(
              'then S81 is in its reviewer\'s hand, never back with its member.',
              () {
                expect(
                  [unit.status, unit.round],
                  [UnitStatus.review, 1],
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

const _registry = 'tide_server/migrations/migration_registry.txt';

/// The migration the stand-in generator makes.
const _madeAgain = '20260104000000000';

/// What a stop of Ruddr's service does to a tool of its own, as a shell's
/// lines: told to end, it goes with no errors written.
const _endsWithRuddr = '''echo "Resolving dependencies..."
  kill -TERM \$\$''';

/// main's first files: tide_server, a Serverpod server package by its
/// generator's settings and its pubspec, at its first migration.
const _first = {
  'tide_server/pubspec.yaml':
      'name: tide_server\ndev_dependencies:\n  serverpod_cli: 4.2.0\n',
  'tide_server/pubspec.lock':
      'packages:\n  serverpod_cli:\n    version: "4.2.0"\n',
  'tide_server/config/generator.yaml': 'type: server\n',
  _registry: '20260101000000000\n',
  'tide_server/migrations/20260101000000000/migration.sql': '-- the first\n',
  'tide_server/migrations/20260101000000000/definition.json': '{}\n',
};

/// The second migration, a sibling's, which main holds once S81's patch
/// was made.
const _second = {
  _registry: '20260101000000000\n20260102000000000\n',
  'tide_server/migrations/20260102000000000/migration.sql': '-- the second\n',
  'tide_server/migrations/20260102000000000/definition.json': '{}\n',
};

/// S81's own, made after main's first.
const _ownThird = {
  _registry: '20260101000000000\n20260103000000000\n',
  'tide_server/migrations/20260103000000000/migration.sql': '-- its own\n',
  'tide_server/migrations/20260103000000000/definition.json': '{}\n',
};

/// Where migrations are made again, by a stand-in `dart` whose `pub get`
/// runs [pubGet], a shell's lines, whose judge finds every migration the
/// generator's, and whose generator makes [_madeAgain], each given [within]
/// for it (mechanics only).
Future<MigrationRemakes> _remakesWith({
  required String pubGet,
  Duration within = makesWithin,
}) async {
  final folder = await scratchFolder('dart');
  final dart = writeExecutable('$folder/dart', '''
#!/bin/sh
case "\$*" in
  'pub get --offline')
$pubGet
    ;;
  'compile kernel '*)
    for last; do :; done
    : > "\$last" ;;
  *create-migration)
    mkdir -p migrations/$_madeAgain
    echo '-- made again' > migrations/$_madeAgain/migration.sql
    echo '{}' > migrations/$_madeAgain/definition.json
    echo $_madeAgain >> migrations/migration_registry.txt ;;
esac
''');
  return MigrationRemakes(
    root: await scratchFolder('remakes'),
    dart: dart.path,
    within: within,
  );
}

/// Commits [files] on main in the coordinator's repository (mechanics
/// only).
Future<void> _commit(LandPool pool, Map<String, String> files) async {
  for (final MapEntry(key: path, value: text) in files.entries) {
    await File('${pool.repository}/$path').create(recursive: true);
    await File('${pool.repository}/$path').writeAsString(text);
  }
  await pool.world.git(pool.repository, ['add', ...files.keys]);
  await pool.world.git(pool.repository, [
    'commit',
    '-q',
    '-m',
    'A sibling\'s migration',
  ]);
}

/// S81 given to server-implementer, who has its line (mechanics only).
Future<void> _startsS81(LandPool pool) async {
  await pool.world.units.add(
    pool.coordinator.token,
    member: 'server-implementer',
    brief: briefOf('S81', 'Reviewed'),
  );
  await pool.world.watchWith(pool.implementer, 'unit S81 is yours');
}

/// Where S81's hand-in's log is kept (mechanics only).
String _logOfS81(LandPool pool) =>
    pool.world.units.files.logOf(pool.coordinator.chatId, 'S81');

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
