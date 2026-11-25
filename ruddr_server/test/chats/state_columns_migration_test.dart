@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';
import '../support/sqlite_shell.dart';

/// The migration that drops a chat row's state columns (S170), which only
/// its record's projection wrote since S167: on a database from before it,
/// the columns go, and each row keeps its record, or, with none, as in a
/// backup restored from before its record, gets the one S167's start made
/// from its columns, its pause, its archive and Pause all's hold kept. The
/// database is written and read with the `sqlite3` command.
void main() {
  group(
    'Given a database before the state columns went, with a chat paused on session "s170-kept" with its record, and two from before their records, one paused at 9:00 and archived at 10:00 on "s170-archived", the other held by Pause all as it runs in hc terminal "t9" on "s170-held",',
    () {
      final pausedAt = DateTime.utc(2026, 11, 24, 9);
      final archivedAt = DateTime.utc(2026, 11, 24, 10);
      late Directory scratch;
      late String database;
      late String record;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('migration.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        await sqliteRun(
          database,
          File(
            'migrations/20261123185048536/definition.sql',
          ).readAsStringSync(),
        );
        record = jsonEncode(
          AgentMachine.recordOf(
            AgentColumns(pausedAt: pausedAt),
            kind: AgentKind.claude,
            session: true,
            at: pausedAt,
            cause: const Cause(Asker.you, 'Pause'),
          ).toJson(),
        );
        final paused = pausedAt.millisecondsSinceEpoch;
        final archived = archivedAt.millisecondsSinceEpoch;
        await sqliteRun(database, '''
INSERT INTO "chat" ("agentKind", "cwd", "createdAt", "avatarSeed", "sessionId", "pausedAt", "archivedAt", "hcAddress", "inPauseAll", "agentRecord")
VALUES ('claude', '/work/kept', $paused, 'kept', 's170-kept', $paused, NULL, NULL, 0, '${record.replaceAll("'", "''")}'),
       ('claude', '/work/archived', $paused, 'archived', 's170-archived', $paused, $archived, NULL, 0, NULL),
       ('codex', '/work/held', $paused, 'held', 's170-held', NULL, NULL, 't9', 1, NULL);
''');
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late List<String> columns;
        late String rows;

        /// The record of the chat in [cwd] as its row holds it now.
        Future<AgentRecord> recordIn(String cwd) async => AgentRecord.fromJson(
          (jsonDecode(
                    await sqliteRun(
                      database,
                      'SELECT "agentRecord" FROM "chat" WHERE "cwd" = \'$cwd\';',
                    ),
                  )
                  as Map)
              .cast(),
        );

        late AgentRecord archivedRecord;
        late AgentRecord heldRecord;

        setUpAll(() async {
          (readyz, output) = await startAndStop(
            scratch.path,
            // Its agents' start, which gives each row its record, read
            // while the server may write.
            until: () async =>
                (await sqliteRun(
                  database,
                  '.timeout 5000\n'
                  'SELECT count(*) FROM "chat" WHERE "agentRecord" IS NULL;',
                )).trim() ==
                '0',
          );
          columns = (await sqliteRun(
            database,
            'SELECT "name" FROM pragma_table_info(\'chat\') ORDER BY "name";',
          )).trim().split('\n');
          rows = await sqliteRun(
            database,
            'SELECT "cwd", "sessionId", "columnsBefore" IS NULL, '
            '"agentRecord" = \'${record.replaceAll("'", "''")}\' '
            'FROM "chat" ORDER BY "id";',
          );
          archivedRecord = await recordIn('/work/archived');
          heldRecord = await recordIn('/work/held');
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test('then the chat table has none of its state columns.', () {
          expect(
            columns.toSet().intersection({
              'hcAddress',
              'endedAt',
              'launchUnanswered',
              'pausing',
              'pausedAt',
              'resuming',
              'relaunching',
              'pickModel',
              'pickEffort',
              'inPauseAll',
              'comingIn',
              'freshing',
              'archivedAt',
              'takesRole',
              'compactsForRole',
              'interruption',
              'pauseMarkBy',
              'pauseMarkOwed',
            }),
            isEmpty,
            reason: output,
          );
        });

        test(
          'then each chat keeps its folder and session, none keeps its columns packed, and the one with its record keeps it as stored.',
          () {
            expect(
              rows.trim().split('\n'),
              [
                '/work/kept|s170-kept|1|1',
                '/work/archived|s170-archived|1|0',
                '/work/held|s170-held|1|0',
              ],
              reason: output,
            );
          },
        );

        test(
          'then the archived one\'s record has it paused at 9:00 and archived at 10:00, as its columns had it.',
          () {
            expect(
              AgentMachine.rowOf(archivedRecord),
              AgentColumns(pausedAt: pausedAt, archivedAt: archivedAt),
              reason: output,
            );
          },
        );

        test(
          'then the held one\'s record has Pause all\'s hold on it as it runs in "t9", as its columns had it.',
          () {
            expect(
              AgentMachine.rowOf(heldRecord),
              const AgentColumns(hcAddress: 't9', inPauseAll: true),
              reason: output,
            );
          },
        );
      });
    },
    skip: sqlite3Here == null ? 'no sqlite3 here' : false,
  );
}
