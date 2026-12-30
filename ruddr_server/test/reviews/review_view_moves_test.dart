import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reviews/review_view_moves.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/view_moves.dart';

/// A review's new head told by what moved (S665): an app that reads the
/// view's moves is told its view whole in its snapshot alone, then each new
/// head by what moved of its view and its state; an app on A462 goes on
/// with each new head whole. Either way, the view and the state it holds
/// are the same.
void main() {
  withServerpod(
    'A review\'s new head told by what moved',
    (
      sessionBuilder,
      endpoints,
    ) {
      /// Whether [events] told a view at [head], whole or by what moved.
      bool toldAt(List<ReviewEvent> events, String head) => events.any(
        (event) => (event.view?.head ?? event.viewMove?.head) == head,
      );

      group(
        'Given the review of the branch "picker", checked out nowhere, two commits beyond main: "feat: Draw a", which changes line 2 of lib/a.dart, then "feat: Draw b", which changes line 2 of lib/b.dart, followed by an app that reads the view\'s moves and by an app on A462, which reads the state\'s,',
        () {
          late DecisionWorld world;
          late String repository;
          late List<ReviewEvent> heads;
          late List<ReviewEvent> moves;
          late List<String> commits;

          /// The moved head [events] told.
          ReviewViewMove viewMoveIn(List<ReviewEvent> events) => events
              .singleWhere((event) => event.kind == ReviewEventKind.headMoved)
              .viewMove!;

          /// Waits until both apps were told the view at [head].
          Future<void> toldBoth(String head) => until(
            () => toldAt(heads, head) && toldAt(moves, head),
            what: 'both apps told of the new head',
          );

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'chore: Lay the app out',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {
                'lib/a.dart': numberedLines(3),
                'lib/b.dart': numberedLines(3),
              },
            );
            commits = [
              await commitChanges(
                repository,
                'feat: Draw a',
                branch: 'picker',
                at: '2026-11-15T09:00:00Z',
                files: {
                  'lib/a.dart': numberedLines(3, replaced: {2: 'a 2'}),
                },
              ),
              await commitChanges(
                repository,
                'feat: Draw b',
                branch: 'picker',
                at: '2026-11-15T09:30:00Z',
                files: {
                  'lib/b.dart': numberedLines(3, replaced: {2: 'b 2'}),
                },
              ),
            ];
            await gitIn(repository, ['checkout', '-q', '--detach']);
            final coordinator = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              coordinator.token,
              null,
              cwd: repository,
              branch: 'picker',
            );
            final pageId = (await world.pageRowsOf(coordinator)).single.id!;
            // Its folder stands, which is told too, to who follows it by then.
            await world.reviewOnceWhole(pageId);
            heads = await world.reviewViewing(pageId, readsMoves: true);
            moves = await world.reviewViewing(
              pageId,
              readsMoves: true,
              readsViewMoves: true,
            );
          });

          group(
            'when "fix: Draw a again" changes line 3 of lib/a.dart on picker,',
            () {
              setUp(() async {
                await toldBoth(
                  await commitOn(
                    repository,
                    'fix: Draw a again',
                    branch: 'picker',
                    at: '2026-11-15T10:00:00Z',
                    files: {
                      'lib/a.dart': numberedLines(
                        3,
                        replaced: {2: 'a 2', 3: 'a 3'},
                      ),
                    },
                  ),
                );
              });

              test(
                'then the app that reads the view\'s moves is told the new head by what moved: lib/a.dart\'s entry at its place, and the new commit at its own, nothing gone.',
                () {
                  final told = viewMoveIn(moves);

                  expect(
                    [
                      [for (final file in told.files) file.path],
                      told.filesAt,
                      told.filesGone,
                      [for (final commit in told.commits) commit.subject],
                      told.commitsAt,
                      told.commitsGone,
                    ],
                    [
                      ['lib/a.dart'],
                      [0],
                      isEmpty,
                      ['fix: Draw a again'],
                      [2],
                      isEmpty,
                    ],
                  );
                },
              );

              test(
                'then the view and the state it holds are those the app on A462 was told.',
                () {
                  expect(movedOf(moves), wholeOf(heads));
                },
              );
            },
          );

          group('when "feat: Draw ab" adds lib/ab.dart on picker,', () {
            setUp(() async {
              await toldBoth(
                await commitOn(
                  repository,
                  'feat: Draw ab',
                  branch: 'picker',
                  at: '2026-11-15T10:00:00Z',
                  files: {'lib/ab.dart': numberedLines(2)},
                ),
              );
            });

            test(
              'then the app that reads the view\'s moves is told the new head by what moved: lib/ab.dart\'s entry put in between lib/a.dart and lib/b.dart, and the new commit last.',
              () {
                final told = viewMoveIn(moves);

                expect(
                  [
                    [for (final file in told.files) file.path],
                    told.filesAt,
                    [for (final commit in told.commits) commit.subject],
                    told.commitsAt,
                  ],
                  [
                    ['lib/ab.dart'],
                    [1],
                    ['feat: Draw ab'],
                    [2],
                  ],
                );
              },
            );

            test(
              'then the view and the state it holds are those the app on A462 was told.',
              () {
                expect(movedOf(moves), wholeOf(heads));
              },
            );
          });

          group(
            'when "fix: Leave b" puts lib/b.dart back as main has it on picker,',
            () {
              setUp(() async {
                await toldBoth(
                  await commitOn(
                    repository,
                    'fix: Leave b',
                    branch: 'picker',
                    at: '2026-11-15T10:00:00Z',
                    files: {'lib/b.dart': numberedLines(3)},
                  ),
                );
              });

              test(
                'then the app that reads the view\'s moves is told the new head by what moved: lib/b.dart gone, "feat: Draw b" again, which changes none of its files now, and the new commit last.',
                () {
                  final told = viewMoveIn(moves);

                  expect(
                    [
                      told.files,
                      told.filesGone,
                      [
                        for (final commit in told.commits)
                          [commit.subject, commit.files],
                      ],
                      told.commitsAt,
                    ],
                    [
                      isEmpty,
                      ['lib/b.dart'],
                      [
                        ['feat: Draw b', isEmpty],
                        ['fix: Leave b', isEmpty],
                      ],
                      [1, 2],
                    ],
                  );
                },
              );

              test(
                'then the view and the state it holds are those the app on A462 was told.',
                () {
                  expect(movedOf(moves), wholeOf(heads));
                },
              );
            },
          );

          group(
            'when picker is pushed with force to one commit over main, "feat: Draw a and b", holding both changes,',
            () {
              setUp(() async {
                final squashed = await gitIn(repository, [
                  'commit-tree',
                  'picker^{tree}',
                  '-p',
                  'main',
                  '-m',
                  'feat: Draw a and b',
                ], at: '2026-11-15T10:00:00Z');
                await gitIn(repository, [
                  'update-ref',
                  'refs/heads/picker',
                  squashed,
                ]);
                await toldBoth(squashed);
              });

              test(
                'then the app that reads the view\'s moves is told the new head by what moved: both commits gone, the new one first, and the push.',
                () {
                  final told = viewMoveIn(moves);

                  expect(
                    [
                      told.commitsGone,
                      [for (final commit in told.commits) commit.subject],
                      told.commitsAt,
                      [
                        for (final push in told.pushes ?? <ReviewPushView>[])
                          [for (final commit in push.replaced) commit.sha],
                      ],
                    ],
                    [
                      commits,
                      ['feat: Draw a and b'],
                      [0],
                      [commits],
                    ],
                  );
                },
              );

              test(
                'then the view and the state it holds are those the app on A462 was told.',
                () {
                  expect(movedOf(moves), wholeOf(heads));
                },
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "picker", checked out nowhere, one commit beyond main, "feat: Draw a", which changes line 2 of lib/a.dart, followed by an app on A462, and by an app that reads the view\'s moves through the server\'s endpoint that reads nothing for a while, as a slow phone,',
        () {
          late DecisionWorld world;
          late String repository;
          late List<ReviewEvent> heads;
          late List<ReviewEvent> moves;
          late StreamSubscription<ReviewEvent> slow;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'chore: Lay the app out',
              branch: 'main',
              at: '2026-11-15T08:00:00Z',
              files: {
                'lib/a.dart': numberedLines(3),
                'lib/b.dart': numberedLines(3),
              },
            );
            await commitChanges(
              repository,
              'feat: Draw a',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {
                'lib/a.dart': numberedLines(3, replaced: {2: 'a 2'}),
              },
            );
            await gitIn(repository, ['checkout', '-q', '--detach']);
            final coordinator = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(
              coordinator.token,
              null,
              cwd: repository,
              branch: 'picker',
            );
            final pageId = (await world.pageRowsOf(coordinator)).single.id!;
            // Its folder stands, which is told too, to who follows it by then.
            await world.reviewOnceWhole(pageId);
            heads = await world.reviewViewing(pageId, readsMoves: true);
            moves = <ReviewEvent>[];
            slow = endpoints.reviews
                .get(
                  asOwner(sessionBuilder),
                  pageId,
                  true,
                  readsMoves: true,
                  readsViewMoves: true,
                )
                .listen(moves.add);
            addTearDown(slow.cancel);
            await until(() => moves.isNotEmpty, what: 'its snapshot');
            slow.pause();
          });

          group(
            'when "feat: Draw b" changes line 2 of lib/b.dart on picker, then "fix: Draw a again" line 3 of lib/a.dart, and then it reads again,',
            () {
              setUp(() async {
                final drawB = await commitOn(
                  repository,
                  'feat: Draw b',
                  branch: 'picker',
                  at: '2026-11-15T09:30:00Z',
                  files: {
                    'lib/b.dart': numberedLines(3, replaced: {2: 'b 2'}),
                  },
                );
                await until(
                  () => toldAt(heads, drawB),
                  what: 'the app on A462 told of "feat: Draw b"',
                );
                final again = await commitOn(
                  repository,
                  'fix: Draw a again',
                  branch: 'picker',
                  at: '2026-11-15T10:00:00Z',
                  files: {
                    'lib/a.dart': numberedLines(
                      3,
                      replaced: {2: 'a 2', 3: 'a 3'},
                    ),
                  },
                );
                await until(
                  () => toldAt(heads, again),
                  what: 'the app on A462 told of "fix: Draw a again"',
                );
                slow.resume();
                await until(
                  () => toldAt(moves, again),
                  what: 'the slow phone told of "fix: Draw a again"',
                );
              });

              test(
                'then each new head it is told by what moved, applied in turn over its snapshot, gives the view the app on A462 was told at that head.',
                () {
                  final held = heldOf(moves);

                  expect(
                    [
                      for (final (at, event) in moves.indexed)
                        if (event.kind == ReviewEventKind.headMoved)
                          jsonEncode(held[at].view),
                    ],
                    [
                      for (final event in heads)
                        if (event.kind == ReviewEventKind.head)
                          jsonEncode(event.view),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a review\'s view told last, its files lib/a.dart then lib/b.dart, its commit "feat: Draw a and b", in its one folder,',
        () {
          late ReviewView told;

          ReviewFile fileAt(String path) => ReviewFile(
            path: path,
            status: ReviewFileStatus.changed,
            generated: false,
            binary: false,
            changes: [
              ReviewChange(
                id: '$path@1',
                oldStart: 2,
                oldCount: 1,
                newStart: 2,
                newCount: 1,
                lines: const [],
                commits: const ['c1'],
              ),
            ],
          );

          setUp(() {
            told = ReviewView(
              pageId: 1,
              source: ReviewSource.branch,
              branch: 'picker',
              baseBranch: 'main',
              base: 'b0',
              head: 'c1',
              folders: [
                ReviewFolderView(
                  key: '',
                  path: '/work/app',
                  name: 'app',
                  branch: 'picker',
                  baseBranch: 'main',
                  base: 'b0',
                  head: 'c1',
                ),
              ],
              files: [fileAt('lib/a.dart'), fileAt('lib/b.dart')],
              commits: [
                ReviewCommit(
                  sha: 'c1',
                  subject: 'feat: Draw a and b',
                  author: 'Test',
                  at: DateTime.utc(2026, 11, 15, 9),
                  files: ['lib/a.dart', 'lib/b.dart'],
                ),
              ],
            );
          });

          test(
            'when its next view holds lib/b.dart before lib/a.dart, then no move tells it, and its head goes whole.',
            () {
              final next = told.copyWith(
                files: [fileAt('lib/b.dart'), fileAt('lib/a.dart')],
              );

              expect(ReviewViewMoves().of(told, next), isNull);
            },
          );

          test(
            'when its next view holds no folders, then no move tells it, and its head goes whole.',
            () {
              final next = ReviewView.fromJson({
                ...told.toJson(),
                'folders': null,
              });

              expect(ReviewViewMoves().of(told, next), isNull);
            },
          );

          test(
            'when its next view lists lib/a.dart twice, as git does a file turned into a symlink, then no move tells it, and its head goes whole.',
            () {
              final next = told.copyWith(
                files: [
                  fileAt('lib/a.dart'),
                  fileAt('lib/a.dart'),
                  fileAt('lib/b.dart'),
                ],
              );

              expect(ReviewViewMoves().of(told, next), isNull);
            },
          );

          test(
            'when its next view lists lib/a.dart once, told twice before, then no move tells it, and its head goes whole.',
            () {
              final twice = told.copyWith(
                files: [
                  fileAt('lib/a.dart'),
                  fileAt('lib/a.dart'),
                  fileAt('lib/b.dart'),
                ],
              );

              expect(ReviewViewMoves().of(twice, told), isNull);
            },
          );

          test(
            'when two more heads are each told from the one before, and the last alone is held, then the first two views leave the memory.',
            () async {
              final viewMoves = ReviewViewMoves();
              final (:last, :before) = () {
                final first = told.copyWith(head: 'c2');
                final second = first.copyWith(head: 'c3');
                final third = second.copyWith(head: 'c4');
                viewMoves
                  ..of(first, second)
                  ..of(second, third);
                return (
                  last: third,
                  before: [WeakReference(first), WeakReference(second)],
                );
              }();

              await until(() {
                // Fills the memory, so what nothing holds is collected.
                List.generate(40, (_) => List.filled(200000, 0));
                return before.every((view) => view.target == null);
              }, what: 'the views before the last to be collected');

              // The last is held till here, with its move.
              expect(
                [
                  viewMoves.of(last, last)?.head,
                  for (final view in before) view.target,
                ],
                ['c4', isNull, isNull],
              );
            },
          );

          test(
            'when its next view holds a unit, its files and commit as they were, then its move holds the units alone, no file nor commit.',
            () {
              final next = told.copyWith(
                units: [
                  ReviewUnitView(
                    key: 'S1',
                    name: 'S1',
                    title: 'Draw the picker',
                    member: 'server-implementer',
                    status: UnitStatus.working,
                    round: 1,
                    unitRound: 1,
                    base: 'b0',
                    head: 'c1',
                  ),
                ],
              );
              final move = ReviewViewMoves().of(told, next)!;

              expect(
                [
                  [for (final unit in move.units!) unit.key],
                  move.files,
                  move.commits,
                  move.folders,
                ],
                [
                  ['S1'],
                  isEmpty,
                  isEmpty,
                  isNull,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
