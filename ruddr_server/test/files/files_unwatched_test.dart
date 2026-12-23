import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../backups/support/backup_world.dart' show writeFiles;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../projects/support/folders.dart';
import '../reviews/support/review_repos.dart';
import '../support/file_watchers.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Files' trees with no file watcher left on the machine (S601): what they
/// can't watch is read at intervals, so a file that comes and one written
/// anew are heard late, until a watcher comes free.
void main() {
  withServerpod('Files with no file watcher left', (sessionBuilder, _) {
    /// The trees of [worktree], project [projectId]'s, as [world]'s app
    /// watches them, the first waited for. Watched until the test or group
    /// ends.
    Future<List<FilesTreeEvent>> treesOf(
      FilesWorld world,
      int projectId,
      String worktree,
    ) async {
      final trees = <FilesTreeEvent>[];
      final watching = (await world.files.watchTree(
        projectId,
        worktree,
      )).listen(trees.add);
      addTearDown(watching.cancel);
      await until(() => trees.isNotEmpty, what: 'the first tree');
      return trees;
    }

    /// The paths of [tree]'s folders and files, in order.
    List<String> pathsOf(FilesTreeEvent tree) => [
      for (final entry in tree.entries!) entry.path,
    ];

    group(
      'Given no file watcher left on the machine, Files reading what it can\'t watch every 50 ms, '
      'and sled, a project\'s folder in no repository, holding notes.txt and lib/sled.sled, the app watching its tree,',
      () {
        late FilesWorld world;
        late String sled;
        late List<FilesTreeEvent> trees;

        setUpAll(() async {
          FileWatchers.allTaken();
          world = await FilesWorld.start(
            sessionBuilder,
            unwatchedEvery: const Duration(milliseconds: 50),
          );
          sled = await scratchFolder('sled');
          await writeFiles(sled, {
            'notes.txt': 'Brake gently\n',
            'lib/sled.sled': 'fn slow() {}\n',
          });
          final projectId = world.projectOf(await world.chatIn(sled));
          trees = await treesOf(world, projectId, sled);
        });

        group('when lib/brake.sled comes, then lib/wax.sled,', () {
          setUpAll(() async {
            await writeFiles(sled, {'lib/brake.sled': 'fn brake() {}\n'});
            await until(
              () => pathsOf(trees.last).contains('lib/brake.sled'),
              what: 'a tree with lib/brake.sled',
            );
            await writeFiles(sled, {'lib/wax.sled': 'fn wax() {}\n'});
            await until(
              () => pathsOf(trees.last).contains('lib/wax.sled'),
              what: 'a tree with lib/wax.sled',
            );
          });

          test('then its tree comes whole again with both.', () {
            expect(pathsOf(trees.last), [
              'lib',
              'lib/brake.sled',
              'lib/sled.sled',
              'lib/wax.sled',
              'notes.txt',
            ]);
          });

          test('then Files said once that it can\'t watch it.', () {
            expect(
              [
                for (final line in world.logLines)
                  if (line.contains(FileWatchers.noneLeft)) line,
              ],
              hasLength(1),
            );
          });
        });
      },
    );

    group(
      'Given no file watcher left on the machine, Files reading what it can\'t watch every 50 ms, '
      'and app, a repository on main, its lib/a.sled read by the app, so open in its sled server, the fake one, logging what it\'s given,',
      () {
        late String log;
        late String app;

        setUpAll(() async {
          FileWatchers.allTaken();
          log = '${await scratchFolder('logs')}/server.log';
          final world = await FilesWorld.start(
            sessionBuilder,
            languages: Languages([sledLanguage(log)]),
            unwatchedEvery: const Duration(milliseconds: 50),
          );
          app = await gitRepository();
          await commitChanges(
            app,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-20T08:00:00Z',
            files: {'lib/a.sled': 'fn brake(speed) {\n  return 1\n}\n'},
          );
          final projectId = world.projectOf(await world.chatIn(app));
          final file = await world.files.file(projectId, app, 'lib/a.sled');
          await world.files.tokens(projectId, app, 'lib/a.sled', file.hash!);
        });

        group('when lib/a.sled is written anew,', () {
          /// Each text its server was given of a file: its address, and its
          /// version there.
          late List<List<String>> given;

          setUpAll(() async {
            List<List<String>> opened() => [
              for (final line in serverLines(log))
                if (line.startsWith('open ')) line.split(' ').sublist(2),
            ];
            await File(
              '$app/lib/a.sled',
            ).writeAsString('fn brake(speed) {\n  return 2\n}\n');
            await until(
              () => opened().length > 1,
              what: 'a second text given to the server',
            );
            given = opened();
          });

          test('then its server is given its new text.', () {
            final a = Uri.file('$app/lib/a.sled').toString();

            expect(given, [
              [a, '1'],
              [a, '2'],
            ]);
          });
        });
      },
    );

    group(
      'Given no file watcher left on the machine, Files reading what it can\'t watch every 50 ms, '
      'and sled, a project\'s folder in no repository, holding lib/sled.sled, the app watching its tree, and skis made there since, a folder holding nothing,',
      () {
        late FileWatchers watchers;
        late String sled;

        setUpAll(() async {
          watchers = FileWatchers.allTaken();
          final world = await FilesWorld.start(
            sessionBuilder,
            unwatchedEvery: const Duration(milliseconds: 50),
          );
          sled = await scratchFolder('sled');
          await writeFiles(sled, {'lib/sled.sled': 'fn slow() {}\n'});
          final projectId = world.projectOf(await world.chatIn(sled));
          await treesOf(world, projectId, sled);
          await Directory('$sled/skis').create();
        });

        group('when watchers come free,', () {
          late List<String> started;

          setUpAll(() async {
            watchers.free();
            await until(
              () => watchers.started.contains('$sled/skis'),
              what: 'skis watched',
            );
            started = [
              for (final path in watchers.started)
                if (path.startsWith(sled)) path,
            ]..sort();
          });

          test('then sled, lib and skis are each watched again, once.', () {
            expect(started, [sled, '$sled/lib', '$sled/skis']);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
