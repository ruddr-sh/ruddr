@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';
import '../support/sqlite_shell.dart';

/// The migration that makes the compaction table the records' history
/// (S190; compaction.md, One path): S165's fields and the idle rule's
/// dropped rows go, and so does a row S165 kept but never handed to hc; each
/// row kept names its line from its handoff, seen, its end unknown so its
/// line still finds it. The database is written and read with the
/// `sqlite3` command.
void main() {
  group(
    'Given a database before the history, with a chat whose rows are an idle /compact asked at 9:00 and handed to hc at 9:01, a dropped idle stretch from 10:00, one S165 asked at 11:00 and never handed, and one of yours from before S165 at 12:00,',
    () {
      final day = DateTime.utc(2026, 11, 24);
      int ms(int hour, [int minute = 0]) => day
          .add(Duration(hours: hour, minutes: minute))
          .millisecondsSinceEpoch;
      late Directory scratch;
      late String database;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('migration.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        await sqliteRun(
          database,
          File(
            'migrations/20261125214705749/definition.sql',
          ).readAsStringSync(),
        );
        final record = jsonEncode(
          AgentMachine.recordOf(
            AgentColumns(endedAt: day),
            kind: AgentKind.claude,
            session: true,
            at: day,
            cause: const Cause(Asker.you, 'Stop'),
          ).toJson(),
        );
        await sqliteRun(database, '''
INSERT INTO "chat" ("agentKind", "cwd", "createdAt", "avatarSeed", "sessionId", "agentRecord")
VALUES ('claude', '/work/s190', ${ms(8)}, 's190', 's190-history', '${record.replaceAll("'", "''")}');
INSERT INTO "compaction" ("chatId", "cause", "at", "dropped", "state", "handedAt")
VALUES (1, 'idle', ${ms(9)}, 0, 'done', ${ms(9, 1)}),
       (1, 'idle', ${ms(10)}, 1, 'done', NULL),
       (1, 'agent', ${ms(11)}, 0, 'asked', NULL),
       (1, 'you', ${ms(12)}, 0, NULL, NULL);
''');
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late List<String> columns;
        late String rows;

        setUpAll(() async {
          (readyz, output) = await startAndStop(scratch.path);
          columns = (await sqliteRun(
            database,
            'SELECT "name" FROM pragma_table_info(\'compaction\') '
            'ORDER BY "name";',
          )).trim().split('\n');
          rows = await sqliteRun(
            database,
            'SELECT "cause", "at", "seen", "endedAt" FROM "compaction" '
            'ORDER BY "id";',
          );
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test('then the compaction table has none of S165\'s fields.', () {
          expect(
            columns.toSet().intersection({
              'dropped',
              'state',
              'key',
              'after',
              'command',
              'foci',
              'typed',
              'asks',
              'holdsFrom',
              'handedAt',
            }),
            isEmpty,
            reason: output,
          );
        });

        test(
          'then the handed one is kept at 9:01 and yours at 12:00, each seen with no end, the dropped and the unhanded gone.',
          () {
            expect(
              rows.trim().split('\n'),
              [
                'idle|${ms(9, 1)}|1|',
                'you|${ms(12)}|1|',
              ],
              reason: output,
            );
          },
        );
      });
    },
  );
}
