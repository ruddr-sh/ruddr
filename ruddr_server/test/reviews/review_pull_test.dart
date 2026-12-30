import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../github/support/fake_github.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/staged_reads.dart';

/// A PR's review (S115; review.md, Built in Ruddr): its head, base and
/// commits through gh, its code fetched into a clone the server keeps
/// under its data directory, one per repository, with a worktree per
/// review at its head; a new head on gh's poll adds its line to the chat
/// and reads the review again.
void main() {
  withServerpod('A PR\'s review', (sessionBuilder, _) {
    const url = 'https://github.com/acme/rocket-sled/pull/7';

    /// The PR in GitHub's shape: [head] on "brakes" over [base], the tip
    /// of [baseRef], both in [bare].
    Map<String, Object?> pullOf({
      required String head,
      required String base,
      required String baseRef,
      required String bare,
    }) => {
      'number': 7,
      'title': 'Tune the sled\'s brakes',
      'head': {
        'sha': head,
        'ref': 'brakes',
        'repo': {'clone_url': bare},
      },
      'base': {
        'sha': base,
        'ref': baseRef,
        'repo': {'clone_url': bare},
      },
    };

    /// Branch [name]'s ref at [sha], in GitHub's shape.
    Map<String, Object?> branchAt(String name, String sha) => {
      'ref': 'refs/heads/$name',
      'object': {'sha': sha, 'type': 'commit'},
    };

    /// A commit of the PR's list in GitHub's shape, by [author].
    Map<String, Object?> commitOf(
      String sha, {
      required String parent,
      required String message,
      required String author,
    }) => {
      'sha': sha,
      'parents': [
        {'sha': parent},
      ],
      'commit': {
        'message': message,
        'author': {'name': author, 'date': '2026-11-15T09:00:00Z'},
      },
    };

    group(
      'Given the PR acme/rocket-sled#7, "Tune the sled\'s brakes", whose one commit "feat: Tune the brakes" by Sled Maker changes line 2 of lib/sled.dart, on GitHub as gh reads it and in its repository, the server in WSL distro "Ubuntu-24.04",',
      () {
        late DecisionWorld world;
        late FakeGitHub github;
        late String repository;
        late String bare;
        late String main;
        late String tune;
        late Teammate first;

        setUpAll(() async {
          final gh = await FakeGh.make(token: 'gho_reviews');
          github = await FakeGitHub.start(token: 'gho_reviews', login: 'you');
          repository = await gitRepository(name: 'rocket-sled');
          main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.dart': numberedLines(3)},
          );
          tune = await commitChanges(
            repository,
            'feat: Tune the brakes',
            branch: 'brakes',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.dart': numberedLines(3, replaced: {2: 'brakes 2'}),
            },
          );
          bare = await bareRepository();
          await pushTo(repository, bare, main, 'refs/heads/main');
          await pushTo(repository, bare, tune, 'refs/pull/7/head');
          github
            ..put(
              '/repos/acme/rocket-sled/pulls/7',
              pullOf(head: tune, base: main, baseRef: 'main', bare: bare),
              modified: DateTime.utc(2026, 11, 15, 9),
            )
            ..putList(
              '/repos/acme/rocket-sled/pulls/7/commits',
              [
                commitOf(
                  tune,
                  parent: main,
                  message: 'feat: Tune the brakes\n\nWith more grip.',
                  author: 'Sled Maker',
                ),
              ],
              modified: DateTime.utc(2026, 11, 15, 9),
            );
          world = await DecisionWorld.start(
            sessionBuilder,
            github: clientOf(
              github,
              gh,
              now: DateTime.now,
              log: <String>[],
            ),
            wslDistro: 'Ubuntu-24.04',
          );
          first = await world.coordinatorOf('desk');
        });

        group(
          'when its agent opens its review with `ruddr review open`, and the app reads it, each file\'s changes and each commit\'s lens as they show,',
          () {
            late String line;
            late ReviewView view;
            late String worktree;
            late String worktreeHead;
            late String worktreeSled;

            setUpAll(() async {
              line = await world.reviews.openFor(first.token, url);
              final page = (await world.pageRowsOf(first)).single;
              view = await readWhole(
                world.reviews,
                page.id!,
                await world.reviewOnceWhole(page.id!),
              );
              worktree =
                  '${world.directory}/reviews/github.com/acme/rocket-sled/'
                  '.ruddr/review-pr-rocket-sled-7';
              worktreeHead = await gitIn(worktree, ['rev-parse', 'HEAD']);
              worktreeSled = File('$worktree/lib/sled.dart').readAsStringSync();
            });

            test('then it prints its topic, as a page\'s open does.', () {
              expect(line, 'pr-rocket-sled-7 · review');
            });

            test(
              'then its file\'s change is read from the code fetched, at both ends.',
              () {
                expect(
                  [
                    for (final file in view.files)
                      for (final change in file.changes)
                        for (final line in change.lines)
                          (
                            file.path,
                            line.kind,
                            line.oldLine,
                            line.newLine,
                            line.text,
                          ),
                  ],
                  [
                    ('lib/sled.dart', ReviewLineKind.context, 1, 1, 'line 1'),
                    (
                      'lib/sled.dart',
                      ReviewLineKind.removed,
                      2,
                      null,
                      'line 2',
                    ),
                    (
                      'lib/sled.dart',
                      ReviewLineKind.added,
                      null,
                      2,
                      'brakes 2',
                    ),
                    ('lib/sled.dart', ReviewLineKind.context, 3, 3, 'line 3'),
                  ],
                );
              },
            );

            test('then its commits are gh\'s, with their authors there.', () {
              expect(
                [
                  for (final commit in view.commits)
                    (commit.sha, commit.subject, commit.author),
                ],
                [(tune, 'feat: Tune the brakes', 'Sled Maker')],
              );
            });

            test(
              'then the server\'s clone of its repository keeps a worktree of its head under the data directory.',
              () {
                expect(
                  [worktreeHead, worktreeSled],
                  [
                    tune,
                    numberedLines(3, replaced: {2: 'brakes 2'}),
                  ],
                );
              },
            );

            test(
              'then it says its code lives in that worktree, in "Ubuntu-24.04" (S184).',
              () {
                expect((view.path, view.wslDistro), (worktree, 'Ubuntu-24.04'));
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the PR acme/rocket-sled#7, whose one commit is "feat: Tune the brakes", opened by its agent, gh read every 50 ms, the app reading it,',
      () {
        late DecisionWorld world;
        late FakeGitHub github;
        late String repository;
        late String bare;
        late String main;
        late String tune;
        late Teammate first;
        late int pageId;
        late List<ReviewEvent> events;

        setUp(() async {
          final gh = await FakeGh.make(token: 'gho_reviews');
          github = await FakeGitHub.start(token: 'gho_reviews', login: 'you');
          repository = await gitRepository(name: 'rocket-sled');
          main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.dart': numberedLines(3)},
          );
          tune = await commitChanges(
            repository,
            'feat: Tune the brakes',
            branch: 'brakes',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.dart': numberedLines(3, replaced: {2: 'brakes 2'}),
            },
          );
          bare = await bareRepository();
          await pushTo(repository, bare, main, 'refs/heads/main');
          await pushTo(repository, bare, tune, 'refs/pull/7/head');
          github
            ..put(
              '/repos/acme/rocket-sled/pulls/7',
              pullOf(head: tune, base: main, baseRef: 'main', bare: bare),
              modified: DateTime.utc(2026, 11, 15, 9),
            )
            ..putList(
              '/repos/acme/rocket-sled/pulls/7/commits',
              [
                commitOf(
                  tune,
                  parent: main,
                  message: 'feat: Tune the brakes',
                  author: 'Sled Maker',
                ),
              ],
              modified: DateTime.utc(2026, 11, 15, 9),
            );
          world = await DecisionWorld.start(
            sessionBuilder,
            github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
            pullEvery: const Duration(milliseconds: 50),
          );
          first = await world.coordinatorOf('desk');
          await world.reviews.openFor(first.token, url);
          pageId = (await world.pageRowsOf(first)).single.id!;
          events = await world.reviewViewing(pageId);
        });

        test(
          'when a commit "fix: Bleed the brakes" is pushed to the PR, and gh reads it as its head, '
          'then the chat holds its line and the review is read again at it, its commits both.',
          () async {
            final bleed = await commitChanges(
              repository,
              'fix: Bleed the brakes',
              branch: 'brakes',
              at: '2026-11-15T10:00:00Z',
              files: {
                'lib/sled.dart': numberedLines(3, replaced: {2: 'bled 2'}),
              },
            );
            await pushTo(repository, bare, bleed, 'refs/pull/7/head');
            github
              ..put(
                '/repos/acme/rocket-sled/pulls/7',
                pullOf(head: bleed, base: main, baseRef: 'main', bare: bare),
                modified: DateTime.utc(2026, 11, 15, 10),
              )
              ..putList(
                '/repos/acme/rocket-sled/pulls/7/commits',
                [
                  commitOf(
                    tune,
                    parent: main,
                    message: 'feat: Tune the brakes',
                    author: 'Sled Maker',
                  ),
                  commitOf(
                    bleed,
                    parent: tune,
                    message: 'fix: Bleed the brakes',
                    author: 'Sled Maker',
                  ),
                ],
                modified: DateTime.utc(2026, 11, 15, 10),
              );
            // Its folder, as it stands, is told too, at the head before.
            bool atBleed(ReviewEvent event) =>
                event.kind == ReviewEventKind.head && event.view!.head == bleed;
            await until(
              () => events.any(atBleed),
              what: 'the review told at the new commit',
            );
            final head = events.firstWhere(atBleed);
            final chat = await world.streams.page(first.chatId);

            expect(
              [
                [
                  for (final item in chat.items)
                    if (item.pageEntry?.kind == PageEntryKind.commit)
                      (item.pageEntry!.address, item.pageEntry!.text),
                ],
                [for (final commit in head.view!.commits) commit.sha],
              ],
              [
                [(bleed, 'fix: Bleed the brakes')],
                [tune, bleed],
              ],
            );
          },
        );

        test(
          'when the PR is force-pushed to a commit "feat: Tune the brakes again" over main, and gh reads it as its head, '
          'then the app is told the review at it with that push, from tune\'s commit to the new one, over main\'s, tune\'s commit replaced under it.',
          () async {
            await gitIn(repository, ['checkout', '-q', '-B', 'brakes', main]);
            final again = await commitChanges(
              repository,
              'feat: Tune the brakes again',
              branch: 'brakes',
              at: '2026-11-15T10:00:00Z',
              files: {
                'lib/sled.dart': numberedLines(3, replaced: {2: 'again 2'}),
              },
            );
            await pushTo(repository, bare, again, 'refs/pull/7/head');
            github
              ..put(
                '/repos/acme/rocket-sled/pulls/7',
                pullOf(head: again, base: main, baseRef: 'main', bare: bare),
                modified: DateTime.utc(2026, 11, 15, 10),
              )
              ..putList(
                '/repos/acme/rocket-sled/pulls/7/commits',
                [
                  commitOf(
                    again,
                    parent: main,
                    message: 'feat: Tune the brakes again',
                    author: 'Sled Maker',
                  ),
                ],
                modified: DateTime.utc(2026, 11, 15, 10),
              );
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == again,
              ),
            );
            final view = events
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;

            expect(
              [
                for (final push in view.pushes!)
                  [
                    push.folder,
                    push.was,
                    push.head,
                    push.onto,
                    [for (final commit in push.replaced) commit.sha],
                  ],
              ],
              [
                [
                  '',
                  tune,
                  again,
                  main,
                  [tune],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the PR acme/rocket-sled#7 over main, opened by its agent, whose commits are "feat: Tune the brakes", changing lib/sled.dart, then "feat: Add the brakes", adding lib/brakes.dart, and the branch release at the first,',
      () {
        late DecisionWorld world;
        late FakeGitHub github;
        late String repository;
        late String bare;
        late String tune;
        late String add;
        late Teammate first;
        late int pageId;

        setUp(() async {
          final gh = await FakeGh.make(token: 'gho_reviews');
          github = await FakeGitHub.start(token: 'gho_reviews', login: 'you');
          repository = await gitRepository(name: 'rocket-sled');
          final main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.dart': numberedLines(3)},
          );
          tune = await commitChanges(
            repository,
            'feat: Tune the brakes',
            branch: 'brakes',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.dart': numberedLines(3, replaced: {2: 'brakes 2'}),
            },
          );
          add = await commitChanges(
            repository,
            'feat: Add the brakes',
            branch: 'brakes',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/brakes.dart': numberedLines(2)},
          );
          bare = await bareRepository();
          await pushTo(repository, bare, main, 'refs/heads/main');
          await pushTo(repository, bare, tune, 'refs/heads/release');
          await pushTo(repository, bare, add, 'refs/pull/7/head');
          github
            ..put(
              '/repos/acme/rocket-sled/pulls/7',
              pullOf(head: add, base: main, baseRef: 'main', bare: bare),
              modified: DateTime.utc(2026, 11, 15, 9, 30),
            )
            ..put(
              '/repos/acme/rocket-sled/git/ref/heads/main',
              branchAt('main', main),
              modified: DateTime.utc(2026, 11, 15, 8),
            )
            ..put(
              '/repos/acme/rocket-sled/git/ref/heads/release',
              branchAt('release', tune),
              modified: DateTime.utc(2026, 11, 15, 9),
            )
            ..putList(
              '/repos/acme/rocket-sled/pulls/7/commits',
              [
                commitOf(
                  tune,
                  parent: main,
                  message: 'feat: Tune the brakes',
                  author: 'Sled Maker',
                ),
                commitOf(
                  add,
                  parent: tune,
                  message: 'feat: Add the brakes',
                  author: 'Sled Maker',
                ),
              ],
              modified: DateTime.utc(2026, 11, 15, 9, 30),
            );
          world = await DecisionWorld.start(
            sessionBuilder,
            github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
          );
          first = await world.coordinatorOf('desk');
          await world.reviews.openFor(first.token, url);
          pageId = (await world.pageRowsOf(first)).single.id!;
          await world.reviewViewing(pageId);
        });

        test(
          'when the PR is retargeted to release, its head unchanged, and its agent opens its review again, '
          'then the review is of release, from its first commit, with the second\'s file and commit alone.',
          () async {
            github
              ..put(
                '/repos/acme/rocket-sled/pulls/7',
                pullOf(head: add, base: tune, baseRef: 'release', bare: bare),
                modified: DateTime.utc(2026, 11, 15, 10),
              )
              ..putList(
                '/repos/acme/rocket-sled/pulls/7/commits',
                [
                  commitOf(
                    add,
                    parent: tune,
                    message: 'feat: Add the brakes',
                    author: 'Sled Maker',
                  ),
                ],
                modified: DateTime.utc(2026, 11, 15, 10),
              );
            await world.reviews.openFor(first.token, url);
            final view = (await world.reviewViewing(pageId)).first.view!;

            expect(
              [
                view.baseBranch,
                view.base,
                [for (final file in view.files) file.path],
                [for (final commit in view.commits) commit.sha],
              ],
              [
                'release',
                tune,
                ['lib/brakes.dart'],
                [add],
              ],
            );
          },
        );

        test(
          'when main takes the first commit, its head unchanged, gh reading main\'s new tip and still listing both commits, and its agent opens its review again, '
          'then the review is of main from its first commit, with the second\'s file and commit alone.',
          () async {
            await pushTo(repository, bare, tune, 'refs/heads/main');
            github
              ..put(
                '/repos/acme/rocket-sled/pulls/7',
                pullOf(head: add, base: tune, baseRef: 'main', bare: bare),
                modified: DateTime.utc(2026, 11, 15, 10),
              )
              ..put(
                '/repos/acme/rocket-sled/git/ref/heads/main',
                branchAt('main', tune),
                modified: DateTime.utc(2026, 11, 15, 10),
              );
            await world.reviews.openFor(first.token, url);
            final view = (await world.reviewViewing(pageId)).first.view!;

            expect(
              [
                view.baseBranch,
                view.base,
                [for (final file in view.files) file.path],
                [for (final commit in view.commits) commit.sha],
              ],
              [
                'main',
                tune,
                ['lib/brakes.dart'],
                [add],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the PR acme/rocket-sled#7 over main, opened by its agent, gh read every 50 ms, whose commits are "feat: Tune the brakes", changing lib/sled.dart, then "feat: Add the brakes", adding lib/brakes.dart, the app reading it,',
      () {
        late DecisionWorld world;
        late FakeGitHub github;
        late String repository;
        late String bare;
        late String tune;
        late String add;
        late Teammate first;
        late List<ReviewEvent> events;

        setUp(() async {
          final gh = await FakeGh.make(token: 'gho_reviews');
          github = await FakeGitHub.start(token: 'gho_reviews', login: 'you');
          repository = await gitRepository(name: 'rocket-sled');
          final main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.dart': numberedLines(3)},
          );
          tune = await commitChanges(
            repository,
            'feat: Tune the brakes',
            branch: 'brakes',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.dart': numberedLines(3, replaced: {2: 'brakes 2'}),
            },
          );
          add = await commitChanges(
            repository,
            'feat: Add the brakes',
            branch: 'brakes',
            at: '2026-11-15T09:30:00Z',
            files: {'lib/brakes.dart': numberedLines(2)},
          );
          bare = await bareRepository();
          await pushTo(repository, bare, main, 'refs/heads/main');
          await pushTo(repository, bare, add, 'refs/pull/7/head');
          github
            ..put(
              '/repos/acme/rocket-sled/pulls/7',
              pullOf(head: add, base: main, baseRef: 'main', bare: bare),
              modified: DateTime.utc(2026, 11, 15, 9, 30),
            )
            ..put(
              '/repos/acme/rocket-sled/git/ref/heads/main',
              branchAt('main', main),
              modified: DateTime.utc(2026, 11, 15, 8),
            )
            ..putList(
              '/repos/acme/rocket-sled/pulls/7/commits',
              [
                commitOf(
                  tune,
                  parent: main,
                  message: 'feat: Tune the brakes',
                  author: 'Sled Maker',
                ),
                commitOf(
                  add,
                  parent: tune,
                  message: 'feat: Add the brakes',
                  author: 'Sled Maker',
                ),
              ],
              modified: DateTime.utc(2026, 11, 15, 9, 30),
            );
          world = await DecisionWorld.start(
            sessionBuilder,
            github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
            pullEvery: const Duration(milliseconds: 50),
          );
          first = await world.coordinatorOf('desk');
          await world.reviews.openFor(first.token, url);
          final pageId = (await world.pageRowsOf(first)).single.id!;
          events = await world.reviewViewing(pageId);
        });

        test(
          'when main takes the first commit on GitHub, the PR as gh reads it unchanged, '
          'then the app is told the review read again from that commit, with the second\'s file and commit alone, and the chat holds no commit\'s line.',
          () async {
            await pushTo(repository, bare, tune, 'refs/heads/main');
            github.put(
              '/repos/acme/rocket-sled/git/ref/heads/main',
              branchAt('main', tune),
              modified: DateTime.utc(2026, 11, 15, 10),
            );
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.base == tune,
              ),
            );
            final view = events
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
            final chat = await world.streams.page(first.chatId);

            expect(
              [
                view.head,
                [for (final file in view.files) file.path],
                [for (final commit in view.commits) commit.sha],
                [
                  for (final item in chat.items)
                    if (item.pageEntry?.kind == PageEntryKind.commit) item.id,
                ],
              ],
              [
                add,
                ['lib/brakes.dart'],
                [add],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the PR acme/rocket-sled#7, whose one commit changes line 2 of lib/sled.dart with a message, as gh gives it, "    Tune the brakes" then "    With more grip.", each line starting with four spaces,',
      () {
        late DecisionWorld world;
        late Teammate first;

        setUpAll(() async {
          final gh = await FakeGh.make(token: 'gho_reviews');
          final github = await FakeGitHub.start(
            token: 'gho_reviews',
            login: 'you',
          );
          final repository = await gitRepository(name: 'rocket-sled');
          final main = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {'lib/sled.dart': numberedLines(3)},
          );
          final tune = await commitChanges(
            repository,
            'Tune the brakes',
            branch: 'brakes',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/sled.dart': numberedLines(3, replaced: {2: 'brakes 2'}),
            },
          );
          final bare = await bareRepository();
          await pushTo(repository, bare, main, 'refs/heads/main');
          await pushTo(repository, bare, tune, 'refs/pull/7/head');
          github
            ..put(
              '/repos/acme/rocket-sled/pulls/7',
              pullOf(head: tune, base: main, baseRef: 'main', bare: bare),
              modified: DateTime.utc(2026, 11, 15, 9),
            )
            ..putList(
              '/repos/acme/rocket-sled/pulls/7/commits',
              [
                commitOf(
                  tune,
                  parent: main,
                  message: '    Tune the brakes\n\n    With more grip.\n',
                  author: 'Sled Maker',
                ),
              ],
              modified: DateTime.utc(2026, 11, 15, 9),
            );
          world = await DecisionWorld.start(
            sessionBuilder,
            github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
          );
          first = await world.coordinatorOf('desk');
        });

        test(
          'when its agent opens its review with `ruddr review open`, and the app reads it, '
          'then its commit comes with that whole message, its spaces kept.',
          () async {
            await world.reviews.openFor(first.token, url);
            final page = (await world.pageRowsOf(first)).single;
            final view = (await world.reviewViewing(page.id!)).first.view!;

            expect(
              [for (final commit in view.commits) commit.message],
              ['    Tune the brakes\n\n    With more grip.'],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
