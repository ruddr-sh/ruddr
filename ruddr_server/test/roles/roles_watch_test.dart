import 'dart:io';

import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/file_watchers.dart';

/// The roles and the team templates' files followed as anyone writes them
/// (A569): Roles and teams and New team read them again as they're told.
void main() {
  late String root;

  setUp(() async {
    root = await scratchFolder('ruddr');
    await Directory('$root/roles').create(recursive: true);
    await Directory('$root/teams').create();
    await Directory('$root/atlas').create();
    await File(
      '$root/roles/reviewer.md',
    ).writeAsString('---\nagent: codex\n---\nYou review.\n');
  });

  /// What a watch of yours and atlas's own told so far, once it told of its
  /// start.
  Future<List<void>> watching({required Duration every}) async {
    final told = <void>[];
    final watch = Roles(
      directory: '$root/roles',
      teams: '$root/teams',
      every: every,
    ).watch(project: '$root/atlas').listen(told.add);
    addTearDown(watch.cancel);
    await until(() => told.length == 1, what: 'the first of the watch');
    return told;
  }

  group(
    'Given your reviewer, and atlas with no roles of its own, watched,',
    () {
      late List<void> told;

      setUp(() async {
        told = await watching(every: const Duration(milliseconds: 50));
      });

      test(
        'when an agent writes your reviewer\'s file, '
        'then it is told once more.',
        () async {
          await File(
            '$root/roles/reviewer.md',
          ).writeAsString('---\nagent: codex\n---\nYou review, twice.\n');
          await until(() => told.length > 1, what: 'the write');

          expect(told, hasLength(2));
        },
      );

      test(
        'when an agent deletes your reviewer\'s file, '
        'then it is told once more.',
        () async {
          await File('$root/roles/reviewer.md').delete();
          await until(() => told.length > 1, what: 'the delete');

          expect(told, hasLength(2));
        },
      );

      test(
        'when an agent writes your first team template, '
        'then it is told once more.',
        () async {
          await File(
            '$root/teams/build.md',
          ).writeAsString('---\ncoordinator: {}\nmembers: []\n---\n');
          await until(() => told.length > 1, what: 'the write');

          expect(told, hasLength(2));
        },
      );

      test(
        'when an agent writes atlas\'s first role, its folder made for it, '
        'then it is told once more.',
        () async {
          await Directory('$root/atlas/.agents/roles').create(recursive: true);
          await File(
            '$root/atlas/.agents/roles/planner.md',
          ).writeAsString('---\nagent: claude\n---\nYou plan.\n');
          await until(() => told.length > 1, what: 'the write');

          expect(told, hasLength(2));
        },
      );

      test(
        'when your roles\' folder goes and comes back with a planner, as a checkout may have it, '
        'then it is told of both.',
        () async {
          await Directory('$root/roles').delete(recursive: true);
          await until(() => told.length == 2, what: 'the folder going');
          await Directory('$root/roles').create();
          await File(
            '$root/roles/planner.md',
          ).writeAsString('---\nagent: claude\n---\nYou plan.\n');
          await until(() => told.length > 2, what: 'the planner');

          expect(told, hasLength(3));
        },
      );
    },
  );

  group(
    'Given your reviewer watched, with no file watcher left on the machine,',
    () {
      late List<void> told;

      setUp(() async {
        FileWatchers.allTaken();
        told = await watching(every: const Duration(milliseconds: 50));
      });

      test(
        'when an agent writes its file, '
        'then it is told once more.',
        () async {
          await File(
            '$root/roles/reviewer.md',
          ).writeAsString('---\nagent: codex\n---\nYou review, twice.\n');
          await until(() => told.length > 1, what: 'the write');

          expect(told, hasLength(2));
        },
      );
    },
  );
}
