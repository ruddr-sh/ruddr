import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// The last migration of the version an update goes back to: the one that
/// runs as this one goes in. It moves on with each part that's installed.
const _versionBefore = '20261230121844780';

/// An update that fails goes back to the version before it, on your data as
/// this one left it (S862). That version's selects name each column of its
/// models, so one that went stops it as it starts, though none of its code
/// reads what the column holds (S995).
void main() {
  group(
    'Given data of the version before, with atlas\'s chat, its "heldLineId" and its "heldDequeues" filled,',
    () {
      late Database data;
      late Set<String> columnsBefore;
      late List<Map<String, Object?>> chatsBefore;

      setUpAll(() {
        data = sqlite3.openInMemory();
        addTearDown(data.close);
        data
          ..execute(_sqlOf(_versionBefore, 'definition'))
          ..execute('''
INSERT INTO "chat" ("agentKind", "cwd", "createdAt", "avatarSeed", "name", "sessionId", "heldLineId", "heldDequeues")
VALUES ('claude', '/work/atlas', 1798137600000, 'as56', 'Atlas', 'session-a', 'line-9', '[{"__className__":"HeldDequeue","text":"Go on.","at":"2026-12-24T18:40:00.000Z"}]');
''');
        columnsBefore = _columnsOf(data);
        chatsBefore = _chatsIn(data, columnsBefore);
      });

      group('when this version\'s migrations have changed it,', () {
        late Set<String> columns;
        late Set<String> needed;
        late List<Map<String, Object?>> chats;

        setUpAll(() {
          for (final migration in _migrationsAfter(_versionBefore)) {
            data.execute(_sqlOf(migration, 'migration'));
          }
          columns = _columnsOf(data);
          needed = _columnsOf(data, needed: true);
          chats = _chatsIn(data, columns.intersection(columnsBefore));
        });

        test('then each column the version before selects is there.', () {
          expect(columnsBefore.difference(columns), isEmpty);
        });

        test('then atlas\'s chat reads as it did.', () {
          expect(chats, chatsBefore);
        });

        test(
          'then no table of the version before needs a column it doesn\'t write.',
          () {
            final tables = {
              for (final column in columnsBefore) _tableOf(column),
            };

            expect(
              needed
                  .difference(columnsBefore)
                  .where((column) => tables.contains(_tableOf(column))),
              isEmpty,
            );
          },
        );
      });
    },
  );
}

/// The migrations after [version], in the order the server applies them.
List<String> _migrationsAfter(String version) {
  final all = [
    for (final line in File(
      'migrations/migration_registry.txt',
    ).readAsLinesSync())
      if (line.trim().isNotEmpty && !line.startsWith('#')) line.trim(),
  ];
  return all.sublist(all.indexOf(version) + 1);
}

String _sqlOf(String version, String file) =>
    File('migrations/$version/$file.sql').readAsStringSync();

/// The columns of [data]'s tables, each as `<table>.<column>`; with [needed],
/// those a new row must bring, as they take no null and have no default.
Set<String> _columnsOf(Database data, {bool needed = false}) => {
  for (final row in data.select(
    'SELECT t."name" AS "table", c."name" AS "column" '
    'FROM sqlite_schema AS t, pragma_table_info(t."name") AS c '
    'WHERE t."type" = \'table\''
    '${needed ? ' AND c."notnull" = 1 AND c."dflt_value" IS NULL' : ''}',
  ))
    '${row['table']}.${row['column']}',
};

String _tableOf(String column) => column.split('.').first;

/// The chats in [data], with what those of [columns] that are theirs hold.
List<Map<String, Object?>> _chatsIn(Database data, Set<String> columns) {
  final theirs = [
    for (final column in columns)
      if (_tableOf(column) == 'chat') '"${column.split('.').last}"',
  ];
  return [
    for (final row in data.select('SELECT ${theirs.join(', ')} FROM "chat"'))
      {...row},
  ];
}
