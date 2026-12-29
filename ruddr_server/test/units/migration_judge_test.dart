import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import 'support/harbor.dart';

/// The judge of a patch's migration (S496; S496's ruling of round 4,
/// [MigrationRemakes.comparison]): a migration is the generator's only
/// when its SQL is, byte for byte, what Serverpod's own generator makes
/// from its two definitions, the one it was made over and its own, that
/// one looked for among those before it (S769). Anything else is a
/// person's: a statement added, left out or changed.
void main() {
  group(
    'Given harbor checked out where its migrations are made again,',
    () {
      late Harbor harbor;
      late MigrationRemakeFolder remakes;

      setUpAll(() async {
        harbor = await Harbor.make({
          'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
        });
        remakes = await _checkedOut(harbor);
      });

      group(
        'its last migration listing module harbor_features as installed, '
        'and the migration its serverpod_cli then makes of dock\'s berth, which unregisters harbor_features, as the generator writes it,',
        () {
          late ({String before, String version}) made;

          setUpAll(() async {
            made = await _made(
              harbor,
              remakes,
              installed: 'harbor_features',
              dock: _dockWithBerth,
            );
          });

          test(
            'when the judge reads it over harbor\'s last, '
            'then it is the generator\'s (S496; S496\'s ruling of round 4).',
            () async {
              String? failure;

              final verdict = await remakes.judge(
                'harbor_server',
                befores: {
                  made.version: [made.before],
                },
                failed: (why) => failure = why,
              );

              expect(verdict, MigrationRemakes.generated, reason: failure);
            },
          );
        },
      );

      group(
        'its last migration listing module harbor_features as installed, '
        'and the migration its serverpod_cli then makes of dock\'s berth, a person taking out its removal of harbor_features,',
        () {
          late ({String before, String version}) made;

          setUpAll(() async {
            made = await _made(
              harbor,
              remakes,
              installed: 'harbor_features',
              dock: _dockWithBerth,
              written: (sql) => sql.replaceFirst(
                '\n--\n'
                    '-- MIGRATION VERSION FOR \'harbor_features\'\n'
                    '--\n'
                    'DELETE FROM "serverpod_migrations" '
                    'WHERE "module" IN (\'harbor_features\');\n',
                '',
              ),
            );
          });

          test(
            'when the judge reads it over harbor\'s last, '
            'then it holds SQL the generator doesn\'t make (S496; S496\'s ruling of round 4).',
            () async {
              final verdict = await remakes.judge(
                'harbor_server',
                befores: {
                  made.version: [made.before],
                },
                failed: fail,
              );

              expect(
                verdict,
                'its migration ${made.version} holds SQL the generator doesn\'t '
                'make',
              );
            },
          );
        },
      );

      group(
        'the migration its serverpod_cli makes of dock\'s berth, over its last, '
        'and a sibling\'s definition, which has dock\'s pier,',
        () {
          late ({String before, String version}) made;
          late String siblings;

          setUpAll(() async {
            final sibling = await _made(harbor, remakes, dock: _dockWithPier);
            siblings = '${remakes.path}/before/pier.json';
            await File(
              '${remakes.own}/harbor_server/migrations/${sibling.version}/'
              'definition.json',
            ).copy(siblings);
            made = await _made(harbor, remakes, dock: _dockWithBerth);
          });

          test(
            'when the judge reads it over the sibling\'s and then harbor\'s last, '
            'then it is the generator\'s (S769).',
            () async {
              String? failure;

              final verdict = await remakes.judge(
                'harbor_server',
                befores: {
                  made.version: [siblings, made.before],
                },
                failed: (why) => failure = why,
              );

              expect(verdict, MigrationRemakes.generated, reason: failure);
            },
          );

          test(
            'when the judge reads it over the sibling\'s alone, '
            'then it holds SQL the generator doesn\'t make (S496; S496\'s ruling of round 4).',
            () async {
              final verdict = await remakes.judge(
                'harbor_server',
                befores: {
                  made.version: [siblings],
                },
                failed: fail,
              );

              expect(
                verdict,
                'its migration ${made.version} holds SQL the generator doesn\'t '
                'make',
              );
            },
          );
        },
      );

      group(
        'and the migrations its serverpod_cli makes of dock\'s berth and of its pier, each over harbor\'s last, a person\'s removal of legacy_features added to the pier\'s,',
        () {
          late ({String before, String version}) berth;
          late ({String before, String version}) pier;

          setUpAll(() async {
            berth = await _made(harbor, remakes, dock: _dockWithBerth);
            pier = await _made(
              harbor,
              remakes,
              dock: _dockWithPier,
              written: (sql) => _removing(sql, 'legacy_features'),
            );
          });

          test(
            'when the judge reads both, each over harbor\'s last, '
            'then it is the pier\'s that holds SQL the generator doesn\'t make (S769).',
            () async {
              final verdict = await remakes.judge(
                'harbor_server',
                befores: {
                  berth.version: [berth.before],
                  pier.version: [pier.before],
                },
                failed: fail,
              );

              expect(
                verdict,
                'its migration ${pier.version} holds SQL the generator doesn\'t '
                'make',
              );
            },
          );
        },
      );

      group(
        'no migration of it listing module legacy_features, '
        'and the migration its serverpod_cli makes of dock\'s berth, a person\'s removal of legacy_features added where and as the generator writes one,',
        () {
          late ({String before, String version}) made;

          setUpAll(() async {
            made = await _made(
              harbor,
              remakes,
              dock: _dockWithBerth,
              written: (sql) => _removing(sql, 'legacy_features'),
            );
          });

          test(
            'when the judge reads it over harbor\'s last, '
            'then it holds SQL the generator doesn\'t make, which a remake would lose (S496; S496\'s ruling of round 4).',
            () async {
              final verdict = await remakes.judge(
                'harbor_server',
                befores: {
                  made.version: [made.before],
                },
                failed: fail,
              );

              expect(
                verdict,
                'its migration ${made.version} holds SQL the generator doesn\'t '
                'make',
              );
            },
          );
        },
      );

      group(
        'its migrations all listing module serverpod as installed, '
        'and the migration its serverpod_cli makes of dock\'s berth, a person\'s removal of serverpod\'s row added where and as the generator writes one,',
        () {
          late ({String before, String version}) made;

          setUpAll(() async {
            made = await _made(
              harbor,
              remakes,
              dock: _dockWithBerth,
              written: (sql) => _removing(sql, 'serverpod'),
            );
          });

          test(
            'when the judge reads it over harbor\'s last, '
            'then it holds SQL the generator doesn\'t make, which a remake would lose (S496; S496\'s ruling of round 4).',
            () async {
              final verdict = await remakes.judge(
                'harbor_server',
                befores: {
                  made.version: [made.before],
                },
                failed: fail,
              );

              expect(
                verdict,
                'its migration ${made.version} holds SQL the generator doesn\'t '
                'make',
              );
            },
          );
        },
      );
    },
  );
}

const _dockWithBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';

const _dockWithPier =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  pier: String?\n';

/// [sql] with the removal of [module]'s migration rows added before its
/// `COMMIT;`, where and as the generator writes one.
String _removing(String sql, String module) => sql.replaceFirst(
  RegExp(r'COMMIT;\s*$'),
  '--\n'
  '-- MIGRATION VERSION FOR \'$module\'\n'
  '--\n'
  'DELETE FROM "serverpod_migrations" WHERE "module" IN (\'$module\');\n'
  '\n'
  'COMMIT;\n',
);

/// The folder harbor's migrations are made again in, its tree holding what
/// harbor commits, its packages fetched (mechanics only).
Future<MigrationRemakeFolder> _checkedOut(Harbor harbor) async {
  final remakes = (await harbor.remakes()).of('harbor');
  for (final MapEntry(key: path, value: text) in harbor.committed.entries) {
    final file = File('${remakes.tree}/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }
  if (await remakes.fetch('harbor_server') case final why?) {
    throw StateError(why);
  }
  return remakes;
}

/// The migration harbor's serverpod_cli makes of dock set to [dock], over
/// its first migration, which lists [installed] as an installed module when
/// given; its SQL as [written] gives it when given, and its files in
/// [remakes]' own, as a patch holds them. Returns the first migration's
/// `definition.json`, in a file of this migration's alone, and the version
/// made (mechanics only).
Future<({String before, String version})> _made(
  Harbor harbor,
  MigrationRemakeFolder remakes, {
  required String dock,
  String? installed,
  String Function(String sql)? written,
}) async {
  final first = migrationsIn(harbor.committed).single;
  final follows = 'harbor_server/migrations/$first/definition.json';
  final definition =
      jsonDecode(harbor.committed[follows]!) as Map<String, dynamic>;
  if (installed != null) {
    (definition['installedModules'] as List<dynamic>).add({
      'module': installed,
      'version': '20261201000000000',
    });
  }
  final made = await harbor.changing(
    'dock',
    dock,
    over: {follows: jsonEncode(definition)},
  );
  final version = migrationsIn(made).single;
  final sql = 'harbor_server/migrations/$version/migration.sql';
  if (written != null) {
    final changed = written(made[sql]!);
    if (changed == made[sql]) throw StateError('the SQL was left as it was');
    made[sql] = changed;
  }
  final before = '${remakes.path}/before/$version.json';
  for (final MapEntry(key: path, value: text) in {
    before: jsonEncode(definition),
    for (final MapEntry(key: path, value: text) in made.entries)
      '${remakes.own}/$path': text,
  }.entries) {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }
  return (before: before, version: version);
}
