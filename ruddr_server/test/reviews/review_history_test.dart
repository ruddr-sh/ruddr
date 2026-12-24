import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_records.dart';

/// A review's History (S200; review.md, Round 4, Commits): the force
/// pushes its folders took, each with the commits it replaced, kept; where
/// your last review stood on its line; and what a commit alone changed,
/// each line with its numbers at both ends.
void main() {
  withServerpod('A review\'s History', (sessionBuilder, _) {
    /// The review's clock.
    final ten = DateTime.utc(2026, 11, 25, 10);

    group(
      'Given the review of the branch "picker", its commits "feat: Draw the picker" then "fix: Name the picker" beyond main, read by the app, the review\'s clock at 10:00,',
      () {
        late DecisionWorld world;
        late String repository;
        late String main;
        late String draw;
        late String name;
        late int pageId;
        late List<ReviewEvent> events;

        /// Commits [message] on the branch, over what it's at, and waits
        /// for the app to be told the review at it; returns its hash.
        Future<String> commitOnPicker(String message, String text) async {
          final commit = await commitChanges(
            repository,
            message,
            branch: 'picker',
            at: '2026-11-25T09:30:00Z',
            files: {'lib/picker.dart': text},
          );
          await until(
            () => events.any(
              (event) =>
                  event.kind == ReviewEventKind.head &&
                  event.view!.head == commit,
            ),
          );
          return commit;
        }

        /// Moves the branch at once to a new commit of [message] over
        /// main, holding draw's files, as a force push of a branch rebuilt
        /// does, and waits for the app to be told the review at it; returns
        /// its hash.
        Future<String> forcePush(String message) async {
          final rebuilt = await gitIn(repository, [
            'commit-tree',
            '$draw^{tree}',
            '-p',
            main,
            '-m',
            message,
          ], at: '2026-11-25T09:30:00Z');
          await gitIn(repository, ['reset', '-q', '--hard', rebuilt]);
          await until(
            () => events.any(
              (event) =>
                  event.kind == ReviewEventKind.head &&
                  event.view!.head == rebuilt,
            ),
          );
          return rebuilt;
        }

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, now: () => ten);
          repository = await gitRepository(name: 'app');
          main = await gitIn(repository, ['rev-parse', 'main']);
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          name = await commitChanges(
            repository,
            'fix: Name the picker',
            branch: 'picker',
            at: '2026-11-25T09:00:00Z',
            files: {
              'lib/picker.dart': numberedLines(3, replaced: {2: 'named 2'}),
            },
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        test(
          'when its branch is moved to a new commit "feat: Draw the named picker" over main, as a force push replacing both, '
          'then the app is told the review at it with that push, at 10:00, from fix\'s commit to the new one, over main\'s, the two commits it replaced under it, oldest first, each with its parent and its message.',
          () async {
            final pushed = await forcePush('feat: Draw the named picker');

            final view = events
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
            expect(
              [
                for (final push in view.pushes!)
                  [
                    push.folder,
                    push.at,
                    push.was,
                    push.head,
                    push.onto,
                    [
                      for (final commit in push.replaced)
                        [commit.sha, commit.parents, commit.message],
                    ],
                  ],
              ],
              [
                [
                  '',
                  ten,
                  name,
                  pushed,
                  main,
                  [
                    [
                      draw,
                      [main],
                      'feat: Draw the picker',
                    ],
                    [
                      name,
                      [draw],
                      'fix: Name the picker',
                    ],
                  ],
                ],
              ],
            );
          },
        );

        test(
          'when a commit "fix: Bleed the picker" lands on its branch over fix\'s, '
          'then the app is told the review at it with no push.',
          () async {
            await commitOnPicker(
              'fix: Bleed the picker',
              numberedLines(3, replaced: {2: 'bled 2'}),
            );

            final view = events
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
            expect(view.pushes, isEmpty);
          },
        );

        group(
          'and its branch moved to a new commit "feat: Draw the named picker" over main, as a force push replacing both,',
          () {
            setUp(() async {
              await forcePush('feat: Draw the named picker');
            });

            test(
              'when the server starts again, and the app reads the review, '
              'then it still holds that push, the two commits it replaced under it.',
              () async {
                await world.restart();
                final again = await world.reviewViewing(pageId);

                expect(
                  [
                    for (final push in again.first.view!.pushes!)
                      [for (final commit in push.replaced) commit.sha],
                  ],
                  [
                    [draw, name],
                  ],
                );
              },
            );

            test(
              'when the app asks for fix\'s own changes of lib/picker.dart, '
              'then they run from draw\'s commit, its line 2 written over (review-r5 v2, Loading: the list has no lines).',
              () async {
                final diff = await world.reviews.commitDiff(
                  pageId,
                  name,
                  path: 'lib/picker.dart',
                );

                expect(
                  [
                    diff.sha,
                    diff.parent,
                    [
                      for (final file in diff.files)
                        for (final change in file.changes)
                          for (final line in change.lines)
                            [
                              file.path,
                              line.kind,
                              line.oldLine,
                              line.newLine,
                              line.text,
                            ],
                    ],
                  ],
                  [
                    name,
                    draw,
                    [
                      [
                        'lib/picker.dart',
                        ReviewLineKind.context,
                        1,
                        1,
                        'line 1',
                      ],
                      [
                        'lib/picker.dart',
                        ReviewLineKind.removed,
                        2,
                        null,
                        'line 2',
                      ],
                      [
                        'lib/picker.dart',
                        ReviewLineKind.added,
                        null,
                        2,
                        'named 2',
                      ],
                      [
                        'lib/picker.dart',
                        ReviewLineKind.context,
                        3,
                        3,
                        'line 3',
                      ],
                    ],
                  ],
                );
              },
            );
          },
        );

        group(
          'and its branch reset to main, dropping both, the app told the review at main,',
          () {
            setUp(() async {
              await gitIn(repository, ['reset', '-q', '--hard', main]);
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == main,
                ),
              );
            });

            test(
              'when a commit "feat: Redraw the picker" lands on it, '
              'then the app is told the review at it with that reset kept, at 10:00, from fix\'s commit to main\'s, the two commits it replaced under it.',
              () async {
                await commitOnPicker(
                  'feat: Redraw the picker',
                  numberedLines(2),
                );

                final view = events
                    .lastWhere((event) => event.kind == ReviewEventKind.head)
                    .view!;
                expect(
                  [
                    for (final push in view.pushes!)
                      [
                        push.folder,
                        push.at,
                        push.was,
                        push.head,
                        [for (final commit in push.replaced) commit.sha],
                      ],
                  ],
                  [
                    [
                      '',
                      ten,
                      name,
                      main,
                      [draw, name],
                    ],
                  ],
                );
              },
            );
          },
        );

        group(
          'and its branch reset to main, dropping both, the app told the review at main, then with "line 1" and "line 2" staged in lib/picker.dart,',
          () {
            setUp(() async {
              await gitIn(repository, ['reset', '-q', '--hard', main]);
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == main,
                ),
                what: 'the review told at main',
              );
              final file = File('$repository/lib/picker.dart');
              await file.parent.create(recursive: true);
              await file.writeAsString('line 1\nline 2\n');
              await gitIn(repository, ['add', 'lib/picker.dart']);
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.folders!.any(
                        (folder) =>
                            folder.head == main && folder.uncommitted != null,
                      ),
                ),
                what: 'the review told with the staged lines',
              );
            });

            test(
              'when they are committed as "feat: Redraw the picker", '
              'then the app is told the review at it with that reset kept alone, from fix\'s commit to main\'s, the two commits it replaced under it.',
              () async {
                await commitOnPicker(
                  'feat: Redraw the picker',
                  'line 1\nline 2\n',
                );

                final view = events
                    .lastWhere((event) => event.kind == ReviewEventKind.head)
                    .view!;
                expect(
                  [
                    for (final push in view.pushes!)
                      [
                        push.was,
                        push.head,
                        [for (final commit in push.replaced) commit.sha],
                      ],
                  ],
                  [
                    [
                      name,
                      main,
                      [draw, name],
                    ],
                  ],
                );
              },
            );
          },
        );

        group(
          'and its branch reset to main, dropping both, read by the review once git wrote main\'s files and index there and before it moved the branch, then the branch moved, the app told the review at main,',
          () {
            setUp(() async {
              final branchMove = await HeldRefMove.make(
                repository,
                ref: 'refs/heads/picker',
                to: main,
              );
              final reset = gitIn(repository, ['reset', '-q', '--hard', main]);
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.folders!.isEmpty,
                ),
                what: 'the review told with no folder',
              );
              await branchMove.release();
              await reset;
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.head == main,
                ),
                what: 'the review told at main',
              );
            });

            test(
              'when a commit "feat: Redraw the picker" lands on it, '
              'then the app is told the review at it with that reset kept, at 10:00, from fix\'s commit to main\'s, the two commits it replaced under it.',
              () async {
                final redrawn = await commitBranchFirst(
                  repository,
                  'feat: Redraw the picker',
                  branch: 'picker',
                  at: '2026-11-25T09:30:00Z',
                  parent: main,
                  like: draw,
                  read: () => until(
                    () =>
                        events
                            .lastWhere((event) => event.view != null)
                            .view!
                            .head !=
                        main,
                    what: 'the review read once the branch moved',
                  ),
                );
                await until(
                  () => events.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view!.head == redrawn,
                  ),
                  what: 'the review told at redraw\'s commit',
                );

                final view = events
                    .lastWhere((event) => event.kind == ReviewEventKind.head)
                    .view!;
                expect(
                  [
                    for (final push in view.pushes!)
                      [
                        push.folder,
                        push.at,
                        push.was,
                        push.head,
                        [for (final commit in push.replaced) commit.sha],
                      ],
                  ],
                  [
                    [
                      '',
                      ten,
                      name,
                      main,
                      [draw, name],
                    ],
                  ],
                );
              },
            );

            test(
              'when the server starts again and a commit "feat: Redraw the picker" lands on it, '
              'then the app is told the review at it with that reset kept alone, from fix\'s commit to main\'s, the two commits it replaced under it.',
              () async {
                await world.restart();
                events = await world.reviewViewing(pageId);
                final redrawn = await commitBranchFirst(
                  repository,
                  'feat: Redraw the picker',
                  branch: 'picker',
                  at: '2026-11-25T09:30:00Z',
                  parent: main,
                  like: draw,
                  read: () => until(
                    () =>
                        events
                            .lastWhere((event) => event.view != null)
                            .view!
                            .head !=
                        main,
                    what: 'the review read once the branch moved',
                  ),
                );
                await until(
                  () => events.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view!.head == redrawn,
                  ),
                  what: 'the review told at redraw\'s commit',
                );

                final view = events
                    .lastWhere((event) => event.kind == ReviewEventKind.head)
                    .view!;
                expect(
                  [
                    for (final push in view.pushes!)
                      [
                        push.was,
                        push.head,
                        [for (final commit in push.replaced) commit.sha],
                      ],
                  ],
                  [
                    [
                      name,
                      main,
                      [draw, name],
                    ],
                  ],
                );
              },
            );
          },
        );

        group('and your Seen at fix\'s commit,', () {
          setUp(() async {
            final told = events.length;
            await world.reviews.seen(pageId);
            await until(() => events.length > told);
          });

          test(
            'when a commit "fix: Bleed the picker" lands on its branch over it, '
            'then your last review stands after fix\'s commit, at 10:00, and bleed\'s alone is since it.',
            () async {
              final bleed = await commitOnPicker(
                'fix: Bleed the picker',
                numberedLines(3, replaced: {2: 'bled 2'}),
              );

              final state = events
                  .lastWhere((event) => event.kind == ReviewEventKind.head)
                  .state!;
              expect(
                [
                  state.seenAt,
                  [
                    for (final seen in state.seen!)
                      [seen.folder, seen.head, seen.after],
                  ],
                  state.since,
                ],
                [
                  ten,
                  [
                    ['', name, name],
                  ],
                  [bleed],
                ],
              );
            },
          );

          test(
            'when its branch is moved to a new commit "feat: Draw the named picker" over main, as a force push replacing both, '
            'then your last review stands after fix\'s commit, among those the push replaced, and the new one is since it.',
            () async {
              final pushed = await forcePush('feat: Draw the named picker');

              final state = events
                  .lastWhere((event) => event.kind == ReviewEventKind.head)
                  .state!;
              expect(
                [
                  [
                    for (final seen in state.seen!)
                      [seen.folder, seen.head, seen.after],
                  ],
                  state.since,
                ],
                [
                  [
                    ['', name, name],
                  ],
                  [pushed],
                ],
              );
            },
          );

          group(
            'and its branch then reset to main, dropping both, the app told the review at main,',
            () {
              setUp(() async {
                await gitIn(repository, ['reset', '-q', '--hard', main]);
                await until(
                  () => events.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view!.head == main,
                  ),
                  what: 'the review told at main',
                );
              });

              test(
                'when a commit "feat: Redraw the picker" lands on it, '
                'then your last review still stands after fix\'s commit, among those the reset replaced, and redraw\'s alone is since it.',
                () async {
                  final redrawn = await commitOnPicker(
                    'feat: Redraw the picker',
                    numberedLines(2),
                  );

                  final state = events
                      .lastWhere((event) => event.kind == ReviewEventKind.head)
                      .state!;
                  expect(
                    [
                      [
                        for (final seen in state.seen!)
                          [seen.folder, seen.head, seen.after],
                      ],
                      state.since,
                    ],
                    [
                      [
                        ['', name, name],
                      ],
                      [redrawn],
                    ],
                  );
                },
              );
            },
          );

          group(
            'and its branch then reset to main, dropping both, read by the review once git wrote main\'s files and index there and before it moved the branch, then the branch moved, the app told the review at main,',
            () {
              setUp(() async {
                final branchMove = await HeldRefMove.make(
                  repository,
                  ref: 'refs/heads/picker',
                  to: main,
                );
                final reset = gitIn(repository, [
                  'reset',
                  '-q',
                  '--hard',
                  main,
                ]);
                await until(
                  () => events.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view!.folders!.isEmpty,
                  ),
                  what: 'the review told with no folder',
                );
                await branchMove.release();
                await reset;
                await until(
                  () => events.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view!.head == main,
                  ),
                  what: 'the review told at main',
                );
              });

              test(
                'when a commit "feat: Redraw the picker" lands on it, '
                'then your last review still stands after fix\'s commit, among those the reset replaced, and redraw\'s alone is since it.',
                () async {
                  final redrawn = await commitOnPicker(
                    'feat: Redraw the picker',
                    numberedLines(2),
                  );

                  final state = events
                      .lastWhere((event) => event.kind == ReviewEventKind.head)
                      .state!;
                  expect(
                    [
                      [
                        for (final seen in state.seen!)
                          [seen.folder, seen.head, seen.after],
                      ],
                      state.since,
                    ],
                    [
                      [
                        ['', name, name],
                      ],
                      [redrawn],
                    ],
                  );
                },
              );
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "picker", its commit "feat: Draw the picker" beyond main, read by the app, and git to be held as the server keeps a reset to main,',
      () {
        late HeldGit git;
        late String repository;
        late String main;
        late String draw;
        late List<ReviewEvent> events;

        /// Whether the app was told the review at [head].
        bool toldAt(String head) => events.any(
          (event) =>
              event.kind == ReviewEventKind.head && event.view!.head == head,
        );

        setUp(() async {
          git = await HeldGit.make();
          final world = await DecisionWorld.start(
            sessionBuilder,
            now: () => ten,
            git: git.git,
            gitEnvironment: git.environment,
          );
          // Before the server stops, which waits for its read.
          addTearDown(git.release);
          repository = await gitRepository(name: 'app');
          main = await gitIn(repository, ['rev-parse', 'main']);
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await world.reviewViewing(pageId);
          // What the server asks first as it keeps a push: which commits
          // the new head left out.
          await git.holdLast('^$main');
        });

        test(
          'when its branch is reset to main, and git is held, then the app isn\'t told the review at main yet.',
          () async {
            await gitIn(repository, ['reset', '-q', '--hard', main]);
            await until(() => git.held, what: 'git held as the reset is kept');

            expect(toldAt(main), isFalse);
          },
        );

        group('and its branch reset to main, git held then,', () {
          setUp(() async {
            await gitIn(repository, ['reset', '-q', '--hard', main]);
            await until(() => git.held, what: 'git held as the reset is kept');
          });

          test(
            'when a commit "feat: Redraw the picker" lands on it, and git goes on, '
            'then the app is told the review at it with that reset kept alone, from draw\'s commit to main\'s, draw\'s commit under it.',
            () async {
              final redrawn = await commitChanges(
                repository,
                'feat: Redraw the picker',
                branch: 'picker',
                at: '2026-11-25T09:30:00Z',
                files: {'lib/picker.dart': numberedLines(2)},
              );
              await git.release();
              await until(
                () => toldAt(redrawn),
                what: 'the review told at redraw\'s commit',
              );

              final view = events
                  .lastWhere((event) => event.kind == ReviewEventKind.head)
                  .view!;
              expect(
                [
                  for (final push in view.pushes!)
                    [
                      push.was,
                      push.head,
                      [for (final commit in push.replaced) commit.sha],
                    ],
                ],
                [
                  [
                    draw,
                    main,
                    [draw],
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "picker", whose commit "feat: Draw the picker" writes lib/picker.dart\'s 5 lines, '
      'then "fix: Name the picker" writes its line 2 over and adds a line 6, and adds lib/names.sled, of 3 lines headed "AUTOMATICALLY GENERATED CODE", read by the app,',
      () {
        late DecisionWorld world;
        late String draw;
        late String name;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          name = await commitChanges(
            repository,
            'fix: Name the picker',
            branch: 'picker',
            at: '2026-11-25T09:00:00Z',
            files: {
              'lib/picker.dart': numberedLines(6, replaced: {2: 'named 2'}),
              'lib/names.sled': numberedLines(
                3,
                replaced: {1: '// AUTOMATICALLY GENERATED CODE DO NOT MODIFY'},
              ),
            },
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await world.reviewViewing(pageId);
        });

        /// [diff]'s file at [path].
        ReviewFile fileOf(ReviewCommitDiff diff, String path) =>
            diff.files.singleWhere((file) => file.path == path);

        group('when the app asks for fix\'s own changes,', () {
          late ReviewCommitDiff diff;

          setUpAll(() async {
            diff = await world.reviews.commitDiff(pageId, name);
          });

          test(
            'then they run from its parent, draw\'s commit, and hold lib/names.sled, added, generated and folded, and lib/picker.dart, changed.',
            () {
              expect(
                [
                  diff.sha,
                  diff.parent,
                  [
                    for (final file in diff.files)
                      [file.path, file.status, file.generated, file.folded],
                  ],
                ],
                [
                  name,
                  draw,
                  [
                    ['lib/names.sled', ReviewFileStatus.added, true, true],
                    ['lib/picker.dart', ReviewFileStatus.changed, false, false],
                  ],
                ],
              );
            },
          );

          test(
            'then lib/picker.dart\'s change has its line counts, lines 1 to 5 at draw\'s and 1 to 6 at fix\'s, and none of its lines (review-r5 v2, Loading).',
            () {
              expect(
                [
                  for (final change in fileOf(diff, 'lib/picker.dart').changes)
                    [
                      change.oldStart,
                      change.oldCount,
                      change.newStart,
                      change.newCount,
                      change.lines,
                    ],
                ],
                [
                  [1, 5, 1, 6, isEmpty],
                ],
              );
            },
          );

          test(
            'then lib/names.sled has one change and none of its lines, counting the 3 lines it adds.',
            () {
              expect(
                [
                  for (final change in fileOf(diff, 'lib/names.sled').changes)
                    [
                      change.oldCount,
                      change.newCount,
                      change.lines,
                      change.commits,
                    ],
                ],
                [
                  [
                    0,
                    3,
                    isEmpty,
                    [name],
                  ],
                ],
              );
            },
          );
        });

        test(
          'when the app asks for fix\'s own changes of lib/picker.dart alone, '
          'then each of its lines carries its numbers at both ends, line 2 written over and line 6 added, each of those fix\'s own.',
          () async {
            final diff = await world.reviews.commitDiff(
              pageId,
              name,
              path: 'lib/picker.dart',
            );

            expect(
              [
                for (final change in fileOf(diff, 'lib/picker.dart').changes)
                  for (final line in change.lines)
                    [
                      line.kind,
                      line.oldLine,
                      line.newLine,
                      line.text,
                      line.commit,
                    ],
              ],
              [
                [ReviewLineKind.context, 1, 1, 'line 1', null],
                [ReviewLineKind.removed, 2, null, 'line 2', name],
                [ReviewLineKind.added, null, 2, 'named 2', name],
                [ReviewLineKind.context, 3, 3, 'line 3', null],
                [ReviewLineKind.context, 4, 4, 'line 4', null],
                [ReviewLineKind.context, 5, 5, 'line 5', null],
                [ReviewLineKind.added, null, 6, 'line 6', name],
              ],
            );
          },
        );

        test(
          'when the app asks for fix\'s own changes of lib/names.sled alone, '
          'then it gets that file with its lines, its 3 lines added, numbered 1 to 3 at fix\'s commit.',
          () async {
            final diff = await world.reviews.commitDiff(
              pageId,
              name,
              path: 'lib/names.sled',
            );

            expect(
              [
                for (final file in diff.files)
                  [
                    file.path,
                    [
                      for (final change in file.changes)
                        for (final line in change.lines)
                          [line.kind, line.oldLine, line.newLine],
                    ],
                  ],
              ],
              [
                [
                  'lib/names.sled',
                  [
                    [ReviewLineKind.added, null, 1],
                    [ReviewLineKind.added, null, 2],
                    [ReviewLineKind.added, null, 3],
                  ],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "sleds", whose commit "feat: List every sled" adds lib/sleds.tsv, of 20,001 rows that each name lib/sleds.tsv in their third column, '
      'then "refactor: Call the brake a stop" moves lib/brake.sled to lib/stop.sled and writes its line 2 over, then "feat: Draw the sled" adds art/sled.png, a binary one, '
      'then "chore: Merge main" brings in main\'s lib/bell.sled, of 2 lines, read by the app,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String listed;
        late String called;
        late String drawn;
        late String merged;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'yard');
          final start = await commitChanges(
            repository,
            'chore: Lay the brake',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/brake.sled': numberedLines(9)},
          );
          await commitChanges(
            repository,
            'feat: Ring the bell',
            branch: 'main',
            at: '2026-11-25T08:30:00Z',
            files: {'lib/bell.sled': numberedLines(2)},
          );
          await gitIn(repository, ['checkout', '-q', '-b', 'sleds', start]);
          listed = await commitChanges(
            repository,
            'feat: List every sled',
            branch: 'sleds',
            at: '2026-11-25T09:00:00Z',
            files: {
              'lib/sleds.tsv': [
                for (var row = 1; row <= 20001; row++)
                  '$row\tsled\tlib/sleds.tsv\tred\n',
              ].join(),
            },
          );
          called = await commitChanges(
            repository,
            'refactor: Call the brake a stop',
            branch: 'sleds',
            at: '2026-11-25T09:10:00Z',
            moves: {'lib/brake.sled': 'lib/stop.sled'},
            files: {
              'lib/stop.sled': numberedLines(9, replaced: {2: 'stop 2'}),
            },
          );
          drawn = await commitChanges(
            repository,
            'feat: Draw the sled',
            branch: 'sleds',
            at: '2026-11-25T09:20:00Z',
            files: {'art/sled.png': 'PNG\x00\x01\x02\n'},
          );
          await gitIn(repository, [
            'merge',
            '-q',
            '--no-ff',
            '-m',
            'chore: Merge main',
            'main',
          ], at: '2026-11-25T09:30:00Z');
          merged = await gitIn(repository, ['rev-parse', 'HEAD']);
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await world.reviewViewing(pageId);
        });

        /// Each file of commit [sha]'s own changes as History lists it: its
        /// path, the one it was moved from, its status, whether it's binary
        /// and whether it's folded, and each change's lines at its parent
        /// and at it.
        Future<List<Object?>> listedAt(String sha) async => [
          for (final file in (await world.reviews.commitDiff(
            pageId,
            sha,
          )).files)
            [
              file.path,
              file.from,
              file.status,
              (binary: file.binary, folded: file.folded),
              [
                for (final change in file.changes)
                  (change.oldCount, change.newCount),
              ],
            ],
        ];

        test(
          'when History asks for "feat: List every sled"\'s files, '
          'then it lists lib/sleds.tsv alone, added, folded as too long to show whole, its 20,001 lines counted, whatever its rows say (S690).',
          () async {
            final files = await listedAt(listed);

            expect(files, [
              [
                'lib/sleds.tsv',
                null,
                ReviewFileStatus.added,
                (binary: false, folded: true),
                [(0, 20001)],
              ],
            ]);
          },
        );

        test(
          'when History asks for "refactor: Call the brake a stop"\'s files, '
          'then it lists lib/stop.sled alone, moved from lib/brake.sled, its change of lines 1 to 5.',
          () async {
            final files = await listedAt(called);

            expect(files, [
              [
                'lib/stop.sled',
                'lib/brake.sled',
                ReviewFileStatus.renamed,
                (binary: false, folded: false),
                [(5, 5)],
              ],
            ]);
          },
        );

        test(
          'when History asks for "feat: Draw the sled"\'s files, '
          'then it lists art/sled.png alone, added, binary, no line of it counted.',
          () async {
            final files = await listedAt(drawn);

            expect(files, [
              [
                'art/sled.png',
                null,
                ReviewFileStatus.added,
                (binary: true, folded: false),
                [(0, 0)],
              ],
            ]);
          },
        );

        test(
          'when History asks for "chore: Merge main"\'s files, '
          'then it lists lib/bell.sled alone, added over the branch\'s own commits, its 2 lines counted.',
          () async {
            final files = await listedAt(merged);

            expect(files, [
              [
                'lib/bell.sled',
                null,
                ReviewFileStatus.added,
                (binary: false, folded: false),
                [(0, 2)],
              ],
            ]);
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s work on the branch "picker" over main, committed at 8:00, whose commit "feat: Draw the picker" wrote its lib/picker.dart, '
      'then another chat\'s commit "feat: Steer the sled" its lib/sled.dart, read by the app,',
      () {
        late DecisionWorld world;
        late String repository;
        late String main;
        late String draw;
        late String steer;
        late int pageId;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, now: () => ten);
          repository = await gitRepository(name: 'app');
          // Another chat's files are those it wrote since the base was
          // committed.
          main = await commitChanges(
            repository,
            'chore: Start the app',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'README.md': 'App\n'},
          );
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-25T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(2)},
          );
          steer = await commitChanges(
            repository,
            'feat: Steer the sled',
            branch: 'picker',
            at: '2026-11-25T09:30:00Z',
            files: {'lib/sled.dart': numberedLines(2)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          final other = await world.coordinatorBeside(coordinator);
          await world.recordFor(coordinator, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 25, 8, 50),
            ),
          ], session: 'picker');
          await world.recordFor(other, [
            claudeWrite(
              '$repository/lib/sled.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 25, 9, 20),
            ),
          ], session: 'sled');
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        group('and your Seen there,', () {
          setUp(() async {
            await world.reviews.seen(pageId);
          });

          test(
            'when, the server down, main takes a commit "chore: Move main on" at 10:00, its branch is rebased onto it, and the server starts again, '
            'then the app is told the review at the rebased head with that push, draw\'s commit alone under it.',
            () async {
              await world.decisions.close();
              final moved = await gitIn(repository, [
                'commit-tree',
                '$main^{tree}',
                '-p',
                main,
                '-m',
                'chore: Move main on',
              ], at: '2026-11-25T10:00:00Z');
              await gitIn(repository, ['update-ref', 'refs/heads/main', moved]);
              await gitIn(repository, ['rebase', '-q', 'main']);
              final rebased = await gitIn(repository, ['rev-parse', 'picker']);
              await world.restart();
              final again = await world.reviewViewing(pageId);
              await until(
                () => again.any((event) => event.view?.head == rebased),
              );

              final view = again
                  .lastWhere((event) => event.view?.head == rebased)
                  .view!;
              expect(
                [
                  for (final push in view.pushes!)
                    [
                      push.head,
                      [for (final commit in push.replaced) commit.sha],
                    ],
                ],
                [
                  [
                    rebased,
                    [draw],
                  ],
                ],
              );
            },
          );
        });

        test(
          'when its branch is moved to one commit "feat: Draw the picker and steer the sled" over main, holding both, as a squash pushed, '
          'then the app is told the review at it with that push, draw\'s commit alone under it.',
          () async {
            final squashed = await gitIn(repository, [
              'commit-tree',
              '$steer^{tree}',
              '-p',
              main,
              '-m',
              'feat: Draw the picker and steer the sled',
            ], at: '2026-11-25T09:45:00Z');
            await gitIn(repository, ['reset', '-q', '--hard', squashed]);
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == squashed,
              ),
            );

            final view = events
                .lastWhere((event) => event.kind == ReviewEventKind.head)
                .view!;
            expect(
              [
                for (final push in view.pushes!)
                  [for (final commit in push.replaced) commit.sha],
              ],
              [
                [draw],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s work in "app" on the branch "picker", with its commit "feat: Draw the picker", '
      'and in its worktree app-sled on the branch "sled", with its commit "feat: Steer the sled", read by the app,',
      () {
        late DecisionWorld world;
        late String sled;
        late String main;
        late String steer;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, now: () => ten);
          final repository = await gitRepository(name: 'app');
          main = await gitIn(repository, ['rev-parse', 'main']);
          sled = '${Directory(repository).parent.path}/app-sled';
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-25T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(2)},
          );
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'sled',
            sled,
            'main',
          ]);
          steer = await commitChanges(
            sled,
            'feat: Steer the sled',
            branch: 'sled',
            at: '2026-11-25T09:30:00Z',
            files: {'lib/sled.dart': numberedLines(2)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          await world.recordFor(coordinator, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 25, 8, 50),
            ),
            claudeWrite(
              '$sled/lib/sled.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 25, 9, 20),
            ),
          ], session: 'work');
          final pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await world.reviewViewing(pageId);
        });

        group(
          'and app-sled\'s branch reset to main, dropping its commit, the app told the review without app-sled,',
          () {
            setUp(() async {
              await gitIn(sled, ['reset', '-q', '--hard', main]);
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.folders!.length == 1,
                ),
                within: const Duration(seconds: 30),
              );
            });

            test(
              'when a commit "feat: Steer the sled again" lands in app-sled, '
              'then the app is told the review with app-sled again, and that reset kept, from steer\'s commit to main\'s, steer\'s commit under it.',
              () async {
                final again = await commitChanges(
                  sled,
                  'feat: Steer the sled again',
                  branch: 'sled',
                  at: '2026-11-25T09:45:00Z',
                  files: {'lib/sled.dart': numberedLines(3)},
                );
                await until(
                  () => events.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view!.commits.any(
                          (commit) => commit.sha == again,
                        ),
                  ),
                  within: const Duration(seconds: 30),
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
                        [for (final commit in push.replaced) commit.sha],
                      ],
                  ],
                  [
                    [
                      '../app-sled',
                      steer,
                      main,
                      [steer],
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", whose commit "feat: Colour the picker blue" writes lib/picker.dart over main\'s first, '
      'then main\'s later commit "feat: Colour the picker red", which it conflicts with, read by the app,',
      () {
        late DecisionWorld world;
        late String repository;
        late String blue;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, now: () => ten);
          repository = await gitRepository(name: 'app');
          final start = await commitChanges(
            repository,
            'chore: Start the picker',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/picker.dart': 'default\n'},
          );
          await commitChanges(
            repository,
            'feat: Colour the picker red',
            branch: 'main',
            at: '2026-11-25T09:30:00Z',
            files: {'lib/picker.dart': 'red\n'},
          );
          await gitIn(repository, ['checkout', '-q', '-b', 'picker', start]);
          blue = await commitChanges(
            repository,
            'feat: Colour the picker blue',
            branch: 'picker',
            at: '2026-11-25T09:00:00Z',
            files: {'lib/picker.dart': 'blue\n'},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          final pageId = (await world.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await world.reviewViewing(pageId);
        });

        group(
          'and its rebase onto main paused on the conflict, the app told the review with no folder,',
          () {
            setUp(() async {
              // git stops the rebase with an error; the review telling no
              // folder says it stopped.
              await gitIn(
                repository,
                ['rebase', 'main'],
              ).then<void>((_) {}, onError: (Object _) {});
              await until(
                () => events.any(
                  (event) =>
                      event.kind == ReviewEventKind.head &&
                      event.view!.folders!.isEmpty,
                ),
              );
            });

            test(
              'when the conflict is resolved, lib/picker.dart kept blue, and the rebase goes on, '
              'then the app is told the review at the rebased commit with that move kept, from blue\'s commit to it, blue\'s commit under it.',
              () async {
                await File(
                  '$repository/lib/picker.dart',
                ).writeAsString('blue\n');
                await gitIn(repository, ['add', 'lib/picker.dart']);
                await gitIn(repository, [
                  '-c',
                  'core.editor=true',
                  'rebase',
                  '--continue',
                ]);
                final rebased = await gitIn(repository, [
                  'rev-parse',
                  'picker',
                ]);
                await until(
                  () => events.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view!.head == rebased,
                  ),
                );

                final view = events
                    .lastWhere((event) => event.kind == ReviewEventKind.head)
                    .view!;
                expect(
                  [
                    for (final push in view.pushes!)
                      [
                        push.was,
                        push.head,
                        [for (final commit in push.replaced) commit.sha],
                      ],
                  ],
                  [
                    [
                      blue,
                      rebased,
                      [blue],
                    ],
                  ],
                );
              },
            );

            group(
              'and the rebase given up, its branch started again at main\'s commit, the app told the review at it,',
              () {
                late String red;

                setUp(() async {
                  red = await gitIn(repository, ['rev-parse', 'main']);
                  await gitIn(repository, ['rebase', '--quit']);
                  await gitIn(repository, ['reset', '-q', '--hard', 'main']);
                  // Moved before it's checked out, so no read finds it there
                  // at blue's commit.
                  await gitIn(repository, ['branch', '-f', 'picker', 'main']);
                  await gitIn(repository, ['checkout', '-q', 'picker']);
                  await until(
                    () => events.any(
                      (event) =>
                          event.kind == ReviewEventKind.head &&
                          event.view!.head == red,
                    ),
                    what: 'the review told at main\'s commit',
                  );
                });

                test(
                  'when a commit "feat: Colour the picker blue again" lands on it, '
                  'then the app is told the review at it with that move kept, from blue\'s commit to main\'s, blue\'s commit under it.',
                  () async {
                    final again = await commitBranchFirst(
                      repository,
                      'feat: Colour the picker blue again',
                      branch: 'picker',
                      at: '2026-11-25T09:45:00Z',
                      parent: red,
                      like: blue,
                      read: () => until(
                        () =>
                            events
                                .lastWhere((event) => event.view != null)
                                .view!
                                .head !=
                            red,
                        what: 'the review read once the branch moved',
                      ),
                    );
                    await until(
                      () => events.any(
                        (event) =>
                            event.kind == ReviewEventKind.head &&
                            event.view!.head == again,
                      ),
                      what: 'the review told at the new commit',
                    );

                    final view = events
                        .lastWhere(
                          (event) => event.kind == ReviewEventKind.head,
                        )
                        .view!;
                    expect(
                      [
                        for (final push in view.pushes!)
                          [
                            push.was,
                            push.head,
                            [for (final commit in push.replaced) commit.sha],
                          ],
                      ],
                      [
                        [
                          blue,
                          red,
                          [blue],
                        ],
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s work in "app" on the branch "picker", with its commit "feat: Draw the picker", '
      'and in its worktree app-sled on the branch "sled", made from that commit, with its commit "feat: Steer the sled", '
      'then draw\'s commit amended in app as "feat: Draw the named picker", read by the app,',
      () {
        late DecisionWorld world;
        late String draw;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, now: () => ten);
          final repository = await gitRepository(name: 'app');
          final sled = '${Directory(repository).parent.path}/app-sled';
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-25T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(2)},
          );
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'sled',
            sled,
            draw,
          ]);
          await commitChanges(
            sled,
            'feat: Steer the sled',
            branch: 'sled',
            at: '2026-11-25T09:30:00Z',
            files: {'lib/sled.dart': numberedLines(2)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          await world.recordFor(coordinator, [
            claudeWrite(
              '$repository/lib/picker.dart',
              cwd: repository,
              at: DateTime.utc(2026, 11, 25, 8, 50),
            ),
            claudeWrite(
              '$sled/lib/sled.dart',
              cwd: sled,
              at: DateTime.utc(2026, 11, 25, 9, 20),
            ),
          ], session: 'work');
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          final events = await world.reviewViewing(pageId);
          await gitIn(repository, [
            'commit',
            '-q',
            '--amend',
            '-m',
            'feat: Draw the named picker',
          ]);
          final amended = await gitIn(repository, ['rev-parse', 'picker']);
          await until(
            () => events.any(
              (event) =>
                  event.kind == ReviewEventKind.head &&
                  event.view!.head == amended,
            ),
          );
        });

        test(
          'when the app asks for the own changes of the commit the amend replaced, by its key, '
          'then they come from app, its lib/picker.dart.',
          () async {
            final diff = await world.reviews.commitDiff(pageId, draw);

            expect(
              [
                diff.key,
                diff.folder,
                [for (final file in diff.files) file.path],
              ],
              [
                draw,
                '',
                ['lib/picker.dart'],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
