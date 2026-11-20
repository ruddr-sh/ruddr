@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';

/// A chat's review of its branch, from before a review held its work's
/// folders (S130), becomes the review of its work, its one folder its
/// row's own, migrated as it is: its folder, branch, base branch, base,
/// head and Seen. A PR's review keeps its row alone.
void main() {
  group(
    'Given a database before the review of a chat\'s work, with a branch review of /work/app on picker, seen at an older head, and a PR\'s review,',
    () {
      late Directory scratch;
      late String database;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('folders.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              'migrations/20261120002235716/definition.sql',
            ).readAsStringSync(),
          );
          db.execute('''
INSERT INTO "review" ("id", "pageId", "source", "folder", "branch", "baseBranch", "url", "title", "worktree", "base", "head", "seenHead")
VALUES (1, 7, 'branch', '/work/app', 'picker', 'main', NULL, NULL, NULL, '$_base', '$_head', '$_seen'),
       (2, 8, 'pr', '/data/clones/rocket-sled', 'fix-brakes', 'main', 'https://github.com/acme/rocket-sled/pull/7', 'Fix the brakes', '/data/clones/rocket-sled-7', '$_base', '$_head', NULL);
''');
        } finally {
          db.close();
        }
      });

      group('when the server starts on it and applies its migrations,', () {
        late int readyz;
        late String output;
        late List<Map<String, Object?>> folders;

        setUpAll(() async {
          (readyz, output) = await startAndStop(scratch.path);
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            folders = [
              for (final row in db.select(
                'SELECT "pageId", "folder", "branch", "baseBranch", "base", '
                '"head", "uncommitted", "seenHead" FROM "review_folder" '
                'ORDER BY "pageId"',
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
          'then the branch review holds one folder, its row\'s, with its branch, base, head and Seen, nothing marked not committed, and the PR\'s holds none.',
          () {
            expect(folders, [
              {
                'pageId': 7,
                'folder': '/work/app',
                'branch': 'picker',
                'baseBranch': 'main',
                'base': _base,
                'head': _head,
                'uncommitted': null,
                'seenHead': _seen,
              },
            ], reason: output);
          },
        );
      });
    },
  );
}

/// The branch's base, its head, and the older head you saw.
const _base = '1111111111111111111111111111111111111111';
const _head = '2222222222222222222222222222222222222222';
const _seen = '3333333333333333333333333333333333333333';
