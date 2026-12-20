import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/noting_git.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// The decisions' git runs, and their reviews', start through the
/// server's spawner (S546; L407 §5, docs/probes/l407-process-starts.md):
/// following main for a settled decision's linked commits, and a review
/// following its branch, none forking the server.
void main() {
  withServerpod('The decisions\' git', (sessionBuilder, _) {
    group(
      'Given shell/p1 "Which way?" in the repository "app", settled on A and linked to a commit "Go left" on the branch "left", not on main, '
      'and its git noting who started each run,',
      () {
        late NotingGit git;
        late String repository;
        late List<DecisionEvent> events;

        setUpAll(() async {
          git = await NotingGit.make();
          final world = await DecisionWorld.start(
            sessionBuilder,
            git: git.path,
          );
          repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          final line = await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
          );
          await world.decisions.settle(
            coordinator.token,
            line.split(' ').first,
            ['A'],
          );
          final left = await commitIn(repository, 'Go left', branch: 'left');
          await world.decisions.link(coordinator.token, 'shell/p1', [left]);
          events = [];
          final watched = world.decisions.watch().listen(events.add);
          addTearDown(watched.cancel);
          await until(
            () => events.isNotEmpty,
            what: 'the decisions\' snapshot',
          );
        });

        group('when "left" lands on main, and shell/p1 is built,', () {
          late Set<int> parents;

          setUpAll(() async {
            final from = git.started.length;
            await landIn(repository, 'left');
            await until(
              () => events.any(
                (event) => event.decision?.state == DecisionState.built,
              ),
              what: 'shell/p1 built',
            );
            parents = {for (final run in git.started.skip(from)) run.parent};
          });

          test(
            'then each git the decisions ran started from one spawner, none from the server.',
            () {
              expect(parents, hasLength(1));
              expect(parents, isNot(contains(pid)));
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch picker in the repository "app", checked out nowhere, read at its commit "feat: Draw the picker", '
      'and its git noting who started each run,',
      () {
        late NotingGit git;
        late DecisionWorld world;
        late String repository;
        late int pageId;

        setUpAll(() async {
          git = await NotingGit.make();
          world = await DecisionWorld.start(sessionBuilder, git: git.path);
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-12-20T09:00:00Z',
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
        });

        group(
          'when picker moves to "feat: Steer the picker", and its review follows it,',
          () {
            late String steer;
            late ChatReview? card;
            late Set<int> parents;

            setUpAll(() async {
              final from = git.started.length;
              steer = await commitChanges(
                repository,
                'feat: Steer the picker',
                branch: 'pushed',
                at: '2026-12-20T09:10:00Z',
                files: {'lib/steer.dart': numberedLines(2)},
              );
              await gitIn(repository, ['checkout', '-q', '--detach']);
              await gitIn(repository, ['branch', '-f', 'picker', 'pushed']);
              await until(
                () => git.started
                    .skip(from)
                    .any((run) => run.call.contains(steer)),
                what: 'the review reading "feat: Steer the picker"',
              );
              // Behind its head's check, in its review's work.
              await world.reviews.opened(pageId);
              card = await world.reviews.cardOf(pageId);
              parents = {for (final run in git.started.skip(from)) run.parent};
            });

            test(
              'then its card names "feat: Steer the picker" as its head.',
              () {
                expect(card?.head, steer);
              },
            );

            test(
              'then each git its review ran started from one spawner, none from the server.',
              () {
                expect(parents, hasLength(1));
                expect(parents, isNot(contains(pid)));
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
