@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';

/// The pass that makes Claude's subscriptions each agent's (S319;
/// subscriptions.md, One machine for every agent): each one kept before
/// it is Claude's after it, its token, plan and windows as they were, with
/// no login file, so every chat on one launches on it as before, with
/// nothing for you to do (AGENTS.md, Agents survive every change).
void main() {
  group(
    'Given a database before the pass with Claude\'s Second, on Max, its windows read, and Third, removed,',
    () {
      late Directory scratch;
      late String database;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('subscriptions.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              'migrations/20261205000928592/definition.sql',
            ).readAsStringSync(),
          );
          db.execute('''
INSERT INTO "claude_subscription" ("id", "name", "token", "addedAt", "tokenEndsAt", "removedAt", "windows", "readAt", "plan")
VALUES (1, 'Second', 'sk-ant-oat01-second-made-up', $_added, $_ends, NULL, '$_windows', $_read, 'max'),
       (2, 'Third', '', $_added, $_ends, $_removed, NULL, NULL, NULL);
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
                'SELECT "id", "agentKind", "name", "token", "loginFile", '
                '"tokenEndsAt", "removedAt", "windows", "readAt", "plan" '
                'FROM "claude_subscription" ORDER BY "id"',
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
          'then Second is Claude\'s, with its token, plan and windows as they were, and no login file.',
          () {
            expect(rows.first, {
              'id': 1,
              'agentKind': 'claude',
              'name': 'Second',
              'token': 'sk-ant-oat01-second-made-up',
              'loginFile': null,
              'tokenEndsAt': _ends,
              'removedAt': null,
              'windows': _windows,
              'readAt': _read,
              'plan': 'max',
            });
          },
        );

        test('then Third is Claude\'s, still removed.', () {
          expect(
            (rows.last['agentKind'], rows.last['name'], rows.last['removedAt']),
            ('claude', 'Third', _removed),
          );
        });
      });
    },
  );
}

/// When the subscriptions were added, their tokens end, Second's windows
/// were read and Third was removed, in the server's milliseconds.
const _added = 1795939200000;
const _ends = 1827475200000;
const _read = 1796025600000;
const _removed = 1796112000000;

/// Second's windows as the server kept them: its week 30% used.
const _windows =
    '[{"__className__":"UsageWindow","vendor":"claude","kind":"week",'
    '"usedPercent":30.0,"minutes":10080}]';
