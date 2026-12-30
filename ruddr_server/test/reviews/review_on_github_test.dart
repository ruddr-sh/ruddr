import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/branch_on_github.dart';
import 'support/review_pulls.dart';
import 'support/review_repos.dart';
import 'support/state_moves.dart';

/// Which of a review's commits aren't on GitHub yet (S793; review.md,
/// Commits as they land): those no branch there holds, by commit, by what
/// the repository keeps of its GitHub remotes, told again the moment a push
/// or a fetch moves any of them. A branch not there itself says nothing,
/// and a PR's own review, read from GitHub, lacks none.
void main() {
  withServerpod(
    'A review\'s commits not on GitHub yet',
    (sessionBuilder, _) {
      group(
        'Given a chat\'s work on "picker", its first commit pushed to acme/app on GitHub, '
        'then "Name grips" and "Test cases" committed there, and the app viewing its review,',
        () {
          late DecisionWorld world;
          late String repository;
          late String bare;
          late List<String> commits;
          late int pageId;
          late List<ReviewEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            bare = await remoteAt(
              repository,
              'https://github.com/acme/app.git',
            );
            final [first] = await commitEach(repository, [
              'Draw picker',
            ], branch: 'picker');
            await gitIn(repository, ['push', '-q', 'origin', 'picker']);
            commits = [
              first,
              ...await commitEach(repository, [
                'Name grips',
                'Test cases',
              ], branch: 'picker'),
            ];
            final chat = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(chat.chatId)).id!;
            events = await world.reviewViewing(pageId);
          });

          test(
            'when the app reads the review, '
            'then the two commits are told not on GitHub, the pushed one isn\'t.',
            () {
              expect(events.first.state!.notOnGitHub, commits.sublist(1));
            },
          );

          test(
            'when its agent pushes them, '
            'then the app is told that none is missing there.',
            () async {
              await gitIn(repository, ['push', '-q', 'origin', 'picker']);
              await until(
                () => events.last.state?.notOnGitHub?.isEmpty ?? false,
                what: 'the review telling the push',
              );

              expect(events.last.state!.notOnGitHub, isEmpty);
            },
          );

          test(
            'when an app that reads moves follows the review as its agent pushes them, '
            'then its move alone says that none is missing there.',
            () async {
              final moved = await world.reviewViewing(pageId, readsMoves: true);
              await gitIn(repository, ['push', '-q', 'origin', 'picker']);
              await until(
                () => moved.last.move?.notOnGitHub != null,
                what: 'the move telling the push',
              );

              expect(
                [
                  moved.last.kind,
                  moved.last.move!.notOnGitHub,
                  moved.last.move!.since,
                  statesHeld(moved).last.notOnGitHub,
                ],
                [ReviewEventKind.moved, isEmpty, null, isEmpty],
              );
            },
          );

          test(
            'when another computer pushed them, and a fetch here brings that, '
            'then the app is told that none is missing there.',
            () async {
              await gitIn(bare, ['fetch', '-q', repository, 'picker']);
              await gitIn(bare, [
                'update-ref',
                'refs/heads/picker',
                'FETCH_HEAD',
              ]);
              await gitIn(repository, ['fetch', '-q', 'origin']);
              await until(
                () => events.last.state?.notOnGitHub?.isEmpty ?? false,
                what: 'the review telling the fetch',
              );

              expect(events.last.state!.notOnGitHub, isEmpty);
            },
          );

          test(
            'when "Fix colours" is committed over them, '
            'then the app is told the three commits, the new one last.',
            () async {
              final [fix] = await commitEach(repository, [
                'Fix colours',
              ], branch: 'picker');
              await until(
                () => events.any((event) => event.view?.head == fix),
                what: 'the review at its new commit',
              );

              expect(events.last.state!.notOnGitHub, [
                ...commits.sublist(1),
                fix,
              ]);
            },
          );

          test(
            'when the pushed commit is worded again here, its branch rewritten, '
            'then every commit is told not on GitHub, as each is a new one.',
            () async {
              await gitIn(repository, [
                'checkout',
                '-q',
                '-B',
                'picker',
                commits.first,
              ]);
              await gitIn(repository, [
                'commit',
                '-q',
                '--amend',
                '-m',
                'Draw the picker',
              ]);
              await gitIn(repository, ['cherry-pick', ...commits.sublist(1)]);
              final rewritten = (await gitIn(repository, [
                'rev-list',
                '--reverse',
                'main..picker',
              ])).split('\n');
              await until(
                () => events.any((event) => event.view?.head == rewritten.last),
                what: 'the review at its rewritten head',
              );

              expect(
                [rewritten.length, events.last.state!.notOnGitHub],
                [3, rewritten],
              );
            },
          );

          test(
            'when a push of them fails, GitHub out of reach, and the app reads the review again, '
            'then the two commits are still told not on GitHub.',
            () async {
              await Directory(bare).delete(recursive: true);
              await expectLater(
                gitIn(repository, ['push', '-q', 'origin', 'picker']),
                throwsStateError,
              );
              final again = await world.reviewViewing(pageId);

              expect(again.first.state!.notOnGitHub, commits.sublist(1));
            },
          );
        },
      );

      group(
        'Given a chat\'s work on "picker", two commits cut from acme/app\'s main on GitHub, which it follows,',
        () {
          late DecisionWorld world;
          late String repository;
          late List<String> commits;
          late Teammate chat;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            await remoteAt(repository, 'https://github.com/acme/app.git');
            await gitIn(repository, ['push', '-q', 'origin', 'main']);
            await gitIn(repository, [
              'checkout',
              '-q',
              '-b',
              'picker',
              '--track',
              'origin/main',
            ]);
            commits = await commitEach(repository, [
              'Draw picker',
              'Name grips',
            ], branch: 'picker');
            chat = await world.coordinatorInRepository(repository);
          });

          /// The state the app is told first of the chat's work.
          Future<ReviewState> stateRead() async {
            final page = await world.reviews.openForChat(chat.chatId);
            return (await world.reviewViewing(page.id!)).first.state!;
          }

          test(
            'when the app reads its review before any push, '
            'then no commit is told not on GitHub, as the branch isn\'t there.',
            () async {
              expect((await stateRead()).notOnGitHub, isEmpty);
            },
          );

          test(
            'when it follows "develop" of carol/app on GitHub, its default branch, and the app reads its review, '
            'then no commit is told not on GitHub, as the branch isn\'t there.',
            () async {
              await remoteAt(
                repository,
                'https://github.com/carol/app.git',
                name: 'upstream',
              );
              await gitIn(repository, [
                'push',
                '-q',
                'upstream',
                'main:refs/heads/develop',
              ]);
              await gitIn(repository, [
                'symbolic-ref',
                'refs/remotes/upstream/HEAD',
                'refs/remotes/upstream/develop',
              ]);
              await gitIn(repository, [
                'branch',
                '-q',
                '--set-upstream-to=upstream/develop',
                'picker',
              ]);

              expect((await stateRead()).notOnGitHub, isEmpty);
            },
          );

          test(
            'when its first commit is pushed with no upstream set, and the app reads its review, '
            'then the other is told not on GitHub.',
            () async {
              await gitIn(repository, [
                'push',
                '-q',
                'origin',
                '${commits.first}:refs/heads/picker',
              ]);

              expect((await stateRead()).notOnGitHub, [commits.last]);
            },
          );

          test(
            'when its first commit is pushed as "ada/picker", which the branch follows from then on, and the app reads its review, '
            'then the other is told not on GitHub.',
            () async {
              await gitIn(repository, [
                'push',
                '-q',
                'origin',
                '${commits.first}:refs/heads/ada/picker',
              ]);
              await gitIn(repository, [
                'branch',
                '-q',
                '--set-upstream-to=origin/ada/picker',
                'picker',
              ]);

              expect((await stateRead()).notOnGitHub, [commits.last]);
            },
          );

          test(
            'when it follows "feat/base" of acme/app, which it was cut from, both its commits are pushed as "picker" with no upstream set, and the app reads its review, '
            'then no commit is told not on GitHub.',
            () async {
              await gitIn(repository, [
                'push',
                '-q',
                'origin',
                'main:refs/heads/feat/base',
              ]);
              await gitIn(repository, [
                'branch',
                '-q',
                '--set-upstream-to=origin/feat/base',
                'picker',
              ]);
              await gitIn(repository, ['push', '-q', 'origin', 'picker']);

              expect((await stateRead()).notOnGitHub, isEmpty);
            },
          );

          test(
            'when both its commits are on "picker" of carol/app on GitHub, the first alone on acme/app\'s, and the app reads its review, '
            'then no commit is told not on GitHub.',
            () async {
              await remoteAt(
                repository,
                'https://github.com/carol/app.git',
                name: 'carol',
              );
              await gitIn(repository, ['push', '-q', 'carol', 'picker']);
              await gitIn(repository, [
                'push',
                '-q',
                'origin',
                '${commits.first}:refs/heads/picker',
              ]);

              expect((await stateRead()).notOnGitHub, isEmpty);
            },
          );

          test(
            'when its first commit is pushed to a remote that isn\'t GitHub\'s, and the app reads its review, '
            'then no commit is told not on GitHub.',
            () async {
              await remoteAt(
                repository,
                'https://git.example.com/acme/app.git',
                name: 'mirror',
              );
              await gitIn(repository, [
                'push',
                '-q',
                'mirror',
                '${commits.first}:refs/heads/picker',
              ]);

              expect((await stateRead()).notOnGitHub, isEmpty);
            },
          );
        },
      );

      group(
        'Given a chat\'s work on "feat/picker", two commits, none of them on GitHub, and the app viewing its review,',
        () {
          late DecisionWorld world;
          late String repository;
          late List<String> commits;
          late List<ReviewEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            commits = await commitEach(repository, [
              'Draw picker',
              'Name grips',
            ], branch: 'feat/picker');
          });

          /// Opens its review, its repository's remotes as they stand.
          Future<void> view() async {
            final chat = await world.coordinatorInRepository(repository);
            final page = await world.reviews.openForChat(chat.chatId);
            events = await world.reviewViewing(page.id!);
          }

          Future<List<String>?> toldOne() async {
            await until(
              () => events.last.state?.notOnGitHub?.length == 1,
              what: 'the review telling the one GitHub lacks',
            );
            return events.last.state!.notOnGitHub;
          }

          test(
            'when another computer pushes the first to acme/app, and a fetch here brings that branch for the first time, '
            'then the app is told that the second isn\'t on GitHub.',
            () async {
              final bare = await remoteAt(
                repository,
                'https://github.com/acme/app.git',
              );
              await view();

              await gitIn(bare, ['fetch', '-q', repository, 'feat/picker']);
              await gitIn(bare, [
                'update-ref',
                'refs/heads/feat/picker',
                commits.first,
              ]);
              await gitIn(repository, ['fetch', '-q', 'origin']);
              final told = await toldOne();

              expect(told, [commits.last]);
            },
          );

          test(
            'when its agent names acme/app as its remote and pushes the first there as "ada/picker", which the branch follows from then on, '
            'then the app is told that the second isn\'t on GitHub.',
            () async {
              await view();

              await remoteAt(repository, 'https://github.com/acme/app.git');
              await gitIn(repository, [
                'push',
                '-q',
                'origin',
                '${commits.first}:refs/heads/ada/picker',
              ]);
              await gitIn(repository, [
                'branch',
                '-q',
                '--set-upstream-to=origin/ada/picker',
                'feat/picker',
              ]);
              final told = await toldOne();

              expect(told, [commits.last]);
            },
          );
        },
      );

      test(
        'Given a chat\'s work on "picker", its first commit pushed to acme/app on GitHub, a second only here, "release/1.1" there with neither, and the app viewing its review, '
        'when a teammate takes both into "release/1.1" there, and a fetch here brings that alone, '
        'then the app is told that none is missing there.',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final bare = await remoteAt(
            repository,
            'https://github.com/acme/app.git',
          );
          await gitIn(repository, [
            'push',
            '-q',
            'origin',
            'main:refs/heads/release/1.1',
          ]);
          final [first, second] = await commitEach(repository, [
            'Draw picker',
            'Name grips',
          ], branch: 'picker');
          await gitIn(repository, [
            'push',
            '-q',
            'origin',
            '$first:refs/heads/picker',
          ]);
          final chat = await world.coordinatorInRepository(repository);
          final page = await world.reviews.openForChat(chat.chatId);
          final events = await world.reviewViewing(page.id!);
          final before = events.first.state!.notOnGitHub;

          await gitIn(bare, ['fetch', '-q', repository, 'picker']);
          await gitIn(bare, ['update-ref', 'refs/heads/release/1.1', second]);
          await gitIn(repository, ['fetch', '-q', 'origin']);
          await until(
            () => events.last.state?.notOnGitHub?.isEmpty ?? false,
            what: 'the review telling the fetch',
          );

          expect(
            [before, events.last.state!.notOnGitHub],
            [
              [second],
              isEmpty,
            ],
          );
        },
      );

      test(
        'Given a chat\'s work on "picker" in a repository that keeps its refs in a reftable, its first commit pushed to acme/app on GitHub, a second only here, and the app viewing its review, '
        'when its agent pushes the second, '
        'then the app is told that none is missing there.',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(
            name: 'app',
            refFormat: 'reftable',
          );
          await remoteAt(repository, 'https://github.com/acme/app.git');
          final [first, second] = await commitEach(repository, [
            'Draw picker',
            'Name grips',
          ], branch: 'picker');
          await gitIn(repository, [
            'push',
            '-q',
            'origin',
            '$first:refs/heads/picker',
          ]);
          final chat = await world.coordinatorInRepository(repository);
          final page = await world.reviews.openForChat(chat.chatId);
          final events = await world.reviewViewing(page.id!);
          final before = events.first.state!.notOnGitHub;

          await gitIn(repository, ['push', '-q', 'origin', 'picker']);
          await until(
            () => events.last.state?.notOnGitHub?.isEmpty ?? false,
            what: 'the review telling the push',
          );

          expect(
            [before, events.last.state!.notOnGitHub],
            [
              [second],
              isEmpty,
            ],
          );
        },
      );

      test(
        'Given the branch "sync" of acme/app, checked out nowhere, its first commit pushed to GitHub and a second only here, '
        'when a chat opens its review by its name, '
        'then the second is told not on GitHub.',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          await remoteAt(repository, 'https://github.com/acme/app.git');
          final commits = await commitEach(repository, [
            'Sync grips',
            'Name streams',
          ], branch: 'sync');
          await gitIn(repository, [
            'push',
            '-q',
            'origin',
            '${commits.first}:refs/heads/sync',
          ]);
          await gitIn(repository, ['checkout', '-q', 'main']);
          final chat = await world.coordinatorInRepository(repository);

          await world.reviews.openFor(
            chat.token,
            null,
            cwd: repository,
            branch: 'sync',
          );
          final page = (await world.pageRowsOf(chat)).single;
          final events = await world.reviewViewing(page.id!);

          expect(events.first.state!.notOnGitHub, [commits.last]);
        },
      );

      test(
        'Given the pull request 7 of acme/brakes, one commit, '
        'when the app reads its review, '
        'then no commit is told not on GitHub, as it\'s read from there.',
        () async {
          final repository = await gitRepository(name: 'brakes');
          final [commit] = await commitEach(repository, [
            'Fit pads',
          ], branch: 'pads');
          final (world, pageId) = await openPull(
            sessionBuilder,
            repository,
            number: 7,
          );
          final read = (await world.reviewViewing(pageId)).first;

          expect(
            [
              [for (final commit in read.view!.commits) commit.sha],
              read.state!.notOnGitHub,
            ],
            [
              [commit],
              isEmpty,
            ],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
