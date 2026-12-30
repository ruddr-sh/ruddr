import 'dart:io';

import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../support/scratch_files.dart';
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart';

/// A pull request's folder is laid out in the server's clone with none of its
/// hooks run (S961), even where your git runs those that each repository keeps
/// at a path of its own, as `core.hooksPath` may name one: there, a head's hooks
/// are whoever wrote it.
void main() {
  group(
    'Given your git runs the hooks each repository keeps in .hooks, and PR #7, whose head brings one that leaves a file on this PC,',
    () {
      late Map<String, String> yourGit;
      late File left;
      late String github;
      late String head;

      setUp(() async {
        final scratch = await newScratch('hooks');
        left = File('$scratch/left');
        await writeFiles(scratch, {
          'gitconfig': '[core]\n\thooksPath = .hooks\n',
        });
        yourGit = {...scratchGit, 'GIT_CONFIG_GLOBAL': '$scratch/gitconfig'};
        final repository = await gitRepository(name: 'sleds');
        await writeFiles(
          repository,
          {
            '.hooks/post-index-change':
                '#!/bin/sh\necho ran >> "${left.path}"\n',
          },
          runnable: {'.hooks/post-index-change'},
        );
        await gitIn(repository, ['add', '.hooks']);
        head = await commitChanges(
          repository,
          'feat: Tune the brakes',
          branch: 'brakes',
          at: '2026-12-01T09:00:00Z',
        );
        github = await bareRepository();
        await pushTo(repository, github, head, 'refs/pull/7/head');
      });

      /// #7's head fetched into [clone], and its folder laid out there; its
      /// path.
      Future<String> laidOut(String clone) async {
        final git = ReviewGit(environment: yourGit);
        await git.init(clone);
        await git.fetch(
          clone,
          github,
          ['+refs/pull/7/head:refs/ruddr/pull/7/head'],
          gh: 'gh',
        );
        return ReviewWorktrees(environment: yourGit).prepareAt(
          clone,
          'review-pr-sleds-7',
          head,
          what: ReviewWorktrees.reviewOf(const []),
        );
      }

      test(
        'when its folder is laid out in a new clone, '
        'then its files are there, and its hook didn\'t run.',
        () async {
          final folder = await laidOut('${await newScratch('clone')}/sleds');

          expect(
            [
              File('$folder/.hooks/post-index-change').existsSync(),
              left.existsSync(),
            ],
            [true, false],
          );
        },
      );

      test(
        'when its folder is laid out in a clone that a version before made, '
        'then its files are there, and its hook didn\'t run.',
        () async {
          final folder = await laidOut(await gitRepository(name: 'clone'));

          expect(
            [
              File('$folder/.hooks/post-index-change').existsSync(),
              left.existsSync(),
            ],
            [true, false],
          );
        },
      );
    },
  );
}
