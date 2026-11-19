@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';

/// The hash of what a chat's launch left out moves to a column of its own
/// (S124): a Claude chat kept it in `skillsHash` (S121), which holds a
/// Codex session's skills alone from here (S45), so the migration moves
/// it, and no Claude chat reads as changed and relaunches. A Codex chat
/// keeps its skills' hash.
void main() {
  group(
    'Given a database before the move with a Claude chat whose launch left out something, a Codex chat taught its skills, and a Claude chat that left out nothing,',
    () {
      late Directory scratch;
      late String database;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('left-out.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              'migrations/20261117183725063/definition.sql',
            ).readAsStringSync(),
          );
          db.execute('''
INSERT INTO "chat" ("id", "agentKind", "cwd", "createdAt", "skillsHash")
VALUES (1, 'claude', '/work/a', $_made, 'left-out-hash'),
       (2, 'codex', '/work/a', $_made, 'skills-hash'),
       (3, 'claude', '/work/a', $_made, NULL);
''');
        } finally {
          db.close();
        }
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late Map<int, (Object?, Object?)> hashes;

        setUpAll(() async {
          (readyz, output) = await startAndStop(scratch.path);
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            hashes = {
              for (final row in db.select(
                'SELECT "id", "skillsHash", "leftOutHash" FROM "chat" '
                'ORDER BY "id"',
              ))
                row['id'] as int: (row['skillsHash'], row['leftOutHash']),
            };
          } finally {
            db.close();
          }
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test(
          'then the first Claude chat\'s hash is what it left out, and no skills\' hash.',
          () {
            expect(hashes[1], (null, 'left-out-hash'), reason: output);
          },
        );

        test(
          'then the Codex chat keeps its skills\' hash, and left out nothing.',
          () {
            expect(hashes[2], ('skills-hash', null), reason: output);
          },
        );

        test('then the Claude chat that left out nothing has neither.', () {
          expect(hashes[3], (null, null), reason: output);
        });
      });
    },
  );
}

/// When the chats were made, in the server's milliseconds.
const _made = 1794031258000;
