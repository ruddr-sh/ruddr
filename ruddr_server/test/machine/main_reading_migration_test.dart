@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';

/// The pass that makes Main's kept windows each agent's (S381;
/// other-agents.md, Kept across a restart): the one record kept before it,
/// Claude's Main's (S315), is Claude's after it, its windows and when as
/// they were, so Providers shows what it showed, with nothing for you to do
/// (AGENTS.md, Agents survive every change).
void main() {
  group(
    'Given a database before the pass with Main\'s windows kept, its week 54% used, read at 10:20,',
    () {
      late Directory scratch;
      late String database;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('main_reading.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              'migrations/20261207191343294/definition.sql',
            ).readAsStringSync(),
          );
          db.execute('''
INSERT INTO "main_reading" ("id", "windows", "readAt")
VALUES (1, '$_windows', $_read);
''');
        } finally {
          db.close();
        }
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late List<Map<String, Object?>> rows;

        setUpAll(() async {
          (readyz, output) = await startAndStop(scratch.path);
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            rows = [
              for (final row in db.select(
                'SELECT "id", "agentKind", "windows", "readAt" '
                'FROM "main_reading" ORDER BY "id"',
              ))
                {...row},
            ];
          } finally {
            db.close();
          }
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test(
          'then the record is Claude\'s Main\'s, its windows and when as they were.',
          () {
            expect(rows, [
              {
                'id': 1,
                'agentKind': 'claude',
                'windows': _windows,
                'readAt': _read,
              },
            ]);
          },
        );
      });
    },
  );
}

/// When Main's windows were read, 10:20 on 7 December 2026, in the
/// server's milliseconds.
const _read = 1796638800000;

/// Main's windows as the server kept them: its week 54% used.
const _windows =
    '[{"__className__":"UsageWindow","vendor":"claude","kind":"week",'
    '"usedPercent":54.0,"minutes":10080}]';
