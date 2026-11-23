@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:test/test.dart';

import '../support/server_process.dart';
import '../support/sqlite_shell.dart';

/// The pause marks' migration (S161, rule B; Chat.pauseMarkBy) on a
/// database from before them: a chat Pause all held then is its Pause
/// all's still, its step owed, so a restart goes on pausing it while it
/// runs, as it did; any other chat owes nothing. The database is written
/// and read with the `sqlite3` command.
void main() {
  group(
    'Given a database before the pause marks with two chats, the first held by Pause all and the second not,',
    () {
      late Directory scratch;
      late String database;
      late List<String> ids;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('migration.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        await sqliteRun(
          database,
          File(
            'migrations/20261122024554964/definition.sql',
          ).readAsStringSync(),
        );
        await sqliteRun(database, '''
INSERT INTO "chat" ("agentKind", "cwd", "createdAt", "avatarSeed", "inPauseAll")
VALUES ('claude', '/work/held', 1794031258000, 'held', 1),
       ('codex', '/work/free', 1794031259000, 'free', 0);
''');
        ids = (await sqliteRun(
          database,
          'SELECT "id" FROM "chat" ORDER BY "id";',
        )).trim().split('\n');
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late String marks;

        setUpAll(() async {
          (readyz, output) = await startAndStop(scratch.path);
          marks = await sqliteRun(
            database,
            'SELECT "id", "inPauseAll", "pauseMarkBy", "pauseMarkOwed" '
            'FROM "chat" ORDER BY "id";',
          );
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test(
          'then the held chat is its Pause all\'s still, owed, and the other owes nothing.',
          () {
            expect(
              marks,
              '${ids[0]}|1|pause-all:before-s161|1\n'
              '${ids[1]}|0||0\n',
              reason: output,
            );
          },
        );
      });
    },
    skip: sqlite3Here == null ? 'no sqlite3 here' : false,
  );
}
