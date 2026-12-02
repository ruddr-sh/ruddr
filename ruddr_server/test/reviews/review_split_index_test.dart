import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// A review's scratch index, written in the server's own folder, never in
/// the repository (S283; brief item 6): what a folder hasn't committed
/// (S130) and a team's unit's round (S131) are each read through a copy of
/// an index, which git would write split, its shared part in the
/// repository's git folder, where core.splitIndex asks for one. Each is
/// written whole.
void main() {
  group(
    'Given a repository on main holding notes.txt as "one", its index split, as core.splitIndex keeps it, '
    'and a patch writing "two" in notes.txt,',
    () {
      late String repository;
      late String head;
      late String store;
      late String patch;
      late ReviewGit git;

      /// The files in the repository's git folder, by their names.
      List<String> gitFiles() => [
        for (final entry in Directory('$repository/.git').listSync())
          entry.path.substring(entry.path.lastIndexOf('/') + 1),
      ]..sort();

      setUp(() async {
        repository = await gitRepository(name: 'app');
        head = await commitChanges(
          repository,
          'feat: Keep notes',
          branch: 'main',
          at: '2026-11-30T09:00:00Z',
          files: {'notes.txt': 'one\n'},
        );
        final scratch = await Directory.systemTemp.createTemp('split-index.');
        addTearDown(() => scratch.delete(recursive: true));
        store = '${scratch.path}/objects';
        await File('$repository/notes.txt').writeAsString('two\n');
        patch = '${scratch.path}/two.patch';
        await File(
          patch,
        ).writeAsString('${await gitIn(repository, ['diff'])}\n');
        await gitIn(repository, ['checkout', '-q', '--', 'notes.txt']);
        await gitIn(repository, ['config', 'core.splitIndex', 'true']);
        await gitIn(repository, ['update-index', '--split-index']);
        git = ReviewGit(
          environment: {
            ...scratchGit,
            'GIT_ALTERNATE_OBJECT_DIRECTORIES': store,
          },
        );
      });

      test(
        'when the patch is applied over main into the server\'s store, as a unit\'s round is, '
        'then the commit holds "two", and the repository\'s git folder holds the files it held.',
        () async {
          final before = gitFiles();

          final round = await git.patched(
            repository,
            head,
            [patch],
            store: store,
            message: 'S1 round 1',
            author: 'server-implementer',
          );

          expect(
            [await git.show(repository, round, 'notes.txt'), gitFiles()],
            ['two\n', before],
          );
        },
      );

      test(
        'when later.txt is written there, not tracked yet, and what isn\'t committed is read, '
        'then it holds later.txt, and the repository\'s git folder holds the files it held.',
        () async {
          await File('$repository/later.txt').writeAsString('later\n');
          final before = gitFiles();

          final uncommitted = await git.notCommitted(
            repository,
            head,
            store: store,
          );

          expect(
            [
              uncommitted == null
                  ? null
                  : await git.show(repository, uncommitted, 'later.txt'),
              gitFiles(),
            ],
            ['later\n', before],
          );
        },
      );
      test(
        'when fixture.json is staged, then .gitignore written ignoring it, and what isn\'t committed is read, '
        'then it holds fixture.json and .gitignore.',
        () async {
          await File('$repository/fixture.json').writeAsString('{}\n');
          await gitIn(repository, ['add', 'fixture.json']);
          await File('$repository/.gitignore').writeAsString('fixture.json\n');

          final uncommitted = await git.notCommitted(
            repository,
            head,
            store: store,
          );

          expect(
            [
              uncommitted == null
                  ? null
                  : await git.show(repository, uncommitted, 'fixture.json'),
              uncommitted == null
                  ? null
                  : await git.show(repository, uncommitted, '.gitignore'),
            ],
            ['{}\n', 'fixture.json\n'],
          );
        },
      );
    },
  );
}
