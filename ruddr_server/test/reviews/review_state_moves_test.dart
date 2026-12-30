import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reviews/review_state_moves.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../github/support/harbor_pulls.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/sled_reviews.dart';
import 'support/state_moves.dart';

/// A review's state told by what moved (S626): an app that reads moves is
/// told its state whole in its snapshot and at each new head, then what
/// moved since the state told before, and nothing for what moved nothing;
/// an app from before goes on with the whole state at every move (SPEC
/// §12.1). Either way, the state it holds is the same.
void main() {
  withServerpod(
    'A review\'s state told by what moved',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given the review of the branch "picker", two commits beyond main: "feat: Draw a", which changes line 2 of lib/a.dart, then "feat: Draw b", which changes line 2 of lib/b.dart, followed by an app that reads moves and by an app from before,',
        () {
          late DecisionWorld world;
          late String repository;
          late int pageId;
          late List<ReviewEvent> moves;
          late List<ReviewEvent> whole;

          /// The id of [path]'s one change in the review's snapshot.
          String changeOf(String path) => whole.first.view!.files
              .singleWhere((file) => file.path == path)
              .changes
              .single
              .id;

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
            await commitChanges(
              repository,
              'feat: Draw a',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {
                'lib/a.dart': numberedLines(3, replaced: {2: 'a 2'}),
              },
            );
            await commitChanges(
              repository,
              'feat: Draw b',
              branch: 'picker',
              at: '2026-11-15T09:30:00Z',
              files: {
                'lib/b.dart': numberedLines(3, replaced: {2: 'b 2'}),
              },
            );
            final first = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(first.chatId)).id!;
            whole = await world.reviewViewing(pageId);
            moves = await world.reviewViewing(pageId, readsMoves: true);
          });

          group('when you mark lib/a.dart\'s change,', () {
            setUp(() async {
              final (w, m) = (whole.length, moves.length);
              await world.reviews.mark(pageId, [
                changeOf('lib/a.dart'),
              ], marked: true);
              await until(
                () => whole.length > w && moves.length > m,
                what: 'both apps told of it',
              );
            });

            test(
              'then the app from before is told the whole state, lib/a.dart reviewed.',
              () {
                expect(
                  [
                    for (final event in whole.skip(1))
                      [
                        event.kind,
                        for (final row in event.state!.files)
                          (row.key, row.group, row.marked),
                      ],
                  ],
                  [
                    [
                      ReviewEventKind.state,
                      ('lib/a.dart', ReviewGroup.reviewed, 1),
                      ('lib/b.dart', ReviewGroup.toReview, 0),
                    ],
                  ],
                );
              },
            );

            test(
              'then the app that reads moves is told a move of that change marked, and of lib/a.dart\'s row alone.',
              () {
                expect(
                  [
                    for (final event in moves.skip(1))
                      [
                        event.kind,
                        event.move?.marked,
                        event.move?.unmarked,
                        [
                          for (final row in event.move?.files ?? <ReviewRow>[])
                            (row.key, row.group, row.marked),
                        ],
                        event.move?.commits,
                      ],
                  ],
                  [
                    [
                      ReviewEventKind.moved,
                      [changeOf('lib/a.dart')],
                      isEmpty,
                      [('lib/a.dart', ReviewGroup.reviewed, 1)],
                      isEmpty,
                    ],
                  ],
                );
              },
            );

            test(
              'then the state the app that reads moves holds is the one the app from before was told.',
              () {
                expect(
                  standingOf(statesHeld(moves).last),
                  standingOf(whole.last.state!),
                );
              },
            );
          });

          group('when you note line 2 of lib/b.dart at its head, "Why b?",', () {
            setUp(() async {
              final (w, m) = (whole.length, moves.length);
              await world.pages.note(
                pageId,
                version: 0,
                path: 'lib/b.dart:2-2',
                element: '',
                address: whole.first.view!.head,
                text: 'Why b?',
              );
              await until(
                () => whole.length > w && moves.length > m,
                what: 'both apps told of it',
              );
            });

            test(
              'then the app that reads moves is told a move holding where the note stands alone, no row nor mark.',
              () {
                final told = moves.last.move!;

                expect(
                  [
                    [for (final lines in told.lines!) (lines.path, lines.side)],
                    told.files,
                    told.marked,
                    told.since,
                  ],
                  [
                    [('lib/b.dart:2', ReviewSide.head)],
                    isEmpty,
                    isEmpty,
                    isNull,
                  ],
                );
              },
            );

            test(
              'then the state the app that reads moves holds is the one the app from before was told.',
              () {
                expect(
                  standingOf(statesHeld(moves).last),
                  standingOf(whole.last.state!),
                );
              },
            );
          });

          test(
            'when you mark lib/a.dart\'s change, mark it again, then mark lib/b.dart\'s, '
            'then the app that reads moves is told two moves, the first mark\'s and the last\'s, as the second moved nothing.',
            () async {
              for (final path in ['lib/a.dart', 'lib/a.dart', 'lib/b.dart']) {
                final w = whole.length;
                await world.reviews.mark(pageId, [
                  changeOf(path),
                ], marked: true);
                await until(
                  () => whole.length > w,
                  what: 'the app from before told of it',
                );
              }
              await until(
                () => moves.length > 2,
                what: 'two moves told',
              );

              expect(
                [for (final event in moves.skip(1)) event.move?.marked],
                [
                  [changeOf('lib/a.dart')],
                  [changeOf('lib/b.dart')],
                ],
              );
            },
          );

          group(
            'when "fix: Draw a again" changes line 3 of lib/a.dart on picker, then you mark lib/b.dart\'s change,',
            () {
              late String head;

              /// The new head's event of [events], as its commit's.
              ReviewEvent? headOf(List<ReviewEvent> events) => events
                  .where(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view?.head == head,
                  )
                  .lastOrNull;

              setUp(() async {
                head = await commitChanges(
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
                  () => headOf(whole) != null && headOf(moves) != null,
                  what: 'the new head told to both apps',
                );
                final (w, m) = (whole.length, moves.length);
                await world.reviews.mark(pageId, [
                  changeOf('lib/b.dart'),
                ], marked: true);
                await until(
                  () => whole.length > w && moves.length > m,
                  what: 'both apps told of it',
                );
              });

              test(
                'then the app that reads moves is told the new head whole, its view and its state, as the app from before is.',
                () {
                  expect(headOf(moves)!.toJson(), headOf(whole)!.toJson());
                },
              );

              test(
                'then the state the app that reads moves holds after the mark is the one the app from before was told.',
                () {
                  expect(
                    [moves.last.kind, standingOf(statesHeld(moves).last)],
                    [ReviewEventKind.moved, standingOf(whole.last.state!)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "picker", one commit beyond main, "feat: Draw a and b", which changes line 2 of lib/a.dart and lib/b.dart, followed by an app from before, and by an app that reads moves through the server\'s endpoint that reads nothing for a while, as a slow phone,',
        () {
          late DecisionWorld world;
          late int pageId;
          late List<ReviewEvent> whole;
          late List<ReviewEvent> moves;
          late StreamSubscription<ReviewEvent> slow;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            final repository = await gitRepository(name: 'app');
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
              'feat: Draw a and b',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {
                'lib/a.dart': numberedLines(3, replaced: {2: 'a 2'}),
                'lib/b.dart': numberedLines(3, replaced: {2: 'b 2'}),
              },
            );
            final first = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(first.chatId)).id!;
            whole = await world.reviewViewing(pageId);
            moves = <ReviewEvent>[];
            slow = endpoints.reviews
                .get(asOwner(sessionBuilder), pageId, true, readsMoves: true)
                .listen(moves.add);
            addTearDown(slow.cancel);
            await until(() => moves.isNotEmpty, what: 'its snapshot');
            slow.pause();
          });

          group(
            'when you mark lib/a.dart\'s change, note line 2 of lib/b.dart, and mark lib/b.dart\'s change, and then it reads again,',
            () {
              setUp(() async {
                final view = whole.first.view!;
                String changeOf(String path) => view.files
                    .singleWhere((file) => file.path == path)
                    .changes
                    .single
                    .id;
                var w = whole.length;
                await world.reviews.mark(pageId, [
                  changeOf('lib/a.dart'),
                ], marked: true);
                await until(
                  () => whole.length > w,
                  what: 'the app from before told of it',
                );
                w = whole.length;
                await world.pages.note(
                  pageId,
                  version: 0,
                  path: 'lib/b.dart:2-2',
                  element: '',
                  address: view.head,
                  text: 'Why b?',
                );
                await until(
                  () => whole.length > w,
                  what: 'the app from before told of it',
                );
                w = whole.length;
                await world.reviews.mark(pageId, [
                  changeOf('lib/b.dart'),
                ], marked: true);
                await until(
                  () => whole.length > w,
                  what: 'the app from before told of it',
                );
                slow.resume();
                await until(
                  () => moves.length == whole.length,
                  what: 'as many events as the app from before',
                );
              });

              test(
                'then each move it is told, applied in turn over its snapshot, gives the whole state the app from before was told at that moment.',
                () {
                  expect(
                    [
                      [for (final event in moves) event.kind],
                      [
                        for (final state in statesHeld(moves))
                          standingOf(state),
                      ],
                    ],
                    [
                      [
                        ReviewEventKind.snapshot,
                        for (final _ in whole.skip(1)) ReviewEventKind.moved,
                      ],
                      [for (final event in whole) standingOf(event.state!)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "runs", one commit beyond main, "test: Run longer", which changes lib/a.dart from a to b, and test/run_test.dart in its long run\'s test and in each of the short run\'s two tests, followed by an app that reads moves and by an app from before,',
        () {
          const runsBefore = '''
import 'package:test/test.dart';

void main() {
  test('Given a long run, when it ends, then it is kept.', () {
    final run = <int>[];
    run.add(1);
    run.add(2);
    run.add(3);
    run.add(4);
    run.add(5);
    run.add(6);
    run.add(7);
    run.add(8);
    expect(run, hasLength(8));
  });

  group('Given a short run,', () {
    test('when it ends, then it is kept.', () {
      expect(<int>[1], hasLength(1));
    });

    test('when it stops, then nothing is kept.', () {
      expect(<int>[], isEmpty);
    });
  });
}
''';
          const runsAfter = '''
import 'package:test/test.dart';

void main() {
  test('Given a long run, when it ends, then it is kept.', () {
    final run = <int>[];
    run.add(1);
    run.add(2);
    run.add(3);
    run.add(40);
    run.add(5);
    run.add(6);
    run.add(7);
    run.add(8);
    expect(run, hasLength(8));
  });

  group('Given a short run,', () {
    test('when it ends, then it is kept.', () {
      expect(<int>[2], hasLength(1));
    });

    test('when it stops, then nothing is kept.', () {
      expect(<int>[], hasLength(0));
    });
  });
}
''';
          late DecisionWorld world;
          late String repository;
          late int pageId;
          late List<ReviewEvent> whole;
          late List<ReviewEvent> moves;

          /// The ids of [path]'s changes in the review's snapshot, in order.
          List<String> changesOf(String path) => [
            for (final change
                in whole.first.view!.files
                    .singleWhere((file) => file.path == path)
                    .changes)
              change.id,
          ];

          /// The state the app from before was told last.
          ReviewState wholeState() =>
              whole.lastWhere((event) => event.state != null).state!;

          /// Waits until the state each app holds [shows] what an action
          /// did.
          Future<void> toldBoth(bool Function(ReviewState state) shows) =>
              until(
                () => shows(wholeState()) && shows(statesHeld(moves).last),
                what: 'both apps told of it',
              );

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final review = await branchReview(
              world,
              branch: 'runs',
              message: 'test: Run longer',
              base: {'lib/a.dart': 'a\n', 'test/run_test.dart': runsBefore},
              head: {'lib/a.dart': 'b\n', 'test/run_test.dart': runsAfter},
            );
            (:pageId, :repository) = review;
            whole = await world.reviewViewing(pageId);
            moves = await world.reviewViewing(pageId, readsMoves: true);
          });

          group('when you mark lib/a.dart\'s change, then take its mark back,', () {
            setUp(() async {
              final id = changesOf('lib/a.dart').single;
              await world.reviews.mark(pageId, [id], marked: true);
              await toldBoth((state) => state.marked.contains(id));
              await world.reviews.mark(pageId, [id], marked: false);
              await toldBoth((state) => !state.marked.contains(id));
            });

            test(
              'then the app that reads moves is told a last move of that change unmarked, and of lib/a.dart\'s row alone, to review again.',
              () {
                final told = moves.last.move!;

                expect(
                  [
                    told.marked,
                    told.unmarked,
                    [
                      for (final row in told.files)
                        (row.key, row.group, row.marked),
                    ],
                  ],
                  [
                    isEmpty,
                    changesOf('lib/a.dart'),
                    [('lib/a.dart', ReviewGroup.toReview, 0)],
                  ],
                );
              },
            );

            test(
              'then the state the app that reads moves holds is the one the app from before was told.',
              () {
                expect(
                  standingOf(statesHeld(moves).last),
                  standingOf(wholeState()),
                );
              },
            );
          });

          group(
            'when you mark the short run\'s test "when it ends, then it is kept.", then mark whole the change across the short run\'s two tests,',
            () {
              late List<String> part;
              late String across;
              late int before;

              setUp(() async {
                final file = (await world.reviews.tests(pageId)).files.single;
                final call = file.calls.singleWhere(
                  (call) => call.title == 'when it ends, then it is kept.',
                );
                part = call.parts;
                across = changesOf('test/run_test.dart').last;
                before = moves.length;
                await world.reviews.markTests(
                  pageId,
                  'test/run_test.dart',
                  [call.key],
                  marked: true,
                );
                await toldBoth(
                  (state) => state.parts?.contains(part.single) ?? false,
                );
                await world.reviews.mark(pageId, [across], marked: true);
                await toldBoth((state) => state.marked.contains(across));
              });

              test(
                'then the app that reads moves is told a move of that test\'s part, then one of the change marked and its part gone.',
                () {
                  expect(
                    [
                      for (final event in moves.skip(before))
                        [
                          event.move?.parts,
                          event.move?.partsGone,
                          event.move?.marked,
                        ],
                    ],
                    [
                      [part, isEmpty, isEmpty],
                      [
                        isEmpty,
                        part,
                        [across],
                      ],
                    ],
                  );
                },
              );

              test(
                'then the state the app that reads moves holds is the one the app from before was told.',
                () {
                  expect(
                    standingOf(statesHeld(moves).last),
                    standingOf(wholeState()),
                  );
                },
              );
            },
          );

          group('when the lens of "test: Run longer" is read,', () {
            late String sha;

            setUp(() async {
              sha = whole.first.view!.commits.single.sha;
              await world.reviews.commitChanges(pageId, [sha]);
              await toldBoth((state) => state.commits.single.changes != null);
            });

            test(
              'then the app that reads moves is told a move of that commit\'s row alone, its three changes counted.',
              () {
                final told = moves.last.move!;

                expect(
                  [
                    [
                      for (final row in told.commits)
                        (row.key, row.changes, row.marked),
                    ],
                    told.files,
                  ],
                  [
                    [(sha, 3, 0)],
                    isEmpty,
                  ],
                );
              },
            );

            test(
              'then the state the app that reads moves holds is the one the app from before was told.',
              () {
                expect(
                  standingOf(statesHeld(moves).last),
                  standingOf(wholeState()),
                );
              },
            );
          });

          group(
            'when you take the review\'s Seen, "fix: Again" changes lib/a.dart from b to c on runs, and you take its Seen again,',
            () {
              late String head;

              setUp(() async {
                final first = whole.first.view!.head;
                await world.reviews.seen(pageId);
                await toldBoth((state) => state.seenHead == first);
                head = await commitChanges(
                  repository,
                  'fix: Again',
                  branch: 'runs',
                  at: '2026-11-15T10:00:00Z',
                  files: {'lib/a.dart': 'c\n'},
                );
                await toldBoth(
                  (state) => state.head == head && state.since.isNotEmpty,
                );
                await world.reviews.seen(pageId);
                await toldBoth((state) => state.seenHead == head);
              });

              test(
                'then the app that reads moves is told a last move of Seen at the new head, its flag there, and nothing since it any more, as an empty list.',
                () {
                  final told = moves.last.move!;

                  expect(
                    [
                      told.seenHead,
                      [for (final seen in told.seen!) seen.head],
                      told.since,
                    ],
                    [
                      head,
                      [head],
                      <String>[],
                    ],
                  );
                },
              );

              test(
                'then the state the app that reads moves holds is the one the app from before was told.',
                () {
                  expect(
                    standingOf(statesHeld(moves).last),
                    standingOf(wholeState()),
                  );
                },
              );
            },
          );

          group('when you choose the comment box,', () {
            setUp(() async {
              await world.reviews.setBox(pageId, ReviewBox.comment);
              await toldBoth((state) => state.box == ReviewBox.comment);
            });

            test(
              'then the app that reads moves is told a move of the box, no row nor mark.',
              () {
                final told = moves.last.move!;

                expect(
                  [told.box, told.files, told.commits, told.marked],
                  [ReviewBox.comment, isEmpty, isEmpty, isEmpty],
                );
              },
            );

            test(
              'then the state the app that reads moves holds is the one the app from before was told.',
              () {
                expect(
                  standingOf(statesHeld(moves).last),
                  standingOf(wholeState()),
                );
              },
            );
          });
        },
      );

      group(
        'Given the review of harbor\'s PR #11 "Moor the ferry", opened from its row, followed by an app that reads moves and by an app from before,',
        () {
          late HarborPulls harbor;
          late int pageId;
          late List<ReviewEvent> whole;
          late List<ReviewEvent> moves;

          /// The state the app from before was told last.
          ReviewState wholeState() =>
              whole.lastWhere((event) => event.state != null).state!;

          setUp(() async {
            harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferry',
                author: 'tove',
                association: 'CONTRIBUTOR',
                at: DateTime.utc(2026, 12, 9, 9),
                writes: const {'lib/dock.dart': 'moor\n'},
              ),
            ], updated: DateTime.utc(2026, 12, 10, 8));
            pageId = (await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            )).id!;
            whole = await harbor.world.reviewViewing(pageId);
            moves = await harbor.world.reviewViewing(pageId, readsMoves: true);
          });

          group(
            'when you write "Look at the moorings" in its box for an agent,',
            () {
              setUp(() async {
                await harbor.world.reviews.setAsk(
                  pageId,
                  'Look at the moorings',
                );
                await until(
                  () =>
                      wholeState().ask == 'Look at the moorings' &&
                      statesHeld(moves).last.ask == 'Look at the moorings',
                  what: 'both apps told of the ask',
                );
              });

              test(
                'then the app that reads moves is told a move of the ask, no row nor mark.',
                () {
                  final told = moves.last.move!;

                  expect(
                    [told.ask, told.files, told.commits, told.marked],
                    ['Look at the moorings', isEmpty, isEmpty, isEmpty],
                  );
                },
              );

              test(
                'then the state the app that reads moves holds is the one the app from before was told.',
                () {
                  expect(
                    standingOf(statesHeld(moves).last),
                    standingOf(wholeState()),
                  );
                },
              );
            },
          );

          group(
            'when you\'ve seen GitHub\'s comments on it up to 09:30,',
            () {
              final upTo = DateTime.utc(2026, 12, 10, 9, 30);

              setUp(() async {
                await harbor.world.reviews.seenGitHub(pageId, upTo);
                await until(
                  () =>
                      wholeState().gitHubSeenAt == upTo &&
                      statesHeld(moves).last.gitHubSeenAt == upTo,
                  what: 'both apps told of what you saw',
                );
              });

              test(
                'then the app that reads moves is told a move of that time, no row nor mark.',
                () {
                  final told = moves.last.move!;

                  expect(
                    [told.gitHubSeenAt, told.files, told.commits, told.marked],
                    [upTo, isEmpty, isEmpty, isEmpty],
                  );
                },
              );

              test(
                'then the state the app that reads moves holds is the one the app from before was told.',
                () {
                  expect(
                    standingOf(statesHeld(moves).last),
                    standingOf(wholeState()),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a review\'s state told last, its files lib/a.dart and lib/b.dart,',
        () {
          late ReviewState told;

          setUp(() {
            told = ReviewState(
              pageId: 1,
              head: 'b1',
              marked: [],
              since: [],
              files: [
                ReviewRow(
                  key: 'lib/a.dart',
                  group: ReviewGroup.toReview,
                  changes: 1,
                  marked: 0,
                ),
                ReviewRow(
                  key: 'lib/b.dart',
                  group: ReviewGroup.toReview,
                  changes: 1,
                  marked: 0,
                ),
              ],
              commits: [],
              changed: [],
            );
          });

          test(
            'when the next state\'s files are lib/a.dart and lib/c.dart, '
            'then no move tells it, and the state goes whole.',
            () {
              final next = told.copyWith(
                files: [
                  told.files.first,
                  ReviewRow(
                    key: 'lib/c.dart',
                    group: ReviewGroup.toReview,
                    changes: 1,
                    marked: 0,
                  ),
                ],
              );

              expect(stateMoveOf(told, next), isNull);
            },
          );

          test(
            'when the next state\'s files are lib/b.dart and lib/a.dart, '
            'then no move tells it, and the state goes whole.',
            () {
              final next = told.copyWith(files: told.files.reversed.toList());

              expect(stateMoveOf(told, next), isNull);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
