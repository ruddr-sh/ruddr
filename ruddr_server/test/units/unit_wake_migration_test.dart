@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';

/// The wakes a server before S370 asked, which it kept in memory alone,
/// carried by its migration and the units' first start after it: a unit
/// whose paused holder that server's look asked to wake keeps that ask,
/// so the start wakes none it refused (S370; SPEC §21, A coordinator's
/// pause), and no other unit takes one.
void main() {
  group(
    'Given a database from before S370 whose team has its server-reviewer paused, its server-implementer resumed from a pause, S79 and then S80 handed in to the reviewer, S81 queued for the implementer and S78 landed,',
    () {
      late Directory scratch;
      late String database;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('woke.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              'migrations/20261207093112736/definition.sql',
            ).readAsStringSync(),
          );
          db.execute('''
INSERT INTO "chat" ("id", "agentKind", "cwd", "createdAt", "coordinatorChatId", "memberName")
VALUES (1, 'claude', '/work/a', $_made, NULL, NULL),
       (2, 'claude', '/work/a', $_made, 1, 'server-implementer'),
       (3, 'codex', '/work/a', $_made, 1, 'server-reviewer');
INSERT INTO "chat_pause" ("chatId", "pausedAt", "resumedAt")
VALUES (2, $_paused, $_resumed),
       (3, $_paused, NULL);
INSERT INTO "team_unit" ("coordinatorChatId", "name", "title", "member", "reviewer", "lane", "status", "place", "round", "addedAt", "doneAt", "landedAt", "steppedAt")
VALUES (1, 'S78', 'Landed', 'server-implementer', 'server-reviewer', 'standard', 'landed', 0, 1, $_made, $_made, $_landed, $_landed),
       (1, 'S79', 'First', 'server-implementer', 'server-reviewer', 'standard', 'review', 1, 1, $_made, $_firstDone, NULL, $_firstDone),
       (1, 'S80', 'Second', 'server-implementer', 'server-reviewer', 'standard', 'review', 2, 1, $_made, $_secondDone, NULL, $_secondDone),
       (1, 'S81', 'Third', 'server-implementer', 'server-reviewer', 'standard', 'queued', 3, 0, $_made, NULL, NULL, $_made);
''');
        } finally {
          db.close();
        }
      });

      group(
        'when the server starts on it and applies its migrations,',
        () {
          late int readyz;
          late String output;
          late Map<String, Object?> woke;

          setUpAll(() async {
            Map<String, Object?> wokeNow() {
              final db = sqlite3.open(database, mode: OpenMode.readOnly);
              try {
                return {
                  for (final row in db.select(
                    'SELECT "name", "wokeAt" FROM "team_unit" ORDER BY "name"',
                  ))
                    row['name'] as String: row['wokeAt'],
                };
              } on SqliteException {
                // Not migrated yet.
                return const {};
              } finally {
                db.close();
              }
            }

            (readyz, output) = await startAndStop(
              scratch.path,
              // Once the units' start settled S79's mark from the epoch.
              until: () async {
                final now = wokeNow();
                return now.containsKey('S79') && now['S79'] != 0;
              },
            );
            woke = wokeNow();
          });

          test('then it started.', () {
            expect(readyz, 200, reason: output);
          });

          test(
            'then S79, the review the reviewer is handed next, keeps the wake that server asked for it.',
            () {
              expect(
                switch (woke['S79']) {
                  final int at => at > 0,
                  _ => false,
                },
                isTrue,
                reason: output,
              );
            },
          );

          test(
            'then S80, behind it, S81, whose implementer runs, and S78, landed, have none.',
            () {
              expect(
                (woke['S80'], woke['S81'], woke['S78']),
                (null, null, null),
                reason: output,
              );
            },
          );
        },
      );
    },
  );
}

/// When the chats and units were made, the pauses began, the implementer
/// resumed, S78 landed, and S79 and S80 were handed in, in the server's
/// milliseconds.
const _made = 1796500000000;
const _paused = 1796500100000;
const _resumed = 1796500200000;
const _landed = 1796500300000;
const _firstDone = 1796500400000;
const _secondDone = 1796500500000;
