@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';

/// Each folder's own seen time (S459; review.md, *A unit scopes the
/// review*), from a database before it: a review keeps its own seen time,
/// which stands for its folders' and units' until a Seen moves them, and
/// they start with none of their own.
void main() {
  group(
    'Given a database before S459 with a team\'s review seen at 09:00, its unit S1 seen at an older head, '
    'and a chat\'s review of its work, seen at 09:30, whose folder /work/app was seen at an older head too,',
    () {
      late Directory scratch;
      late String database;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('seen.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              'migrations/20261213113520637/definition.sql',
            ).readAsStringSync(),
          );
          db.execute('''
INSERT INTO "review" ("id", "pageId", "source", "folder", "branch", "baseBranch", "base", "head", "seenHead", "seenAt")
VALUES (1, 7, 'team', '/work/payments', 'projects', 'main', '$_base', '$_head', '$_head', $_nine),
       (2, 8, 'branch', '/work/app', 'picker', 'main', '$_base', '$_head', NULL, $_halfPastNine);
INSERT INTO "review_unit" ("id", "pageId", "unit", "round", "base", "head", "worktree", "seenHead")
VALUES (1, 7, 'S1', 2, '$_head', '$_unitHead', '/work/payments/.ruddr/team-7-s1', '$_seen');
INSERT INTO "review_folder" ("id", "pageId", "folder", "branch", "baseBranch", "base", "head", "seenHead")
VALUES (1, 8, '/work/app', 'picker', 'main', '$_base', '$_head', '$_seen');
''');
        } finally {
          db.close();
        }
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late List<List<Object?>> reviews;
        late List<List<Object?>> units;
        late List<List<Object?>> folders;

        setUpAll(() async {
          (readyz, output) = await startAndStop(scratch.path);
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            List<List<Object?>> rowsOf(String sql) => [
              for (final row in db.select(sql)) [...row.values],
            ];
            reviews = rowsOf(
              'SELECT "pageId", "seenHead", "seenAt" FROM "review" '
              'ORDER BY "pageId"',
            );
            units = rowsOf(
              'SELECT "unit", "seenHead", "seenAt" FROM "review_unit"',
            );
            folders = rowsOf(
              'SELECT "folder", "seenHead", "seenAt" FROM "review_folder"',
            );
          } finally {
            db.close();
          }
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test(
          'then each review keeps its Seen, the team\'s at 09:00 and the chat\'s at 09:30.',
          () {
            expect(reviews, [
              [7, _head, _nine],
              [8, null, _halfPastNine],
            ], reason: output);
          },
        );

        test(
          'then S1 and /work/app keep their seen heads, with no time of their own.',
          () {
            expect(
              [...units, ...folders],
              [
                ['S1', _seen, null],
                ['/work/app', _seen, null],
              ],
              reason: output,
            );
          },
        );
      });
    },
  );
}

/// The reviews' base and head, a unit's head over it, and the older head
/// you saw.
const _base = '1111111111111111111111111111111111111111';
const _head = '2222222222222222222222222222222222222222';
const _unitHead = '4444444444444444444444444444444444444444';
const _seen = '3333333333333333333333333333333333333333';

/// 09:00 and 09:30 on 2026-12-14, in the server's milliseconds.
const _nine = 1797238800000;
const _halfPastNine = 1797240600000;
