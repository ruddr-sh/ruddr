import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show writeIn;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/traced_reviews.dart';

/// Who wrote the changes of a review's commits (S625): a file only one of
/// them changed is that commit's whole, told as its lens is asked with no
/// blame, however many files the review holds; one that several changed,
/// or that a merge put back against the review's base, is blamed, each
/// line its own commit's.
void main() {
  withServerpod(
    'A commit\'s lens by its files\' writers',
    (sessionBuilder, _) {
      /// The ids of the changes of the file at [path] in [view], in order.
      List<String> changesOf(ReviewView view, String path) => [
        for (final change
            in view.files.singleWhere((file) => file.path == path).changes)
          change.id,
      ];

      /// Opens [repository]'s review and asks at once the lenses of the
      /// commits [asked] names of its list, each by its sha: its list, each
      /// lens's changes in the order asked, and the files git blamed for
      /// them.
      Future<({ReviewView view, List<List<String>> lenses, Set<String> blamed})>
      lensesOn(
        String repository,
        List<String> Function(ReviewView view) asked,
      ) async {
        final opened = await tracedReviewOn(sessionBuilder, repository);
        final view = (await opened.world.reviewViewing(
          opened.pageId,
        )).first.view!;
        final commits = asked(view);
        final lenses = await opened.world.reviews.commitChanges(
          opened.pageId,
          commits,
        );
        return (
          view: view,
          lenses: [
            for (final commit in commits)
              lenses.singleWhere((lens) => lens.commit == commit).changes,
          ],
          blamed: blamedIn(await opened.git.calls()).toSet(),
        );
      }

      group(
        'Given the branch "brakes" of a repository whose main holds front.txt of 30 lines, rear.txt and disc.txt of twelve, '
        'and whose one commit "Fit the brakes" makes lines 4 and 24 of front.txt "fitted", removes rear.txt, moves disc.txt to rotor.txt with its line 6 "worn", and adds bell.txt,',
        () {
          late String repository;
          late String fitted;

          setUpAll(() async {
            repository = await gitRepository(name: 'brakes');
            await commitChanges(
              repository,
              'Lay out the brakes',
              branch: 'main',
              at: '2026-12-22T08:00:00Z',
              files: {
                'front.txt': numberedLines(30),
                'rear.txt': 'rear\n${numberedLines(11)}',
                'disc.txt': 'disc\n${numberedLines(11)}',
              },
            );
            fitted = await commitChanges(
              repository,
              'Fit the brakes',
              branch: 'brakes',
              at: '2026-12-22T09:00:00Z',
              moves: {'disc.txt': 'rotor.txt'},
              files: {
                'front.txt': numberedLines(
                  30,
                  replaced: {4: 'fitted', 24: 'fitted'},
                ),
                'rear.txt': null,
                'rotor.txt':
                    'disc\n${numberedLines(11, replaced: {5: 'worn'})}',
                'bell.txt': 'bell\n',
              },
            );
          });

          group('when the app asks the lens of "Fit the brakes",', () {
            late ReviewView view;
            late List<List<String>> lenses;
            late Set<String> blamed;

            setUpAll(() async {
              (:view, :lenses, :blamed) = await lensesOn(
                repository,
                (_) => [fitted],
              );
            });

            test('then it holds each of the review\'s five changes.', () {
              expect(lenses.single, [
                ...changesOf(view, 'bell.txt'),
                ...changesOf(view, 'front.txt'),
                ...changesOf(view, 'rear.txt'),
                ...changesOf(view, 'rotor.txt'),
              ]);
              expect(lenses.single, hasLength(5));
            });

            test('then git blamed no file.', () {
              expect(blamed, isEmpty);
            });
          });

          group('when the app asks the lines of front.txt,', () {
            late List<ReviewChange> changes;
            late List<String> blamed;

            setUpAll(() async {
              final opened = await tracedReviewOn(sessionBuilder, repository);
              await opened.world.reviewViewing(opened.pageId);
              changes = (await opened.world.reviews.changes(
                opened.pageId,
                'front.txt',
              ))!.changes;
              blamed = blamedIn(await opened.git.calls());
            });

            test(
              'then each line it removes or adds is "Fit the brakes"\'s, and no line around them is.',
              () {
                expect(
                  [
                    for (final change in changes)
                      for (final line in change.lines) (line.text, line.commit),
                  ],
                  [
                    for (final at in [4, 24]) ...[
                      for (var line = at - 3; line < at; line++)
                        ('line $line', null),
                      ('line $at', fitted),
                      ('fitted', fitted),
                      for (var line = at + 1; line <= at + 3; line++)
                        ('line $line', null),
                    ],
                  ],
                );
              },
            );

            test('then git blamed nothing for them.', () {
              expect(blamed, isEmpty);
            });
          });
        },
      );

      group(
        'Given the branch "brakes" of a repository whose main holds front.txt of 30 lines, rear.txt of twelve and lib/generated/sled.txt of three, '
        'and whose commits are "Fit the brakes", making line 4 of front.txt, line 6 of rear.txt and line 1 of lib/generated/sled.txt "fitted", then "Tighten the front", making line 24 of front.txt and line 3 of lib/generated/sled.txt "tight",',
        () {
          late String repository;
          late String fitted;
          late String tightened;

          setUpAll(() async {
            repository = await gitRepository(name: 'brakes');
            await commitChanges(
              repository,
              'Lay out the brakes',
              branch: 'main',
              at: '2026-12-22T08:00:00Z',
              files: {
                'front.txt': numberedLines(30),
                'rear.txt': numberedLines(12),
                'lib/generated/sled.txt': numberedLines(3),
              },
            );
            fitted = await commitChanges(
              repository,
              'Fit the brakes',
              branch: 'brakes',
              at: '2026-12-22T09:00:00Z',
              files: {
                'front.txt': numberedLines(30, replaced: {4: 'fitted'}),
                'rear.txt': numberedLines(12, replaced: {6: 'fitted'}),
                'lib/generated/sled.txt': numberedLines(
                  3,
                  replaced: {1: 'fitted'},
                ),
              },
            );
            tightened = await commitChanges(
              repository,
              'Tighten the front',
              branch: 'brakes',
              at: '2026-12-22T10:00:00Z',
              files: {
                'front.txt': numberedLines(
                  30,
                  replaced: {4: 'fitted', 24: 'tight'},
                ),
                'lib/generated/sled.txt': numberedLines(
                  3,
                  replaced: {1: 'fitted', 3: 'tight'},
                ),
              },
            );
          });

          group('when the app asks both lenses,', () {
            late ReviewView view;
            late List<List<String>> lenses;
            late Set<String> blamed;

            setUpAll(() async {
              (:view, :lenses, :blamed) = await lensesOn(
                repository,
                (_) => [
                  fitted,
                  tightened,
                ],
              );
            });

            test(
              'then "Fit the brakes" holds front.txt\'s first change, rear.txt\'s and the generated file\'s one, and "Tighten the front" front.txt\'s second and the generated file\'s.',
              () {
                expect(lenses, [
                  [
                    changesOf(view, 'front.txt').first,
                    changesOf(view, 'lib/generated/sled.txt').single,
                    ...changesOf(view, 'rear.txt'),
                  ],
                  [
                    changesOf(view, 'front.txt').last,
                    changesOf(view, 'lib/generated/sled.txt').single,
                  ],
                ]);
              },
            );

            test(
              'then git blamed front.txt alone, never the generated file, which both changed too.',
              () {
                expect(blamed, {'front.txt'});
              },
            );
          });

          test(
            'when the app asks the lines of lib/generated/sled.txt, as its fold opens, '
            'then they come as both commits\', with no blame.',
            () async {
              final opened = await tracedReviewOn(sessionBuilder, repository);
              await opened.world.reviewViewing(opened.pageId);
              final change = (await opened.world.reviews.changes(
                opened.pageId,
                'lib/generated/sled.txt',
              ))!.changes.single;

              expect(
                [
                  [for (final line in change.lines) line.text],
                  change.commits,
                  blamedIn(await opened.git.calls()),
                ],
                [
                  ['line 1', 'fitted', 'line 2', 'line 3', 'tight'],
                  [fitted, tightened],
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group(
        'Given the branch "brakes" of a repository whose main holds front.txt of 30 lines, '
        'and whose commits are "Fit the front", making its lines 4 and 24 "fitted", then "Loosen the front", putting line 24 back as it was,',
        () {
          late String repository;
          late String fitted;
          late String loosened;

          setUpAll(() async {
            repository = await gitRepository(name: 'brakes');
            await commitChanges(
              repository,
              'Lay out the brakes',
              branch: 'main',
              at: '2026-12-22T08:00:00Z',
              files: {'front.txt': numberedLines(30)},
            );
            fitted = await commitChanges(
              repository,
              'Fit the front',
              branch: 'brakes',
              at: '2026-12-22T09:00:00Z',
              files: {
                'front.txt': numberedLines(
                  30,
                  replaced: {4: 'fitted', 24: 'fitted'},
                ),
              },
            );
            loosened = await commitChanges(
              repository,
              'Loosen the front',
              branch: 'brakes',
              at: '2026-12-22T10:00:00Z',
              files: {
                'front.txt': numberedLines(30, replaced: {4: 'fitted'}),
              },
            );
          });

          test(
            'when the app asks both lenses, '
            'then "Fit the front" holds the review\'s one change, and "Loosen the front" none.',
            () async {
              final (:view, :lenses, blamed: _) = await lensesOn(
                repository,
                (_) => [
                  fitted,
                  loosened,
                ],
              );

              expect(lenses, [
                [changesOf(view, 'front.txt').single],
                <String>[],
              ]);
            },
          );
        },
      );

      group(
        'Given the branch "brakes" of a repository whose main holds front.txt of twelve lines, '
        'and whose commits are "Move the front", renaming it fork.txt, then "Fit the fork", making line 6 of fork.txt "fitted",',
        () {
          late String repository;
          late String moved;
          late String fitted;

          setUpAll(() async {
            repository = await gitRepository(name: 'brakes');
            await commitChanges(
              repository,
              'Lay out the brakes',
              branch: 'main',
              at: '2026-12-22T08:00:00Z',
              files: {'front.txt': numberedLines(12)},
            );
            moved = await commitChanges(
              repository,
              'Move the front',
              branch: 'brakes',
              at: '2026-12-22T09:00:00Z',
              moves: {'front.txt': 'fork.txt'},
            );
            fitted = await commitChanges(
              repository,
              'Fit the fork',
              branch: 'brakes',
              at: '2026-12-22T10:00:00Z',
              files: {
                'fork.txt': numberedLines(12, replaced: {6: 'fitted'}),
              },
            );
          });

          test(
            'when the app asks both lenses, '
            'then "Fit the fork" holds fork.txt\'s one change, and "Move the front", which wrote none of its lines, none.',
            () async {
              final (:view, :lenses, blamed: _) = await lensesOn(
                repository,
                (_) => [
                  moved,
                  fitted,
                ],
              );

              expect(lenses, [
                <String>[],
                [changesOf(view, 'fork.txt').single],
              ]);
            },
          );
        },
      );

      group(
        'Given the branch "brakes" of a repository whose main holds front.txt of 30 lines, whose commit "Fit the front" makes its line 4 "fitted" and adds bell.txt, '
        'and which then merges main, whose "Tighten the front" made its line 24 "tight" meanwhile, keeping its own front.txt whole,',
        () {
          late String repository;
          late String fitted;

          setUpAll(() async {
            repository = await gitRepository(name: 'brakes');
            await commitChanges(
              repository,
              'Lay out the brakes',
              branch: 'main',
              at: '2026-12-22T08:00:00Z',
              files: {'front.txt': numberedLines(30)},
            );
            fitted = await commitChanges(
              repository,
              'Fit the front',
              branch: 'brakes',
              at: '2026-12-22T09:00:00Z',
              files: {
                'front.txt': numberedLines(30, replaced: {4: 'fitted'}),
                'bell.txt': 'bell\n',
              },
            );
            await gitIn(repository, ['checkout', '-q', 'main']);
            await commitChanges(
              repository,
              'Tighten the front',
              branch: 'main',
              at: '2026-12-22T10:00:00Z',
              files: {
                'front.txt': numberedLines(30, replaced: {24: 'tight'}),
              },
            );
            await gitIn(repository, ['checkout', '-q', 'brakes']);
            await gitIn(repository, [
              'merge',
              '-q',
              '-s',
              'ours',
              '-m',
              'Merge main',
              'main',
            ], at: '2026-12-22T11:00:00Z');
          });

          group('when the app asks the lens of "Fit the front",', () {
            late ReviewView view;
            late List<List<String>> lenses;
            late Set<String> blamed;

            setUpAll(() async {
              (:view, :lenses, :blamed) = await lensesOn(
                repository,
                (_) => [fitted],
              );
            });

            test(
              'then it holds bell.txt\'s change and front.txt\'s first, and not its second, where the merge put main\'s line 24 back.',
              () {
                expect(
                  [lenses.single, changesOf(view, 'front.txt').length],
                  [
                    [
                      ...changesOf(view, 'bell.txt'),
                      changesOf(view, 'front.txt').first,
                    ],
                    2,
                  ],
                );
              },
            );

            test(
              'then git blamed front.txt alone, which main changed since the branch left it.',
              () {
                expect(blamed, {'front.txt'});
              },
            );
          });
        },
      );

      group(
        'Given the branch "brakes" of a repository whose main holds front.txt of 30 lines and rear.txt of twelve, whose commit "Fit the front" makes line 4 of front.txt "fitted", '
        'and whose folder holds line 24 of front.txt "tight", line 6 of rear.txt "tight" and a new bell.txt, not committed,',
        () {
          late String repository;
          late String fitted;

          setUpAll(() async {
            repository = await gitRepository(name: 'brakes');
            await commitChanges(
              repository,
              'Lay out the brakes',
              branch: 'main',
              at: '2026-12-22T08:00:00Z',
              files: {
                'front.txt': numberedLines(30),
                'rear.txt': numberedLines(12),
              },
            );
            fitted = await commitChanges(
              repository,
              'Fit the front',
              branch: 'brakes',
              at: '2026-12-22T09:00:00Z',
              files: {
                'front.txt': numberedLines(30, replaced: {4: 'fitted'}),
              },
            );
            await writeIn(
              repository,
              'front.txt',
              numberedLines(30, replaced: {4: 'fitted', 24: 'tight'}),
            );
            await writeIn(
              repository,
              'rear.txt',
              numberedLines(12, replaced: {6: 'tight'}),
            );
            await writeIn(repository, 'bell.txt', 'bell\n');
          });

          group(
            'when the app asks the lenses of "Fit the front" and of what isn\'t committed,',
            () {
              late ReviewView view;
              late List<List<String>> lenses;
              late Set<String> blamed;

              setUpAll(() async {
                (:view, :lenses, :blamed) = await lensesOn(
                  repository,
                  (view) => [
                    fitted,
                    view.commits.singleWhere((each) => each.uncommitted).sha,
                  ],
                );
              });

              test(
                'then "Fit the front" holds front.txt\'s first change, and what isn\'t committed bell.txt\'s, front.txt\'s second and rear.txt\'s.',
                () {
                  expect(lenses, [
                    [changesOf(view, 'front.txt').first],
                    [
                      ...changesOf(view, 'bell.txt'),
                      changesOf(view, 'front.txt').last,
                      ...changesOf(view, 'rear.txt'),
                    ],
                  ]);
                },
              );

              test(
                'then git blamed front.txt alone, which the commit and the folder both changed.',
                () {
                  expect(blamed, {'front.txt'});
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
