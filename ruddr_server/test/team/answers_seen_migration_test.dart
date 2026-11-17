@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';

/// The one pass over the answers members held from before a coordinator's
/// start typed their first task as its mail (S120): each read its
/// coordinator's words as yours, so each counts as seen at its own time,
/// and no member's earlier answer marks its coordinator's row. A chat of
/// your own keeps its answer, and nothing else of a chat changes.
void main() {
  group(
    'Given a database before the pass with a coordinator, whose own answer came after you saw it, and four members: one never seen with an answer, one seen before its answer, one seen after it and one with none,',
    () {
      late Directory scratch;
      late String database;
      late List<Map<String, Object?>> answersBefore;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('seen.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              'migrations/20261116112243188/definition.sql',
            ).readAsStringSync(),
          );
          db.execute('''
INSERT INTO "chat" ("id", "agentKind", "cwd", "createdAt", "coordinatorChatId", "memberName", "seenAt", "answeredAt")
VALUES (1, 'claude', '/work/a', $_made, NULL, NULL, $_seenBefore, $_answered),
       (2, 'claude', '/work/a', $_made, 1, 'implementer', NULL, $_answered),
       (3, 'codex', '/work/a', $_made, 1, 'reviewer', $_seenBefore, $_answered),
       (4, 'claude', '/work/a', $_made, 1, 'light', $_seenAfter, $_answered),
       (5, 'claude', '/work/a', $_made, 1, 'designer', NULL, NULL);
''');
          answersBefore = _rows(db, _answers);
        } finally {
          db.close();
        }
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late Map<int, Object?> seen;
        late List<Map<String, Object?>> answers;

        setUpAll(() async {
          (readyz, output) = await startAndStop(scratch.path);
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            seen = {
              for (final row in db.select(
                'SELECT "id", "seenAt" FROM "chat" ORDER BY "id"',
              ))
                row['id'] as int: row['seenAt'],
            };
            answers = _rows(db, _answers);
          } finally {
            db.close();
          }
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test(
          'then the member never seen and the one seen before its answer are seen at their answer\'s time, and no later.',
          () {
            expect((seen[2], seen[3]), (_answered, _answered), reason: output);
          },
        );

        test(
          'then the member seen after its answer and the one with none keep their seenAt.',
          () {
            expect((seen[4], seen[5]), (_seenAfter, null), reason: output);
          },
        );

        test(
          'then the coordinator\'s own chat keeps its answer unseen.',
          () {
            expect(seen[1], _seenBefore, reason: output);
          },
        );

        test('then every chat\'s answer stays as it was.', () {
          expect(answers, answersBefore);
        });
      });
    },
  );
}

/// When the chats were made, then seen, then answered, then seen again, in
/// the server's milliseconds.
const _made = 1794031258000;
const _seenBefore = 1794031300000;
const _answered = 1794031400000;
const _seenAfter = 1794031500000;

const _answers =
    'SELECT "id", "answeredAt", "answersReadTo" FROM "chat" ORDER BY "id"';

List<Map<String, Object?>> _rows(Database db, String sql) => [
  for (final row in db.select(sql)) {...row},
];
