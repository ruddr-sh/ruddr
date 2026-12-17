import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import 'support/harbor.dart';

/// The judge of a patch's migration (S496; S496's ruling of round 4,
/// [MigrationRemakes.comparison]): a migration is the generator's only
/// when its SQL is, byte for byte, what Serverpod's own generator makes
/// from its two definitions, the one before it and its own. Anything
/// else is a person's: a statement added, left out or changed.
void main() {
  group(
    'Given harbor checked out where its migrations are made again, its last migration listing module harbor_features as installed, '
    'and the migration its serverpod_cli then makes of dock\'s berth, which unregisters harbor_features, as the generator writes it,',
    () {
      late MigrationRemakeFolder remakes;
      late ({String before, String version}) made;

      setUpAll(() async {
        remakes = await _remakes();
        made = await _madeIn(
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
            versions: [made.version],
            before: made.before,
            failed: (why) => failure = why,
          );

          expect(verdict, MigrationRemakes.generated, reason: failure);
        },
      );
    },
  );

  group(
    'Given harbor checked out where its migrations are made again, its last migration listing module harbor_features as installed, '
    'and the migration its serverpod_cli then makes of dock\'s berth, a person taking out its removal of harbor_features,',
    () {
      late MigrationRemakeFolder remakes;
      late ({String before, String version}) made;

      setUpAll(() async {
        remakes = await _remakes();
        made = await _madeIn(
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
            versions: [made.version],
            before: made.before,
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
    'Given harbor checked out where its migrations are made again, no migration of it listing module legacy_features, '
    'and the migration its serverpod_cli makes of dock\'s berth, a person\'s removal of legacy_features added where and as the generator writes one,',
    () {
      late MigrationRemakeFolder remakes;
      late ({String before, String version}) made;

      setUpAll(() async {
        remakes = await _remakes();
        made = await _madeIn(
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
            versions: [made.version],
            before: made.before,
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
    'Given harbor checked out where its migrations are made again, its migrations all listing module serverpod as installed, '
    'and the migration its serverpod_cli makes of dock\'s berth, a person\'s removal of serverpod\'s row added where and as the generator writes one,',
    () {
      late MigrationRemakeFolder remakes;
      late ({String before, String version}) made;

      setUpAll(() async {
        remakes = await _remakes();
        made = await _madeIn(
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
            versions: [made.version],
            before: made.before,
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
}

const _dockWithBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';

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

/// A folder where migrations are made again, removed after the tests
/// (mechanics only).
Future<MigrationRemakeFolder> _remakes() async {
  final scratch = await Directory.systemTemp.createTemp('judge.');
  addTearDown(() => scratch.delete(recursive: true));
  return MigrationRemakes(root: scratch.path).of(scratch.path);
}

/// harbor, of dock alone, checked out in [remakes]' tree, its first
/// migration listing [installed] as an installed module when given; then
/// dock set to [dock] and the migration its serverpod_cli makes of it
/// there, its SQL as [written] gives it when given, copied to [remakes]'
/// own as a patch holds it. Returns the first migration's
/// `definition.json` and the version made (mechanics only).
Future<({String before, String version})> _madeIn(
  MigrationRemakeFolder remakes, {
  required String dock,
  String? installed,
  String Function(String sql)? written,
}) async {
  final harbor = await Harbor.make({
    'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
  });
  for (final MapEntry(key: path, value: text) in harbor.committed.entries) {
    final file = File('${remakes.tree}/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }
  final server = '${remakes.tree}/harbor_server';
  final registry = File('$server/migrations/migration_registry.txt');
  final follows = (await registry.readAsLines()).last;
  final before = '$server/migrations/$follows/definition.json';
  if (installed != null) {
    final read =
        jsonDecode(await File(before).readAsString()) as Map<String, dynamic>;
    (read['installedModules'] as List<dynamic>).add({
      'module': installed,
      'version': '20261201000000000',
    });
    await File(before).writeAsString(jsonEncode(read));
  }
  await File('$server/lib/src/dock.spy.yaml').writeAsString(dock);
  for (final step in [
    () => remakes.fetch('harbor_server'),
    () => remakes.create('harbor_server'),
  ]) {
    if (await step() case final why?) throw StateError(why);
  }
  final version = (await registry.readAsLines()).last;
  final own = '${remakes.own}/harbor_server/migrations/$version';
  await Directory(own).create(recursive: true);
  for (final name in ['definition.json', 'migration.json', 'migration.sql']) {
    await File('$server/migrations/$version/$name').copy('$own/$name');
  }
  if (written != null) {
    final sql = File('$own/migration.sql');
    final text = await sql.readAsString();
    final changed = written(text);
    if (changed == text) throw StateError('the SQL was left as it was');
    await sql.writeAsString(changed);
  }
  return (before: before, version: version);
}
