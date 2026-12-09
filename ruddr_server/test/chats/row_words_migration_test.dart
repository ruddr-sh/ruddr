import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// The words a chat's row names as its line (S380), which a server before
/// it never kept with its row's read: its migration adds them, and takes
/// each kept read's marks away, so the next start reads that row's
/// transcripts' end whole, as a read never kept, and finds them, while the
/// rest of its read serves the row at once.
void main() {
  group(
    'Given a database from before S380 whose chat\'s row\'s read reached 4096 bytes of its transcript, with its latest message "Done with the parser.",',
    () {
      late Directory scratch;
      late Database db;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('words.');
        addTearDown(() => scratch.delete(recursive: true));
        db = sqlite3.open('${scratch.path}/ruddr_dev.db');
        addTearDown(db.close);
        db.execute(
          File(
            'migrations/20261208222517597/definition.sql',
          ).readAsStringSync(),
        );
        final marks = jsonEncode([
          {
            'path': '/home/you/.claude/projects/app/s1.jsonl',
            'size': 4096,
            'readTo': 4096,
          },
        ]);
        db.execute('''
INSERT INTO "chat" ("id", "agentKind", "cwd", "createdAt")
VALUES (1, 'claude', '/work/app', $_made);
INSERT INTO "chat_row_read" ("chatId", "readFrom", "latestMessage", "latestMessageAt", "at")
VALUES (1, '$marks', 'Done with the parser.', $_parsed, $_kept);
''');
      });

      group('when its migration applies,', () {
        late Map<String, Object?> read;

        setUpAll(() {
          db.execute(
            File(
              'migrations/20261209004545885/migration.sql',
            ).readAsStringSync(),
          );
          read = db
              .select(
                'SELECT "readFrom", "latestMessage", "latestWords" '
                'FROM "chat_row_read" WHERE "chatId" = 1',
              )
              .single;
        });

        test(
          'then its read reaches no transcript, so the next start reads its transcripts\' end whole.',
          () {
            expect(jsonDecode(read['readFrom']! as String), isEmpty);
          },
        );

        test(
          'then the rest of its read stays, "Done with the parser." with no words kept yet.',
          () {
            expect(
              [read['latestMessage'], read['latestWords']],
              ['Done with the parser.', null],
            );
          },
        );
      });
    },
  );
}

/// When the chat was made, its agent wrote "Done with the parser.", and its
/// row's read was kept, in the server's milliseconds.
const _made = 1796500000000;
const _parsed = 1796500100000;
const _kept = 1796500200000;
