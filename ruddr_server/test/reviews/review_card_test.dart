import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/noting_git.dart';
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show takeAway;
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's card is of its sources as they are (chat-open/p1 A): one whose
/// push's read failed is read again at its head's next check, once git reads
/// again, though its head moves no more, its commit's line in its chat as
/// the push came; and one reopened after its branch moved is read where it
/// stands, never at the head it closed on (review/p7 A).
void main() {
  withServerpod('A review\'s card', (sessionBuilder, _) {
    group(
      'Given the review of the branch picker, checked out nowhere, read with its one commit "feat: Draw the picker", its git failing to list a range\'s files while a file says so, '
      'and picker moved to "feat: Steer the picker", which adds lib/steer.dart, as git failed so,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late int pageId;
        late String steer;

        setUpAll(() async {
          final folder = await Directory.systemTemp.createTemp('git.');
          addTearDown(() => takeAway(folder));
          final fails = File('${folder.path}/fails');
          final git = writeExecutable(
            '${folder.path}/git',
            '#!/bin/sh\n'
                'case "\$*" in\n'
                '  *--numstat*) [ ! -e \'${fails.path}\' ] || exit 75 ;;\n'
                'esac\n'
                'exec git "\$@"\n',
          );
          world = await DecisionWorld.start(sessionBuilder, git: git.path);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await gitIn(repository, ['checkout', '-q', '--detach']);
          coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(
            coordinator.token,
            null,
            cwd: repository,
            branch: 'picker',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.reviews.cardOf(pageId);
          await fails.create();
          steer = await commitChanges(
            repository,
            'feat: Steer the picker',
            branch: 'pushed',
            at: '2026-11-15T09:10:00Z',
            files: {'lib/steer.dart': numberedLines(2)},
          );
          await gitIn(repository, ['checkout', '-q', '--detach']);
          await gitIn(repository, ['branch', '-f', 'picker', 'pushed']);
          await until(
            () => world.logLines.any((line) => line.contains('not read again')),
            what: 'the push\'s read failing',
          );
          await fails.delete();
        });

        group(
          'when git lists again, and its agent runs `ruddr review open --branch picker` again, its head checked once more,',
          () {
            late ChatReview? card;
            late List<String?> commits;

            setUpAll(() async {
              await world.reviews.openFor(
                coordinator.token,
                null,
                cwd: repository,
                branch: 'picker',
              );
              // Behind its head's check, in its review's work.
              await world.reviews.opened(pageId);
              card = await world.reviews.cardOf(pageId);
              commits = [
                for (final item in (await world.streams.page(
                  coordinator.chatId,
                )).items)
                  if (item.pageEntry?.kind == PageEntryKind.commit)
                    item.pageEntry!.address,
              ];
            });

            test(
              'then its card names "feat: Steer the picker" as its head, with its two files.',
              () {
                expect((card?.head, card?.files), (steer, 2));
              },
            );

            test(
              'then its chat holds the line of "feat: Steer the picker"\'s commit, once.',
              () {
                expect(commits, [steer]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch picker, checked out nowhere, read with its one commit "feat: Draw the picker", then closed, '
      'and picker moved to "feat: Steer the picker", which adds lib/steer.dart, while it was closed,',
      () {
        late NotingGit git;
        late DecisionWorld world;
        late int pageId;
        late String draw;
        late String steer;

        setUpAll(() async {
          git = await NotingGit.make();
          world = await DecisionWorld.start(sessionBuilder, git: git.path);
          final repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          await gitIn(repository, ['checkout', '-q', '--detach']);
          final coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(
            coordinator.token,
            null,
            cwd: repository,
            branch: 'picker',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.reviews.cardOf(pageId);
          await world.reviews.closeFor(coordinator.token, 'review-picker');
          steer = await commitChanges(
            repository,
            'feat: Steer the picker',
            branch: 'pushed',
            at: '2026-11-15T09:10:00Z',
            files: {'lib/steer.dart': numberedLines(2)},
          );
          await gitIn(repository, ['checkout', '-q', '--detach']);
          await gitIn(repository, ['branch', '-f', 'picker', 'pushed']);
        });

        group(
          'when you reopen it, git holding each call that names "feat: Steer the picker" as its card is read, then answering,',
          () {
            late ChatReview? held;
            late ChatReview? card;
            late List<String> listed;

            setUpAll(() async {
              final from = git.noted.length;
              await git.hold(steer);
              addTearDown(git.open);
              final back = world.reviews.reopen(pageId);
              await until(
                () => git.noted.skip(from).any((call) => call.contains(steer)),
                what: 'git asked of "feat: Steer the picker", held',
              );
              held = await world.reviews.cardOf(pageId);
              await git.open();
              await back;
              // Behind its head's check, in its review's work.
              await world.reviews.opened(pageId);
              card = await world.reviews.cardOf(pageId);
              listed = [
                for (final call in git.noted.skip(from))
                  if (call.contains(' --numstat ')) call.split(' ').last,
              ];
            });

            test(
              'then its card, as git held it, was the one it closed with, at "feat: Draw the picker" with its one file (review-card/p1 A).',
              () {
                expect((held?.head, held?.files), (draw, 1));
              },
            );

            test(
              'then its card names "feat: Steer the picker" as its head, with its two files.',
              () {
                expect((card?.head, card?.files), (steer, 2));
              },
            );

            test(
              'then git listed the files of "feat: Steer the picker" alone.',
              () {
                expect(listed, [steer]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
