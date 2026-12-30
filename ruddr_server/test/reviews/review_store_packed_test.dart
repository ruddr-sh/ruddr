import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../support/scratch_files.dart';
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// What the chats' folders didn't commit is kept in a store of the server's
/// own, a file an object, which its rest packs (S863): each snapshot a review's
/// History shows reads as before.
void main() {
  group(
    'Given a store that holds picker.txt as it stood uncommitted twice, "new" and then "newer",',
    () {
      late String repository;
      late String store;
      late ReviewGit git;
      late List<String> snapshots;

      setUp(() async {
        repository = await gitRepository(name: 'app');
        final head = await commitChanges(
          repository,
          'feat: Draw the picker',
          branch: 'picker',
          at: '2026-12-01T09:00:00Z',
          files: {'picker.txt': 'old\n'},
        );
        store = '${await newScratch('store')}/objects';
        git = ReviewGit(environment: scratchGit);
        snapshots = [];
        for (final text in ['new\n', 'newer\n']) {
          await File('$repository/picker.txt').writeAsString(text);
          snapshots.add(
            (await git.notCommitted(repository, head, store: store))!,
          );
        }
      });

      /// picker.txt as [snapshot] holds it, read as the reviews read the store.
      Future<String> pickerIn(String snapshot) async {
        final read = await Process.run(
          'git',
          ['show', '$snapshot:picker.txt'],
          workingDirectory: repository,
          environment: {
            ...scratchGit,
            'GIT_ALTERNATE_OBJECT_DIRECTORIES': store,
          },
        );
        return '${read.stdout}${read.stderr}';
      }

      /// The names of what the store holds loose.
      List<String> loose() => [
        for (final part in Directory(store).listSync())
          if (part is Directory && part.path.split('/').last.length == 2)
            for (final object in part.listSync()) object.path,
      ];

      test(
        'when it\'s packed, '
        'then both read as they stood, and nothing in it is loose.',
        () async {
          await git.packStore(store, atLeast: 1);
          final read = [
            for (final snapshot in snapshots) await pickerIn(snapshot),
          ];

          expect(
            [read, loose()],
            [
              ['new\n', 'newer\n'],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when it\'s to be packed from 1,000 objects on, '
        'then it stays as it was.',
        () async {
          final before = loose();
          await git.packStore(store, atLeast: 1000);

          expect(loose(), before);
        },
      );

      test(
        'when it\'s packed, and picker.txt then stands as "newest", '
        'then that is kept beside the two.',
        () async {
          await git.packStore(store, atLeast: 1);
          await File('$repository/picker.txt').writeAsString('newest\n');
          final head = await gitIn(repository, ['rev-parse', 'HEAD']);
          final third = (await git.notCommitted(
            repository,
            head,
            store: store,
          ))!;

          expect(
            [
              for (final snapshot in [...snapshots, third])
                await pickerIn(snapshot),
            ],
            ['new\n', 'newer\n', 'newest\n'],
          );
        },
      );
    },
  );
}
