import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// What a chat's folder hasn't committed (S130; review.md, Round 3), as
/// its review reads it: git's own reading of the folder's files, from a
/// copy of its index, into the server's store, the folder's index and
/// objects left as they were. Git tells a file unchanged by its stat, and
/// reads anew one whose stat it took in the instant it wrote its index
/// (racy git): the copy keeps that.
void main() {
  /// Runs `touch` with [args] (mechanics only).
  Future<void> touch(List<String> args) async {
    final result = await Process.run('touch', args);
    if (result.exitCode != 0) throw StateError('touch: ${result.stderr}');
  }

  group(
    'Given a repository on the branch "picker" whose picker.txt, committed as "old", was rewritten as "new", the same size, '
    'in the instant git last wrote its index, as git tells instants apart: the same modification time, its change time not trusted,',
    () {
      late String repository;
      late String head;
      late String store;

      setUp(() async {
        repository = await gitRepository(name: 'app');
        head = await commitChanges(
          repository,
          'feat: Draw the picker',
          branch: 'picker',
          at: '2026-11-15T09:00:00Z',
          files: {'picker.txt': 'old\n'},
        );
        await gitIn(repository, ['config', 'core.trustctime', 'false']);
        final scratch = await Directory.systemTemp.createTemp(
          'not-committed.',
        );
        addTearDown(() => scratch.delete(recursive: true));
        // The instant git took picker.txt's stat, its index written then.
        final instant = '${scratch.path}/instant';
        await touch(['-r', '$repository/picker.txt', instant]);
        await File('$repository/picker.txt').writeAsString('new\n');
        await touch(['-r', instant, '$repository/picker.txt']);
        await touch(['-r', instant, '$repository/.git/index']);
        store = '${scratch.path}/objects';
      });

      test(
        'when what isn\'t committed is read, '
        'then it holds picker.txt as "new".',
        () async {
          final git = ReviewGit(
            environment: {
              ...scratchGit,
              'GIT_ALTERNATE_OBJECT_DIRECTORIES': store,
            },
          );
          final uncommitted = await git.notCommitted(
            repository,
            head,
            store: store,
          );

          expect(
            uncommitted == null
                ? null
                : await git.show(repository, uncommitted, 'picker.txt'),
            'new\n',
          );
        },
      );
    },
  );
}
