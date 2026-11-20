import 'dart:io';

import 'package:ruddr_server/src/projects/folder_work.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../projects/support/folders.dart';

/// A unit's review worktree is git's work in its repository's `.ruddr/`
/// (S79), and the server counts it in the repository's folder while it
/// runs (S129; FolderWork), so that a rename of its project waits for it.
void main() {
  group('Given a git repository with one commit,', () {
    late String repository;

    setUpAll(() async {
      repository = await scratchFolder('app');
      for (final args in [
        ['init', '-q'],
        ['commit', '-q', '--allow-empty', '-m', 'One'],
      ]) {
        final ran = await Process.run(
          'git',
          ['-C', repository, ...args],
          environment: {
            ...scratchGit,
            'GIT_AUTHOR_NAME': 'Test',
            'GIT_AUTHOR_EMAIL': 'test@example.com',
            'GIT_COMMITTER_NAME': 'Test',
            'GIT_COMMITTER_EMAIL': 'test@example.com',
          },
        );
        if (ran.exitCode != 0) throw StateError('${ran.stderr}');
      }
    });

    group('when unit S1\'s review worktree is prepared,', () {
      late List<bool> busy;
      late bool made;

      setUpAll(() async {
        final work = FolderWork();
        final worktrees = ReviewWorktrees(environment: scratchGit, work: work);
        busy = [work.busyIn(repository)];
        final preparing = worktrees.prepare(repository, 'S1', const []);
        busy.add(work.busyIn(repository));
        final prepared = await preparing;
        busy.add(work.busyIn(repository));
        made = await Directory(prepared.path).exists();
      });

      test(
        'then the server\'s work in the repository holds it from its call to its end, and none before or after.',
        () {
          expect(busy, [false, true, false]);
        },
      );

      test('then the worktree is made.', () {
        expect(made, isTrue);
      });
    });
  });
}
