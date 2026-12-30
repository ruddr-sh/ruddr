import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// `ruddr review open --branch <name> --repo <path> --base <ref>` (S283;
/// review.md, Any branch opens as a review, from any chat): any local
/// branch, of any repository, opens as a review on the chat that asks,
/// without a push or a PR. Where it's checked out, what isn't committed
/// there is in it; where it isn't, it's read in the server's own clone,
/// and nothing is written in the repository. The same call brings it back,
/// from another chat too, as a PR's review moves; a `--base` replaces the
/// one it had, none keeps it. With no flags, a chat's work opens as before.
void main() {
  /// The repository [name] beside the others, whose origin's HEAD names
  /// main, where its own main is; upstream's main holds [upstreamMain]
  /// beyond it, and upstream's HEAD names develop, which holds
  /// [upstreamDevelop] beyond upstream's main; its branch [branch], made
  /// from upstream's develop, holds [own], checked out nowhere: main is.
  /// Each commit is its subject and the file it writes. Returns its path,
  /// and upstream's main's and develop's commits.
  Future<({String path, String upstreamMain, String upstreamDevelop})>
  forkWithUpstream({
    required String name,
    required String branch,
    required (String, String) upstreamMain,
    required (String, String) upstreamDevelop,
    required (String, String) own,
  }) async {
    final path = await gitRepository(name: name);
    await gitIn(path, ['update-ref', 'refs/remotes/origin/main', 'main']);
    await gitIn(path, [
      'symbolic-ref',
      'refs/remotes/origin/HEAD',
      'refs/remotes/origin/main',
    ]);
    final main = await commitChanges(
      path,
      upstreamMain.$1,
      branch: 'upstream-main',
      at: '2026-11-30T08:00:00Z',
      files: {upstreamMain.$2: 'fn grip() {\n  return 1\n}\n'},
    );
    final develop = await commitChanges(
      path,
      upstreamDevelop.$1,
      branch: 'upstream-develop',
      at: '2026-11-30T09:00:00Z',
      files: {upstreamDevelop.$2: 'fn develop() {\n  return 2\n}\n'},
    );
    await gitIn(path, ['update-ref', 'refs/remotes/upstream/main', main]);
    await gitIn(path, ['update-ref', 'refs/remotes/upstream/develop', develop]);
    await gitIn(path, [
      'symbolic-ref',
      'refs/remotes/upstream/HEAD',
      'refs/remotes/upstream/develop',
    ]);
    await commitChanges(
      path,
      own.$1,
      branch: branch,
      at: '2026-11-30T10:00:00Z',
      files: {own.$2: 'fn offline() {\n  return 3\n}\n'},
    );
    await gitIn(path, ['checkout', '-q', 'main']);
    await gitIn(path, ['branch', '-q', '-D', 'upstream-main']);
    await gitIn(path, ['branch', '-q', '-D', 'upstream-develop']);
    return (path: path, upstreamMain: main, upstreamDevelop: develop);
  }

  /// What git holds of the repository at [path] that a review could write:
  /// its worktrees, its refs, and its working tree's state.
  Future<List<String>> writtenIn(String path) async => [
    await gitIn(path, ['worktree', 'list', '--porcelain']),
    await gitIn(path, ['for-each-ref']),
    await gitIn(path, ['status', '--porcelain', '--ignored']),
  ];

  withServerpod(
    'Any local branch, opened as a review',
    (sessionBuilder, _) {
      group(
        'Given a coordinator in the repository "app" on main, '
        'and the worktree app-sync beside it on the branch "sync", made from main, holding "feat: Sync the grip" in lib/sync.sled, and lib/grip.sled written there, not committed yet,',
        () {
          late DecisionWorld world;
          late String repository;
          late String worktree;
          late String main;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            main = await gitIn(repository, ['rev-parse', 'main']);
            worktree = '$repository-sync';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'sync',
              worktree,
            ]);
            await commitChanges(
              worktree,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
            );
            await writeIn(worktree, 'lib/grip.sled', 'fn grip() {\n}\n');
            coordinator = await world.coordinatorInRepository(repository);
          });

          group(
            'when its agent runs `ruddr review open --repo` with app-sync\'s path,',
            () {
              late String line;
              late List<Page> pages;
              late ReviewView view;

              setUpAll(() async {
                line = await world.reviews.openFor(
                  coordinator.token,
                  null,
                  cwd: repository,
                  repo: worktree,
                );
                pages = await world.pageRowsOf(coordinator);
                view = (await world.reviewViewing(
                  pages.single.id!,
                )).first.view!;
              });

              test(
                'then it prints review-sync, a review its chat holds.',
                () {
                  expect(
                    [
                      line,
                      [
                        for (final page in pages)
                          (page.topic, page.kind, page.chatId),
                      ],
                    ],
                    [
                      'review-sync · review · close it with ruddr review close review-sync once its work is done',
                      [('review-sync', PageKind.review, coordinator.chatId)],
                    ],
                  );
                },
              );

              test(
                'then the review reads sync against main, from main\'s head.',
                () {
                  expect(
                    (view.branch, view.baseBranch, view.base),
                    ('sync', 'main', main),
                  );
                },
              );

              test(
                'then it holds "feat: Sync the grip", and lib/sync.sled with lib/grip.sled, not committed yet.',
                () {
                  expect(
                    [
                      [
                        for (final commit in view.commits)
                          if (!commit.uncommitted) commit.subject,
                      ],
                      view.commits.where((commit) => commit.uncommitted).length,
                      [for (final file in view.files) file.path]..sort(),
                    ],
                    [
                      ['feat: Sync the grip'],
                      1,
                      ['lib/grip.sled', 'lib/sync.sled'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the repositories "harbor" and "tide", each with a branch "draft" of its own file, '
        'and a coordinator in harbor\'s worktree on draft, which it reviewed,',
        () {
          late DecisionWorld world;
          late String harbor;
          late String tide;
          late String worktree;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            harbor = await gitRepository(name: 'harbor');
            tide = await gitRepository(name: 'tide');
            for (final (repository, file) in [
              (harbor, 'pier.md'),
              (tide, 'ebb.md'),
            ]) {
              await commitChanges(
                repository,
                'A draft',
                branch: 'draft',
                at: '2026-12-28T09:00:00Z',
                files: {file: 'One\n'},
              );
              await gitIn(repository, ['checkout', '-q', 'main']);
            }
            worktree = '$harbor-draft';
            await gitIn(harbor, ['worktree', 'add', '-q', worktree, 'draft']);
            coordinator = await world.coordinatorInRepository(worktree);
            await world.reviews.openFor(
              coordinator.token,
              null,
              branch: 'draft',
              cwd: worktree,
            );
          });

          group(
            'when that worktree is moved away, tide\'s on draft put in its place, and its agent reviews the branch there again,',
            () {
              late List<String> files;

              setUpAll(() async {
                await gitIn(harbor, [
                  'worktree',
                  'move',
                  worktree,
                  '$harbor-away',
                ]);
                await gitIn(tide, ['worktree', 'add', '-q', worktree, 'draft']);
                await world.reviews.openFor(
                  coordinator.token,
                  null,
                  branch: 'draft',
                  cwd: worktree,
                );
                final opened = (await world.pageRowsOf(coordinator)).last;
                final view = (await world.reviewViewing(
                  opened.id!,
                )).first.view!;
                files = [for (final file in view.files) file.path];
              });

              test('then the review is of tide\'s draft.', () {
                expect(files, ['ebb.md']);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app", the app watching its chat, '
        'and the review of the branch "sync" of its worktree app-sync, holding "feat: Sync the grip", open on its chat,',
        () {
          late DecisionWorld world;
          late String worktree;
          late Teammate coordinator;
          late int pageId;
          late List<ChatEvent> chatTold;
          late List<ReviewEvent> reviewTold;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            worktree = '$repository-sync';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'sync',
              worktree,
            ]);
            await commitChanges(
              worktree,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
            );
            coordinator = await world.coordinatorInRepository(repository);
            chatTold = <ChatEvent>[];
            final watch = world.streams
                .watch(coordinator.chatId)
                .listen(chatTold.add);
            addTearDown(watch.cancel);
            await until(
              () => chatTold.any((event) => event.kind == ChatEventKind.resync),
            );
            await world.reviews.openFor(
              coordinator.token,
              null,
              cwd: repository,
              branch: 'sync',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            reviewTold = await world.reviewViewing(pageId);
          });

          group(
            'when a commit "fix: Name the sync" lands on sync in app-sync,',
            () {
              late String fix;

              setUpAll(() async {
                fix = await commitChanges(
                  worktree,
                  'fix: Name the sync',
                  branch: 'sync',
                  at: '2026-11-30T10:00:00Z',
                  files: {'lib/sync.sled': 'fn sync() {\n  return 2\n}\n'},
                );
                await until(
                  () =>
                      chatTold.any(
                        (event) => (event.items ?? const <ChatItem>[]).any(
                          (item) =>
                              item.pageEntry?.kind == PageEntryKind.commit,
                        ),
                      ) &&
                      reviewTold.any(
                        (event) =>
                            event.kind == ReviewEventKind.head &&
                            event.view!.head == fix,
                      ),
                );
              });

              test('then its chat is told the commit\'s line, naming it.', () {
                expect(
                  [
                    for (final event in chatTold)
                      for (final item in event.items ?? const <ChatItem>[])
                        if (item.pageEntry?.kind == PageEntryKind.commit)
                          (item.pageEntry!.address, item.pageEntry!.text),
                  ],
                  [(fix, 'fix: Name the sync')],
                );
              });

              test(
                'then the review is read again at it, its commits both.',
                () {
                  final head = reviewTold.lastWhere(
                    (event) => event.kind == ReviewEventKind.head,
                  );

                  expect(
                    [for (final commit in head.view!.commits) commit.subject],
                    ['feat: Sync the grip', 'fix: Name the sync'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app", '
        'and the repository "basalt" beside it, whose origin\'s HEAD names its own main, where upstream\'s main holds "feat: Upstream grip" beyond it, upstream\'s HEAD naming develop, which holds "feat: Upstream develop" beyond upstream\'s main, '
        'and its branch "pebble-sync", made from upstream\'s develop, holding "feat: Sync offline", checked out nowhere,',
        () {
          late DecisionWorld world;
          late ({String path, String upstreamMain, String upstreamDevelop})
          basalt;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            basalt = await forkWithUpstream(
              name: 'basalt',
              branch: 'pebble-sync',
              upstreamMain: ('feat: Upstream grip', 'lib/grip.sled'),
              upstreamDevelop: ('feat: Upstream develop', 'lib/develop.sled'),
              own: ('feat: Sync offline', 'lib/offline.sled'),
            );
            coordinator = await world.coordinatorInRepository(repository);
          });

          group(
            'when its agent runs `ruddr review open --branch pebble-sync --base upstream/main` with basalt\'s path,',
            () {
              late List<String> before;
              late ReviewView view;
              late List<String> after;

              setUpAll(() async {
                before = await writtenIn(basalt.path);
                await world.reviews.openFor(
                  coordinator.token,
                  null,
                  cwd: repository,
                  branch: 'pebble-sync',
                  repo: basalt.path,
                  base: 'upstream/main',
                );
                final pageId = (await world.pageRowsOf(coordinator)).single.id!;
                view = await world.reviewOnceWhole(pageId);
                after = await writtenIn(basalt.path);
              });

              test(
                'then the review reads pebble-sync against upstream/main, from upstream\'s main.',
                () {
                  expect(
                    (view.branch, view.baseBranch, view.base),
                    ('pebble-sync', 'upstream/main', basalt.upstreamMain),
                  );
                },
              );

              test(
                'then it holds "feat: Upstream develop" and "feat: Sync offline", with lib/develop.sled and lib/offline.sled.',
                () {
                  expect(
                    [
                      [for (final commit in view.commits) commit.subject],
                      [for (final file in view.files) file.path]..sort(),
                    ],
                    [
                      ['feat: Upstream develop', 'feat: Sync offline'],
                      ['lib/develop.sled', 'lib/offline.sled'],
                    ],
                  );
                },
              );

              test(
                'then its code is read outside basalt, and basalt\'s worktrees, refs and files are as they were.',
                () {
                  expect(
                    [
                      view.path != null && !view.path!.startsWith(basalt.path),
                      after,
                    ],
                    [true, before],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator "first" in the repository "app", '
        'and the repository "basalt" beside it, its branch "pebble-sync" made from upstream\'s develop, beyond upstream\'s main, checked out nowhere, '
        'and the review of pebble-sync against upstream/main open on its chat,',
        () {
          late DecisionWorld world;
          late ({String path, String upstreamMain, String upstreamDevelop})
          basalt;
          late String repository;
          late Teammate first;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            basalt = await forkWithUpstream(
              name: 'basalt',
              branch: 'pebble-sync',
              upstreamMain: ('feat: Upstream grip', 'lib/grip.sled'),
              upstreamDevelop: ('feat: Upstream develop', 'lib/develop.sled'),
              own: ('feat: Sync offline', 'lib/offline.sled'),
            );
            first = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              first.token,
              null,
              cwd: repository,
              branch: 'pebble-sync',
              repo: basalt.path,
              base: 'upstream/main',
            );
          });

          test(
            'when its agent runs the same call again, '
            'then it prints the same topic, and its chat still holds the one review.',
            () async {
              final line = await world.reviews.openFor(
                first.token,
                null,
                cwd: repository,
                branch: 'pebble-sync',
                repo: basalt.path,
                base: 'upstream/main',
              );
              final pages = await world.pageRowsOf(first);

              expect(
                [
                  line,
                  [for (final page in pages) (page.topic, page.chatId)],
                ],
                [
                  'review-pebble-sync · review · close it with ruddr review close review-pebble-sync once its work is done',
                  [('review-pebble-sync', first.chatId)],
                ],
              );
            },
          );

          test(
            'when a second coordinator in app runs the same call, '
            'then the review moves to its chat.',
            () async {
              final second = await world.coordinatorBeside(first);
              final line = await world.reviews.openFor(
                second.token,
                null,
                cwd: repository,
                branch: 'pebble-sync',
                repo: basalt.path,
                base: 'upstream/main',
              );
              final pages = await world.pageRowsOf(first);

              expect(
                [
                  line,
                  [for (final page in pages) (page.topic, page.chatId)],
                ],
                [
                  'review-pebble-sync · review · moved here · close it with ruddr review close review-pebble-sync once its work is done',
                  [('review-pebble-sync', second.chatId)],
                ],
              );
            },
          );

          test(
            'when its agent runs the call again with no --base, '
            'then the review keeps upstream/main as its base.',
            () async {
              await world.reviews.openFor(
                first.token,
                null,
                cwd: repository,
                branch: 'pebble-sync',
                repo: basalt.path,
              );
              final pageId = (await world.pageRowsOf(first)).single.id!;
              final view = (await world.reviewViewing(pageId)).first.view!;

              expect(
                (view.baseBranch, view.base),
                ('upstream/main', basalt.upstreamMain),
              );
            },
          );

          test(
            'when its agent runs the call again with --base upstream/develop, '
            'then the review is read against upstream/develop, holding "feat: Sync offline" alone.',
            () async {
              await world.reviews.openFor(
                first.token,
                null,
                cwd: repository,
                branch: 'pebble-sync',
                repo: basalt.path,
                base: 'upstream/develop',
              );
              final pageId = (await world.pageRowsOf(first)).single.id!;
              final viewing = await world.reviewViewing(pageId);
              await until(
                () => viewing.any(
                  (event) => event.view?.base == basalt.upstreamDevelop,
                ),
                what: "the review's view on upstream/develop",
              );
              final view = viewing
                  .lastWhere((event) => event.view != null)
                  .view!;

              expect(
                [
                  view.baseBranch,
                  [for (final commit in view.commits) commit.subject],
                ],
                [
                  'upstream/develop',
                  ['feat: Sync offline'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app", on the branch "picker" holding "feat: Draw the picker", '
        'and the worktree app-sync beside it on the branch "sync", holding "feat: Sync the grip",',
        () {
          late DecisionWorld world;
          late String worktree;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            worktree = '$repository-sync';
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'sync',
              worktree,
            ]);
            await commitChanges(
              worktree,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
            );
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-30T09:30:00Z',
              files: {'lib/picker.sled': 'fn picker() {\n  return 1\n}\n'},
            );
            coordinator = await world.coordinatorInRepository(repository);
          });

          test(
            'when its agent runs `ruddr review open` with no flags in app-sync, '
            'then its own work opens, review-picker, on picker.',
            () async {
              final line = await world.reviews.openFor(
                coordinator.token,
                null,
                cwd: worktree,
              );
              final pageId = (await world.pageRowsOf(coordinator)).single.id!;
              final view = (await world.reviewViewing(pageId)).first.view!;

              expect(
                (line, view.source, view.branch),
                (
                  'review-picker · review · close it with ruddr review close review-picker once its work is done',
                  ReviewSource.branch,
                  'picker',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app" on the branch "sync", holding "feat: Sync the grip", '
        'and its index split, as core.splitIndex keeps it, and followup.txt written there, not committed yet,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
            );
            await gitIn(repository, ['config', 'core.splitIndex', 'true']);
            await gitIn(repository, ['update-index', '--split-index']);
            await writeIn(repository, 'followup.txt', 'work in progress\n');
            coordinator = await world.coordinatorInRepository(repository);
          });

          group(
            'when its agent runs `ruddr review open --repo` with app\'s path,',
            () {
              late List<String> before;
              late List<String> after;
              late ReviewView view;

              /// The files in app's git folder, by their names.
              List<String> gitFiles() => [
                for (final entry in Directory('$repository/.git').listSync())
                  entry.path.substring(entry.path.lastIndexOf('/') + 1),
              ]..sort();

              setUpAll(() async {
                before = gitFiles();
                await world.reviews.openFor(
                  coordinator.token,
                  null,
                  cwd: repository,
                  repo: repository,
                );
                final pageId = (await world.pageRowsOf(coordinator)).single.id!;
                view = (await world.reviewViewing(pageId)).first.view!;
                after = gitFiles();
              });

              test(
                'then app\'s git folder holds the files it held, no shared index written.',
                () {
                  expect(after, before);
                },
              );

              test(
                'then the review holds followup.txt, not committed yet, with lib/sync.sled.',
                () {
                  expect(
                    [for (final file in view.files) file.path]..sort(),
                    ['followup.txt', 'lib/sync.sled'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app" on the branch "sync", holding "feat: Sync the grip", '
        'and a tag named sync too, at main,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            await gitIn(repository, ['tag', 'sync', 'main']);
            await commitChanges(
              repository,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
            );
            coordinator = await world.coordinatorInRepository(repository);
          });

          test(
            'when its agent runs `ruddr review open --repo` with app\'s path, '
            'then the review reads the branch sync, holding "feat: Sync the grip".',
            () async {
              await world.reviews.openFor(
                coordinator.token,
                null,
                cwd: repository,
                repo: repository,
              );
              final pageId = (await world.pageRowsOf(coordinator)).single.id!;
              final view = (await world.reviewViewing(pageId)).first.view!;

              expect(
                [
                  view.branch,
                  [for (final commit in view.commits) commit.subject],
                ],
                [
                  'sync',
                  ['feat: Sync the grip'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app", its branch "release" where main is, '
        'and the review of its branch "sync", holding "feat: Sync the grip", against main, open on its chat and read,',
        () {
          late DecisionWorld world;
          late String repository;
          late String main;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            main = await gitIn(repository, ['rev-parse', 'main']);
            await gitIn(repository, ['branch', 'release', 'main']);
            await commitChanges(
              repository,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
            );
            coordinator = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              coordinator.token,
              null,
              cwd: repository,
              branch: 'sync',
              base: 'main',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.reviewViewing(pageId);
          });

          group('when its agent runs the call again with --base release,', () {
            late ReviewView view;

            setUpAll(() async {
              await world.reviews.openFor(
                coordinator.token,
                null,
                cwd: repository,
                branch: 'sync',
                base: 'release',
              );
              view = (await world.reviewViewing(pageId)).first.view!;
            });

            test(
              'then a new view of the review says it is against release, from main\'s commit.',
              () {
                expect((view.baseBranch, view.base), ('release', main));
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in the repository "app", '
        'and the repository "basalt" beside it, whose own main and upstream\'s main are at its first commit, '
        'and its branch "pebble-sync", made from "feat: Upstream grip" beyond them, holding "feat: Sync offline", checked out nowhere, '
        'and its review against its default branch open on the chat and read,',
        () {
          late DecisionWorld world;
          late String basalt;
          late String grip;
          late List<ReviewEvent> told;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            basalt = await gitRepository(name: 'basalt');
            await gitIn(basalt, [
              'update-ref',
              'refs/remotes/upstream/main',
              'main',
            ]);
            grip = await commitChanges(
              basalt,
              'feat: Upstream grip',
              branch: 'grip',
              at: '2026-11-30T08:00:00Z',
              files: {'lib/grip.sled': 'fn grip() {\n  return 1\n}\n'},
            );
            await commitChanges(
              basalt,
              'feat: Sync offline',
              branch: 'pebble-sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/offline.sled': 'fn offline() {\n  return 2\n}\n'},
            );
            await gitIn(basalt, ['checkout', '-q', 'main']);
            await gitIn(basalt, ['branch', '-q', '-D', 'grip']);
            final coordinator = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              coordinator.token,
              null,
              cwd: repository,
              branch: 'pebble-sync',
              repo: basalt,
            );
            final pageId = (await world.pageRowsOf(coordinator)).single.id!;
            told = await world.reviewViewing(pageId);
          });

          group(
            'when a fetch moves upstream\'s main to "feat: Upstream grip",',
            () {
              late ReviewView view;

              setUpAll(() async {
                await gitIn(basalt, [
                  'update-ref',
                  'refs/remotes/upstream/main',
                  grip,
                ]);
                await until(
                  () => told.any((event) => event.view?.base == grip),
                  what: 'the review read again from upstream\'s main',
                );
                view = told.lastWhere((event) => event.view != null).view!;
              });

              test(
                'then the review is read from "feat: Upstream grip", holding "feat: Sync offline" alone.',
                () {
                  expect(
                    [for (final commit in view.commits) commit.subject],
                    ['feat: Sync offline'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator in the repository "app", '
        'and the repository "sha" beside it, its objects named by SHA-256, its branch "sync" holding "feat: Sync the grip", checked out nowhere,',
        () {
          late DecisionWorld world;
          late String repository;
          late String sha;
          late String head;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            sha = '$repository-sha';
            await Directory(sha).create();
            await gitIn(sha, [
              'init',
              '-q',
              '--object-format=sha256',
              '-b',
              'main',
            ]);
            await gitIn(sha, ['commit', '-q', '--allow-empty', '-m', 'First']);
            head = await commitChanges(
              sha,
              'feat: Sync the grip',
              branch: 'sync',
              at: '2026-11-30T09:00:00Z',
              files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
            );
            await gitIn(sha, ['checkout', '-q', 'main']);
            coordinator = await world.coordinatorInRepository(repository);
          });

          test(
            'when its agent runs `ruddr review open --branch sync` with its path, '
            'then the review reads sync at its head, holding lib/sync.sled.',
            () async {
              await world.reviews.openFor(
                coordinator.token,
                null,
                cwd: repository,
                branch: 'sync',
                repo: sha,
              );
              final pageId = (await world.pageRowsOf(coordinator)).single.id!;
              final view = (await world.reviewViewing(pageId)).first.view!;

              expect(
                [
                  view.head,
                  [for (final file in view.files) file.path],
                ],
                [
                  head,
                  ['lib/sync.sled'],
                ],
              );
            },
          );
        },
      );

      group('Given a coordinator in the repository "app",', () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
        });

        test(
          'when its agent runs `ruddr review open --branch nowhere`, '
          'then it is refused, naming the branch, and its chat holds no review.',
          () async {
            final refused = await failureOf(
              () => world.reviews.openFor(
                coordinator.token,
                null,
                cwd: repository,
                branch: 'nowhere',
              ),
            );

            expect(
              [refused, await world.pageRowsOf(coordinator)],
              [
                agentError(
                  AgentErrorKind.invalid,
                  'app has no branch nowhere: its branches are local ones, by '
                  'their names, as `git branch` lists them',
                ),
                isEmpty,
              ],
            );
          },
        );

        test(
          'when its agent runs `ruddr review open --repo` with a path that isn\'t there, '
          'then it is refused, naming the path, and its chat holds no review.',
          () async {
            final missing = '$repository-gone';

            final refused = await failureOf(
              () => world.reviews.openFor(
                coordinator.token,
                null,
                cwd: repository,
                repo: missing,
              ),
            );

            expect(
              [refused, await world.pageRowsOf(coordinator)],
              [
                agentError(
                  AgentErrorKind.invalid,
                  '$missing is no folder here',
                ),
                isEmpty,
              ],
            );
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
