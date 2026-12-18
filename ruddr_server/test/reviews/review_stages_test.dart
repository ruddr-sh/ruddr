import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/process_end.dart' show endProcessWithin;
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/staged_reads.dart';

/// A review opens in stages, on Files' path (S224; review.md, Code first):
/// its list first, every file with its counts and each change's id, none
/// of their lines and no file blamed; each file's lines and commits read
/// for that file alone as it's asked; a commit's lens read from its files
/// alone as its row shows; and the commits it last read reviewed whole
/// standing in Reviewed from the list's first moment.
void main() {
  withServerpod('A review in stages', (sessionBuilder, endpoints) {
    group(
      'Given the branch "stage" of a repository whose main holds lib/a.txt and lib/b.txt of five lines, docs/d01.txt to docs/d12.txt of three lines each and lib/generated/sled.txt of two, '
      'and whose branch commits "feat: Add the brakes", making line 2 of lib/a.txt "brake 1", the first line of each docs file "page" and adding lib/c.txt, '
      'then "fix: Mend the brakes", making line 4 of lib/a.txt "brake 2" and removing line 3 of lib/b.txt, '
      'then "chore: Regenerate the sled", making the first line of lib/generated/sled.txt "made",',
      () {
        final docs = [
          for (var at = 1; at <= 12; at++)
            'docs/d${at.toString().padLeft(2, '0')}.txt',
        ];
        late String repository;
        late String added;
        late String mended;
        late String regenerated;

        setUpAll(() async {
          repository = await gitRepository(name: 'stage');
          await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {
              'lib/a.txt': numberedLines(5),
              'lib/b.txt': numberedLines(5),
              for (final doc in docs) doc: numberedLines(3),
              'lib/generated/sled.txt': numberedLines(2),
            },
          );
          added = await commitChanges(
            repository,
            'feat: Add the brakes',
            branch: 'stage',
            at: '2026-11-27T09:00:00Z',
            files: {
              'lib/a.txt': numberedLines(5, replaced: {2: 'brake 1'}),
              for (final doc in docs)
                doc: numberedLines(3, replaced: {1: 'page'}),
              'lib/c.txt': 'one\ntwo\n',
            },
          );
          mended = await commitChanges(
            repository,
            'fix: Mend the brakes',
            branch: 'stage',
            at: '2026-11-27T10:00:00Z',
            files: {
              'lib/a.txt': numberedLines(
                5,
                replaced: {2: 'brake 1', 4: 'brake 2'},
              ),
              'lib/b.txt': 'line 1\nline 2\nline 4\nline 5\n',
            },
          );
          regenerated = await commitChanges(
            repository,
            'chore: Regenerate the sled',
            branch: 'stage',
            at: '2026-11-27T11:00:00Z',
            files: {
              'lib/generated/sled.txt': numberedLines(2, replaced: {1: 'made'}),
            },
          );
        });

        group('when the app opens its review,', () {
          late ReviewView view;
          late ReviewState state;
          late List<String> blamed;

          setUpAll(() async {
            final opened = await _reviewOn(sessionBuilder, repository);
            final snapshot = (await opened.world.reviewViewing(
              opened.pageId,
            )).first;
            view = snapshot.view!;
            state = snapshot.state!;
            blamed = _blamedIn(await opened.git.calls());
          });

          test(
            'then it lists its 16 files, each change with the lines it removes and adds, and none of its lines or commits.',
            () {
              expect(
                [
                  for (final file in view.files)
                    [
                      file.path,
                      [
                        for (final change in file.changes)
                          (
                            change.removed,
                            change.added,
                            change.lines.length,
                            change.commits.length,
                          ),
                      ],
                    ],
                ],
                [
                  for (final doc in docs)
                    [
                      doc,
                      [(1, 1, 0, 0)],
                    ],
                  [
                    'lib/a.txt',
                    [(2, 2, 0, 0)],
                  ],
                  [
                    'lib/b.txt',
                    [(1, 0, 0, 0)],
                  ],
                  [
                    'lib/c.txt',
                    [(0, 2, 0, 0)],
                  ],
                  [
                    'lib/generated/sled.txt',
                    [(1, 1, 0, 0)],
                  ],
                ],
              );
            },
          );

          test('then each of its changes has an id of its own.', () {
            final ids = [
              for (final file in view.files)
                for (final change in file.changes) change.id,
            ];
            expect(ids.toSet(), hasLength(16));
          });

          test(
            'then each commit lists the files it changed, its lens not read.',
            () {
              expect(
                [
                  for (final commit in view.commits)
                    [commit.subject, commit.files, commit.changes],
                ],
                [
                  [
                    'feat: Add the brakes',
                    [...docs, 'lib/a.txt', 'lib/c.txt'],
                    null,
                  ],
                  [
                    'fix: Mend the brakes',
                    ['lib/a.txt', 'lib/b.txt'],
                    null,
                  ],
                  [
                    'chore: Regenerate the sled',
                    ['lib/generated/sled.txt'],
                    null,
                  ],
                ],
              );
            },
          );

          test(
            'then its commits\' rows come uncounted, "chore: Regenerate the sled"\'s in Generated and the others in To review.',
            () {
              expect(
                [
                  for (final row in state.commits)
                    (row.key, row.group, row.changes, row.marked),
                ],
                [
                  (added, ReviewGroup.toReview, null, null),
                  (mended, ReviewGroup.toReview, null, null),
                  (regenerated, ReviewGroup.generated, null, null),
                ],
              );
            },
          );

          test('then git blamed no file.', () {
            expect(blamed, isEmpty);
          });
        });

        group(
          'when the app asks the changes of lib/a.txt, lib/b.txt, lib/c.txt and lib/generated/sled.txt,',
          () {
            late ReviewView view;
            late Map<String, ReviewChanges?> read;
            late List<String> blamed;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              view = (await opened.world.reviewViewing(
                opened.pageId,
              )).first.view!;
              read = {
                for (final path in [
                  'lib/a.txt',
                  'lib/b.txt',
                  'lib/c.txt',
                  'lib/generated/sled.txt',
                ])
                  path: await opened.world.reviews.changes(
                    opened.pageId,
                    path,
                  ),
              };
              blamed = _blamedIn(await opened.git.calls());
            });

            test(
              'then lib/a.txt\'s change comes with its lines, each line it removes or adds with the commit that removed or wrote it.',
              () {
                expect(_linesOf(read['lib/a.txt']!.changes.single), [
                  (ReviewLineKind.context, 1, 1, 'line 1', null),
                  (ReviewLineKind.removed, 2, null, 'line 2', added),
                  (ReviewLineKind.added, null, 2, 'brake 1', added),
                  (ReviewLineKind.context, 3, 3, 'line 3', null),
                  (ReviewLineKind.removed, 4, null, 'line 4', mended),
                  (ReviewLineKind.added, null, 4, 'brake 2', mended),
                  (ReviewLineKind.context, 5, 5, 'line 5', null),
                ]);
              },
            );

            test(
              'then lib/a.txt\'s change is written by "feat: Add the brakes" and "fix: Mend the brakes".',
              () {
                expect(read['lib/a.txt']!.changes.single.commits, [
                  added,
                  mended,
                ]);
              },
            );

            test(
              'then lib/b.txt\'s change comes with its line 3 removed by "fix: Mend the brakes".',
              () {
                expect(_linesOf(read['lib/b.txt']!.changes.single), [
                  (ReviewLineKind.context, 1, 1, 'line 1', null),
                  (ReviewLineKind.context, 2, 2, 'line 2', null),
                  (ReviewLineKind.removed, 3, null, 'line 3', mended),
                  (ReviewLineKind.context, 4, 3, 'line 4', null),
                  (ReviewLineKind.context, 5, 4, 'line 5', null),
                ]);
              },
            );

            test(
              'then lib/c.txt\'s change comes with its two lines written by "feat: Add the brakes".',
              () {
                expect(_linesOf(read['lib/c.txt']!.changes.single), [
                  (ReviewLineKind.added, null, 1, 'one', added),
                  (ReviewLineKind.added, null, 2, 'two', added),
                ]);
              },
            );

            test(
              'then lib/generated/sled.txt\'s change comes with its lines, none with a commit, and changed by "chore: Regenerate the sled".',
              () {
                final change = read['lib/generated/sled.txt']!.changes.single;
                expect(
                  [_linesOf(change), change.commits],
                  [
                    [
                      (ReviewLineKind.removed, 1, null, 'line 1', null),
                      (ReviewLineKind.added, null, 1, 'made', null),
                      (ReviewLineKind.context, 2, 2, 'line 2', null),
                    ],
                    [regenerated],
                  ],
                );
              },
            );

            test(
              'then each file\'s changes keep the ids, the counts and the ends the list gave them.',
              () {
                expect(
                  [
                    for (final MapEntry(key: path, value: changes)
                        in read.entries)
                      [
                        path,
                        changes!.base,
                        changes.head,
                        [
                          for (final change in changes.changes)
                            (change.id, change.removed, change.added),
                        ],
                      ],
                  ],
                  [
                    for (final path in read.keys)
                      [
                        path,
                        view.base,
                        view.head,
                        [
                          for (final change
                              in view.files
                                  .singleWhere((file) => file.path == path)
                                  .changes)
                            (change.id, change.removed, change.added),
                        ],
                      ],
                  ],
                );
              },
            );

            test(
              'then git blamed lib/a.txt, lib/b.txt and lib/c.txt alone, never the generated file.',
              () {
                expect(blamed.toSet(), {'lib/a.txt', 'lib/b.txt', 'lib/c.txt'});
              },
            );
          },
        );

        group(
          'when the app asks lib/a.txt\'s commits while git\'s blame of it is held, '
          'then its lines bare, Whole file\'s texts of it, and its lines as an app built before S517 asks them, '
          'then lets the blame go and asks the lens of "fix: Mend the brakes",',
          () {
            late ReviewFile file;
            late String bChange;
            late ReviewChanges? bare;
            late List<ReviewText> texts;
            late bool commitsCameFirst;
            late bool oldCameFirst;
            late List<String> blamedWhileHeld;
            late ReviewChangeCommits? commits;
            late ReviewChanges? old;
            late List<ReviewCommitChanges> lens;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              RuddrServices.decisions = opened.world.decisions;
              addTearDown(() => RuddrServices.decisions = null);
              final view = (await opened.world.reviewViewing(
                opened.pageId,
              )).first.view!;
              file = view.files.singleWhere((file) => file.path == 'lib/a.txt');
              bChange = view.files
                  .singleWhere((file) => file.path == 'lib/b.txt')
                  .changes
                  .single
                  .id;
              final before = (await opened.git.calls()).length;
              await opened.git.holdAnswer('lib/a.txt', command: 'blame');
              var commitsCame = false;
              final asked = endpoints.reviews
                  .changeCommits(
                    asOwner(sessionBuilder),
                    opened.pageId,
                    'lib/a.txt',
                  )
                  .whenComplete(() => commitsCame = true);
              await until(
                () => opened.git.held,
                what: 'git\'s blame of lib/a.txt held',
              );
              var oldCame = false;
              final askedOld = endpoints.reviews
                  .changes(asOwner(sessionBuilder), opened.pageId, 'lib/a.txt')
                  .whenComplete(() => oldCame = true);
              bare = await endpoints.reviews.changes(
                asOwner(sessionBuilder),
                opened.pageId,
                'lib/a.txt',
                bare: true,
              );
              texts = await endpoints.reviews.texts(
                asOwner(sessionBuilder),
                opened.pageId,
                [file.oldBlob!, file.newBlob!],
              );
              (commitsCameFirst, oldCameFirst) = (commitsCame, oldCame);
              blamedWhileHeld = _blamedIn(
                (await opened.git.calls()).skip(before),
              );
              await opened.git.release();
              commits = await asked;
              old = await askedOld;
              lens = await endpoints.reviews.commitChanges(
                asOwner(sessionBuilder),
                opened.pageId,
                [mended],
              );
            });

            test(
              'then lib/a.txt\'s lines come bare while the blame waits, none with a commit (review-open/p1 A).',
              () {
                expect(
                  [
                    commitsCameFirst,
                    _linesOf(bare!.changes.single),
                    bare!.changes.single.commits,
                  ],
                  [
                    false,
                    [
                      (ReviewLineKind.context, 1, 1, 'line 1', null),
                      (ReviewLineKind.removed, 2, null, 'line 2', null),
                      (ReviewLineKind.added, null, 2, 'brake 1', null),
                      (ReviewLineKind.context, 3, 3, 'line 3', null),
                      (ReviewLineKind.removed, 4, null, 'line 4', null),
                      (ReviewLineKind.added, null, 4, 'brake 2', null),
                      (ReviewLineKind.context, 5, 5, 'line 5', null),
                    ],
                    isEmpty,
                  ],
                );
              },
            );

            test(
              'then Whole file\'s texts of lib/a.txt come while the blame waits, at the base and at the head.',
              () {
                expect(
                  [
                    commitsCameFirst,
                    [for (final text in texts) (text.blob, text.text)],
                  ],
                  [
                    false,
                    [
                      (file.oldBlob, numberedLines(5)),
                      (
                        file.newBlob,
                        numberedLines(
                          5,
                          replaced: {2: 'brake 1', 4: 'brake 2'},
                        ),
                      ),
                    ],
                  ],
                );
              },
            );

            test(
              'then git blamed nothing beside the blame held while it waited.',
              () {
                expect(blamedWhileHeld, ['lib/a.txt']);
              },
            );

            test(
              'then, once the blame goes, the commits of each of lib/a.txt\'s change\'s lines come, line for line with its bare lines.',
              () {
                expect(
                  [
                    commits!.base,
                    commits!.head,
                    [
                      for (final change in commits!.changes)
                        [change.id, change.lines],
                    ],
                  ],
                  [
                    bare!.base,
                    bare!.head,
                    [
                      [
                        file.changes.single.id,
                        [null, added, added, null, mended, mended, null],
                      ],
                    ],
                  ],
                );
              },
            );

            test(
              'then the lines asked as an app built before S517 asks them wait for the blame, then come with their commits.',
              () {
                expect(
                  [oldCameFirst, _linesOf(old!.changes.single)],
                  [
                    false,
                    [
                      (ReviewLineKind.context, 1, 1, 'line 1', null),
                      (ReviewLineKind.removed, 2, null, 'line 2', added),
                      (ReviewLineKind.added, null, 2, 'brake 1', added),
                      (ReviewLineKind.context, 3, 3, 'line 3', null),
                      (ReviewLineKind.removed, 4, null, 'line 4', mended),
                      (ReviewLineKind.added, null, 4, 'brake 2', mended),
                      (ReviewLineKind.context, 5, 5, 'line 5', null),
                    ],
                  ],
                );
              },
            );

            test(
              'then the lens of "fix: Mend the brakes" holds lib/a.txt\'s change and lib/b.txt\'s.',
              () {
                expect(
                  [
                    for (final each in lens) [each.commit, each.changes],
                  ],
                  [
                    [
                      mended,
                      [file.changes.single.id, bChange],
                    ],
                  ],
                );
              },
            );
          },
        );

        group(
          'when git can\'t blame lib/a.txt, and the app reads its lines bare, then asks their commits,',
          () {
            late ReviewChanges? bare;
            late ReviewChangeCommits? commits;
            late AgentException? refused;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              RuddrServices.decisions = opened.world.decisions;
              addTearDown(() => RuddrServices.decisions = null);
              await opened.world.reviewViewing(opened.pageId);
              await opened.git.fail('lib/a.txt');
              bare = await endpoints.reviews.changes(
                asOwner(sessionBuilder),
                opened.pageId,
                'lib/a.txt',
                bare: true,
              );
              commits = null;
              refused = null;
              try {
                commits = await endpoints.reviews.changeCommits(
                  asOwner(sessionBuilder),
                  opened.pageId,
                  'lib/a.txt',
                );
              } on AgentException catch (error) {
                refused = error;
              }
            });

            test(
              'then its seven lines come, and their commits are refused as invalid, as no one can tell who wrote them (S517).',
              () {
                expect(
                  [
                    bare!.changes.single.lines.length,
                    commits,
                    refused?.kind,
                    refused?.message,
                  ],
                  [
                    7,
                    null,
                    AgentErrorKind.invalid,
                    'git can\'t blame lib/a.txt',
                  ],
                );
              },
            );
          },
        );

        group(
          'when the app reads lib/generated/sled.txt\'s lines bare, as its fold opens,',
          () {
            late ReviewChanges? bare;
            late List<String> blamed;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              RuddrServices.decisions = opened.world.decisions;
              addTearDown(() => RuddrServices.decisions = null);
              await opened.world.reviewViewing(opened.pageId);
              final before = (await opened.git.calls()).length;
              bare = await endpoints.reviews.changes(
                asOwner(sessionBuilder),
                opened.pageId,
                'lib/generated/sled.txt',
                bare: true,
              );
              blamed = _blamedIn((await opened.git.calls()).skip(before));
            });

            test(
              'then its change comes with its lines and "chore: Regenerate the sled", which changed it, and git blamed nothing for it.',
              () {
                final change = bare!.changes.single;
                expect(
                  [_linesOf(change), change.commits, blamed],
                  [
                    [
                      (ReviewLineKind.removed, 1, null, 'line 1', null),
                      (ReviewLineKind.added, null, 1, 'made', null),
                      (ReviewLineKind.context, 2, 2, 'line 2', null),
                    ],
                    [regenerated],
                    isEmpty,
                  ],
                );
              },
            );
          },
        );

        group(
          'when you mark lib/a.txt\'s change before any file\'s lines are read,',
          () {
            late String change;
            late ReviewState state;
            late List<String> blamed;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              final events = await opened.world.reviewViewing(opened.pageId);
              change = events.first.view!.files
                  .singleWhere((file) => file.path == 'lib/a.txt')
                  .changes
                  .single
                  .id;
              await opened.world.reviews.mark(
                opened.pageId,
                [change],
                marked: true,
              );
              await until(
                () => events.any(
                  (event) => event.state?.marked.contains(change) ?? false,
                ),
              );
              state = events.lastWhere((event) => event.state != null).state!;
              blamed = _blamedIn(await opened.git.calls());
            });

            test(
              'then every device is told the change marked, its file\'s row reviewed.',
              () {
                expect(
                  [
                    state.marked,
                    [
                      for (final row in state.files)
                        if (row.key == 'lib/a.txt')
                          (row.group, row.changes, row.marked),
                    ],
                  ],
                  [
                    [change],
                    [(ReviewGroup.reviewed, 1, 1)],
                  ],
                );
              },
            );

            test('then git blamed no file.', () {
              expect(blamed, isEmpty);
            });
          },
        );

        group(
          'when the app asks the lens of "fix: Mend the brakes" as its row shows,',
          () {
            late ReviewView view;
            late List<ReviewCommitChanges> lenses;
            late ReviewState state;
            late List<String> blamed;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              final events = await opened.world.reviewViewing(opened.pageId);
              view = events.first.view!;
              lenses = await opened.world.reviews.commitChanges(
                opened.pageId,
                [mended],
              );
              await until(
                () => events
                    .skip(1)
                    .any(
                      (event) =>
                          event.state?.commits.any(
                            (row) => row.key == mended && row.changes != null,
                          ) ??
                          false,
                    ),
              );
              state = events.lastWhere((event) => event.state != null).state!;
              blamed = _blamedIn(await opened.git.calls());
            });

            test(
              'then it gets the ids of lib/a.txt\'s and lib/b.txt\'s changes, at the ends the list was read at.',
              () {
                String idOf(String path) => view.files
                    .singleWhere((file) => file.path == path)
                    .changes
                    .single
                    .id;
                expect(
                  [
                    for (final lens in lenses)
                      [lens.commit, lens.base, lens.head, lens.changes],
                  ],
                  [
                    [
                      mended,
                      view.base,
                      view.head,
                      [idOf('lib/a.txt'), idOf('lib/b.txt')],
                    ],
                  ],
                );
              },
            );

            test(
              'then every device is told its row counted, its two changes left to review, and the other rows uncounted.',
              () {
                expect(
                  [
                    for (final row in state.commits)
                      (row.key, row.group, row.changes, row.marked),
                  ],
                  [
                    (added, ReviewGroup.toReview, null, null),
                    (mended, ReviewGroup.toReview, 2, 0),
                    (regenerated, ReviewGroup.generated, null, null),
                  ],
                );
              },
            );

            test(
              'then git blamed lib/a.txt and lib/b.txt alone, none of the files "feat: Add the brakes" alone changed.',
              () {
                expect(blamed.toSet(), {'lib/a.txt', 'lib/b.txt'});
              },
            );
          },
        );

        group(
          'when you mark "fix: Mend the brakes"\'s changes, and the server restarts,',
          () {
            late ReviewState state;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              await opened.world.reviewViewing(opened.pageId);
              await opened.world.reviews.markCommit(
                opened.pageId,
                mended,
                marked: true,
              );
              await opened.world.restart();
              state = (await opened.world.reviewViewing(
                opened.pageId,
              )).first.state!;
            });

            test(
              'then the review it opens again shows "fix: Mend the brakes" in Reviewed before its lens is read.',
              () {
                expect(
                  [
                    for (final row in state.commits)
                      (row.key, row.group, row.changes, row.marked),
                  ],
                  [
                    (added, ReviewGroup.toReview, null, null),
                    (mended, ReviewGroup.reviewed, null, null),
                    (regenerated, ReviewGroup.generated, null, null),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "brakes" of a repository whose main holds brakes.txt of twelve lines, '
      'and whose branch commits "Move brakes", renaming it old-brakes.txt, then "Fix brakes", making its line 6 "fixed", then "Restore brakes name", renaming it brakes.txt again,',
      () {
        late String repository;
        late String fixed;

        setUpAll(() async {
          repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'Add brakes',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'brakes.txt': numberedLines(12)},
          );
          await commitChanges(
            repository,
            'Move brakes',
            branch: 'brakes',
            at: '2026-11-27T09:00:00Z',
            moves: {'brakes.txt': 'old-brakes.txt'},
          );
          fixed = await commitChanges(
            repository,
            'Fix brakes',
            branch: 'brakes',
            at: '2026-11-27T10:00:00Z',
            files: {
              'old-brakes.txt': numberedLines(12, replaced: {6: 'fixed'}),
            },
          );
          await commitChanges(
            repository,
            'Restore brakes name',
            branch: 'brakes',
            at: '2026-11-27T11:00:00Z',
            moves: {'old-brakes.txt': 'brakes.txt'},
          );
        });

        group(
          'when the app opens its review, and asks the lens of "Fix brakes" as its row shows,',
          () {
            late ReviewView view;
            late List<ReviewCommitChanges> lenses;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              view = (await opened.world.reviewViewing(
                opened.pageId,
              )).first.view!;
              lenses = await opened.world.reviews.commitChanges(
                opened.pageId,
                [fixed],
              );
            });

            test(
              'then "Fix brakes" lists brakes.txt among the files it changed, by the name it changed it under.',
              () {
                expect(
                  view.commits
                      .singleWhere((commit) => commit.sha == fixed)
                      .files,
                  ['brakes.txt'],
                );
              },
            );

            test('then its lens holds brakes.txt\'s one change.', () {
              expect(
                [for (final lens in lenses) lens.changes],
                [
                  [view.files.single.changes.single.id],
                ],
              );
            });
          },
        );
      },
    );

    group(
      'Given the branch "trim" of a repository whose main holds picker.txt of three lines, '
      'and whose commit "Remove the unused choice" removes its line 2,',
      () {
        late String repository;
        late String base;
        late String removed;

        setUpAll(() async {
          repository = await gitRepository(name: 'picker');
          base = await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          removed = await commitChanges(
            repository,
            'Remove the unused choice',
            branch: 'trim',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 3\n'},
          );
        });

        group(
          'when you note that line at the base, its agent answers while the app follows the review, its state then told, the server restarts and the app opens the review again,',
          () {
            late ReviewEvent snapshot;
            late List<String> blamed;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              final events = await opened.world.reviewViewing(opened.pageId);
              await opened.world.pages.note(
                opened.pageId,
                version: 0,
                path: 'picker.txt:2',
                element: '',
                address: base,
                text: 'Why drop it?',
              );
              await opened.world.pages.reply(
                opened.chat.token,
                '${opened.topic}/n1',
                'Nothing reads it.',
              );
              await until(
                () => events.any(
                  (event) =>
                      event.state?.commits.single.group ==
                      ReviewGroup.waitingOnYou,
                ),
              );
              await opened.world.restart();
              final before = (await opened.git.calls()).length;
              snapshot = (await opened.world.reviewViewing(
                opened.pageId,
              )).first;
              blamed = _blamedIn((await opened.git.calls()).skip(before));
            });

            test('then its list comes with no file blamed for it.', () {
              expect(blamed, isEmpty);
            });

            test(
              'then "Remove the unused choice" waits on you from the list\'s first moment.',
              () {
                expect(
                  [
                    for (final row in snapshot.state!.commits)
                      (row.key, row.group),
                  ],
                  [(removed, ReviewGroup.waitingOnYou)],
                );
              },
            );
          },
        );

        group(
          'when you note that line at the base, its agent answers while no device follows the review, the server restarts, '
          'and the app opens the review while git\'s answer for picker.txt is held, then lets it go,',
          () {
            late List<ReviewEvent> events;
            late List<(String?, String)> blamedOnHold;
            late int toldOnHold;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              await opened.world.pages.note(
                opened.pageId,
                version: 0,
                path: 'picker.txt:2',
                element: '',
                address: base,
                text: 'Why drop it?',
              );
              await opened.world.pages.reply(
                opened.chat.token,
                '${opened.topic}/n1',
                'Nothing reads it.',
              );
              await opened.world.restart();
              final before = (await opened.git.calls()).length;
              await opened.git.holdAnswer('picker.txt');
              events = <ReviewEvent>[];
              final following = opened.world.reviews
                  .get(opened.pageId)
                  .listen(events.add);
              addTearDown(following.cancel);
              await until(() => events.isNotEmpty);
              await until(() => opened.git.held);
              toldOnHold = events.length;
              blamedOnHold = _blamedLinesIn(
                (await opened.git.calls()).skip(before),
              );
              await opened.git.release();
              await until(
                () => events.any(
                  (event) =>
                      event.state?.commits.single.group ==
                      ReviewGroup.waitingOnYou,
                ),
              );
            });

            test(
              'then its list comes while the blame\'s answer is held, alone told, "Remove the unused choice" in To review as its thread puts it.',
              () {
                expect(
                  [
                    toldOnHold,
                    [
                      for (final row in events.first.state!.commits)
                        (row.key, row.group),
                    ],
                  ],
                  [
                    1,
                    [(removed, ReviewGroup.toReview)],
                  ],
                );
              },
            );

            test(
              'then the blame held is of the note\'s line 2 of picker.txt alone, never its whole file.',
              () {
                expect(blamedOnHold, [('-L2,2', 'picker.txt')]);
              },
            );

            test(
              'then, once its answer goes, its state is told again, "Remove the unused choice" waiting on you.',
              () {
                expect(
                  [
                    for (final row
                        in events
                            .lastWhere((event) => event.state != null)
                            .state!
                            .commits)
                      (row.key, row.group),
                  ],
                  [(removed, ReviewGroup.waitingOnYou)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "trim" of a repository whose main holds picker.txt of three lines, '
      'and whose commit "Remove the unused choice" removes its line 2, '
      'and your Seen of its review at that commit, and your note at the base on that line, its agent\'s reply unread, '
      'and the server restarted since,',
      () {
        late String removed;
        late DecisionWorld world;
        late int pageId;
        late HeldGit git;

        setUpAll(() async {
          final repository = await gitRepository(name: 'picker');
          final base = await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          removed = await commitChanges(
            repository,
            'Remove the unused choice',
            branch: 'trim',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 3\n'},
          );
          final opened = await _reviewOn(sessionBuilder, repository);
          (world, pageId, git) = (opened.world, opened.pageId, opened.git);
          await world.reviews.seen(pageId);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'picker.txt:2',
            element: '',
            address: base,
            text: 'Why drop it?',
          );
          await world.pages.reply(
            opened.chat.token,
            '${opened.topic}/n1',
            'Nothing reads it.',
          );
          await world.restart();
        });

        group(
          'when the app opens its review while git\'s answer of the commits since your Seen is held, then lets it go,',
          () {
            late int toldOnHold;
            late List<(String?, String)> blamedOnHold;
            late List<(String?, String)> blamed;

            setUpAll(() async {
              final before = (await git.calls()).length;
              await git.holdAnswer('^$removed');
              final events = <ReviewEvent>[];
              final following = world.reviews.get(pageId).listen(events.add);
              addTearDown(following.cancel);
              await until(
                () => git.held,
                what: 'git\'s answer of the commits since your Seen held',
              );
              toldOnHold = events.length;
              blamedOnHold = _blamedLinesIn((await git.calls()).skip(before));
              await git.release();
              await until(
                () => events.any(
                  (event) =>
                      event.state?.commits.single.group ==
                      ReviewGroup.waitingOnYou,
                ),
                what: 'the state told once its note is read',
              );
              blamed = _blamedLinesIn((await git.calls()).skip(before));
            });

            test(
              'then no blame begins while its list waits on that answer.',
              () {
                expect([toldOnHold, blamedOnHold], [0, isEmpty]);
              },
            );

            test(
              'then, once its list is sent, the note\'s line 2 of picker.txt is blamed, alone.',
              () {
                expect(blamed, [('-L2,2', 'picker.txt')]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "trim" of a repository whose main holds picker.txt of three lines, '
      'and whose commit "Remove the unused choice" removes its line 2, '
      'and your note at the base on that line, its agent\'s reply unread, the server restarted since,',
      () {
        late String repository;
        late String removed;
        late DecisionWorld world;
        late int pageId;
        late HeldGit git;

        setUpAll(() async {
          repository = await gitRepository(name: 'picker');
          final base = await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          removed = await commitChanges(
            repository,
            'Remove the unused choice',
            branch: 'trim',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 3\n'},
          );
          final opened = await _reviewOn(sessionBuilder, repository);
          (world, pageId, git) = (opened.world, opened.pageId, opened.git);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'picker.txt:2',
            element: '',
            address: base,
            text: 'Why drop it?',
          );
          await world.pages.reply(
            opened.chat.token,
            '${opened.topic}/n1',
            'Nothing reads it.',
          );
          await world.restart();
        });

        group(
          'when the app opens its review while git\'s answer for picker.txt is held, its agent commits "Add the help text" meanwhile, '
          'and then the answer goes,',
          () {
            late String helped;
            late ReviewState told;

            setUpAll(() async {
              await git.holdAnswer('picker.txt');
              final events = <ReviewEvent>[];
              final following = world.reviews.get(pageId).listen(events.add);
              addTearDown(following.cancel);
              await until(
                () => events.isNotEmpty && git.held,
                what: 'the list, git\'s answer for picker.txt held',
              );
              helped = await commitChanges(
                repository,
                'Add the help text',
                branch: 'trim',
                at: '2026-11-27T10:00:00Z',
                files: {'help.txt': 'Pick a choice.\n'},
              );
              await until(
                () => events.any((event) => event.view?.head == helped),
                what: 'the new head told',
              );
              final head = events.indexWhere(
                (event) => event.view?.head == helped,
              );
              await git.release();
              told = await toldOnceRead(
                events,
                (state) => state.commits.any(
                  (row) =>
                      row.key == removed &&
                      row.group == ReviewGroup.waitingOnYou,
                ),
                since: head + 1,
              );
            });

            test(
              'then the state told after the new head puts "Remove the unused choice" in Waiting on you, and "Add the help text" in To review.',
              () {
                expect(
                  [for (final row in told.commits) (row.key, row.group)],
                  [
                    (removed, ReviewGroup.waitingOnYou),
                    (helped, ReviewGroup.toReview),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "trim" of a repository whose main holds picker.txt of three lines, '
      'and whose commit "Remove the unused choice" removes its line 2, '
      'and your notes at the base on its lines 2 and 3, each with its agent\'s reply unread,',
      () {
        late String repository;
        late String removed;
        late DecisionWorld world;
        late int pageId;
        late HeldGit git;

        setUpAll(() async {
          repository = await gitRepository(name: 'picker');
          final base = await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          removed = await commitChanges(
            repository,
            'Remove the unused choice',
            branch: 'trim',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 3\n'},
          );
          final opened = await _reviewOn(sessionBuilder, repository);
          (world, pageId, git) = (opened.world, opened.pageId, opened.git);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'picker.txt:2',
            element: '',
            address: base,
            text: 'Why drop the second choice?',
          );
          await world.pages.reply(
            opened.chat.token,
            '${opened.topic}/n1',
            'Nothing reads it.',
          );
          final second = await world.pages.note(
            pageId,
            version: 0,
            path: 'picker.txt:3',
            element: '',
            address: base,
            text: 'Should the third go too?',
          );
          await world.pages.reply(
            opened.chat.token,
            '${opened.topic}/${second.id}',
            'Nothing reads it either.',
          );
        });

        group(
          'when the app follows its review while git\'s answer for picker.txt is held, its agent commits "Remove the third choice" meanwhile, removing line 3, '
          'and the answer goes, its state is told, the server restarts and the app opens the review again,',
          () {
            late String third;
            late ReviewEvent snapshot;

            setUpAll(() async {
              await git.holdAnswer('picker.txt');
              final events = await world.reviewViewing(pageId);
              await until(
                () => git.held,
                what: 'git\'s answer for picker.txt held',
              );
              third = await commitChanges(
                repository,
                'Remove the third choice',
                branch: 'trim',
                at: '2026-11-27T10:00:00Z',
                files: {'picker.txt': 'line 1\n'},
              );
              await until(
                () => events.any((event) => event.view?.head == third),
                what: 'the new head told',
              );
              final head = events.indexWhere(
                (event) => event.view?.head == third,
              );
              await git.release();
              await toldOnceRead(
                events,
                (state) => state.commits.any(
                  (row) =>
                      row.key == third && row.group == ReviewGroup.waitingOnYou,
                ),
                since: head + 1,
              );
              await world.restart();
              snapshot = (await world.reviewViewing(pageId)).first;
            });

            test(
              'then "Remove the unused choice" and "Remove the third choice" wait on you from the list\'s first moment.',
              () {
                expect(
                  [
                    for (final row in snapshot.state!.commits)
                      (row.key, row.group),
                  ],
                  [
                    (removed, ReviewGroup.waitingOnYou),
                    (third, ReviewGroup.waitingOnYou),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "trim" of a repository whose main holds picker.txt of three lines, '
      'and whose commit "Remove the unused choice" removes its line 2, '
      'and your note at the base on that line, its agent\'s reply unread, '
      'and the server restarted since, a stop\'s SIGKILL after its SIGTERM held until let go,',
      () {
        late String repository;
        late String removed;
        late DecisionWorld world;
        late int pageId;
        late HeldGit git;
        late TimerGate escalation;

        setUpAll(() async {
          repository = await gitRepository(name: 'picker');
          final base = await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          removed = await commitChanges(
            repository,
            'Remove the unused choice',
            branch: 'trim',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 3\n'},
          );
          final opened = await _reviewOn(sessionBuilder, repository);
          (world, pageId, git) = (opened.world, opened.pageId, opened.git);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'picker.txt:2',
            element: '',
            address: base,
            text: 'Why drop it?',
          );
          await world.pages.reply(
            opened.chat.token,
            '${opened.topic}/n1',
            'Nothing reads it.',
          );
          escalation = TimerGate(endProcessWithin);
          await escalation.run(world.restart);
        });

        group(
          'when the app opens its review while git\'s answer for picker.txt is held by a process deaf to SIGTERM, '
          'and its agent commits "Add the help text" meanwhile, the answer never let go, '
          'and that read\'s SIGKILL is let go once the new head\'s state is told,',
          () {
            late String helped;
            late ReviewState told;
            late bool runningWhenTold;
            late bool heldEnded;

            setUpAll(() async {
              await git.holdAnswerDeaf('picker.txt');
              final events = <ReviewEvent>[];
              final following = escalation.run(
                () => world.reviews.get(pageId).listen(events.add),
              );
              addTearDown(following.cancel);
              await until(
                () => events.isNotEmpty && git.held,
                what: 'the list, git\'s answer for picker.txt held',
              );
              helped = await commitChanges(
                repository,
                'Add the help text',
                branch: 'trim',
                at: '2026-11-27T10:00:00Z',
                files: {'help.txt': 'Pick a choice.\n'},
              );
              await until(
                () => events.any((event) => event.view?.head == helped),
                what: 'the new head told',
              );
              final head = events.indexWhere(
                (event) => event.view?.head == helped,
              );
              await until(
                () => escalation.pending,
                what: 'the held read sent SIGTERM, its SIGKILL held',
              );
              told = await toldOnceRead(
                events,
                (state) => state.commits.any(
                  (row) =>
                      row.key == removed &&
                      row.group == ReviewGroup.waitingOnYou,
                ),
                since: head + 1,
              );
              runningWhenTold = git.held && !git.heldEnded;
              escalation.fire();
              await until(
                () => git.heldEnded,
                what: 'git\'s held read of picker.txt ended',
              );
              heldEnded = git.heldEnded;
            });

            test(
              'then the state told after the new head puts "Remove the unused choice" in Waiting on you, and "Add the help text" in To review.',
              () {
                expect(
                  [for (final row in told.commits) (row.key, row.group)],
                  [
                    (removed, ReviewGroup.waitingOnYou),
                    (helped, ReviewGroup.toReview),
                  ],
                );
              },
            );

            test(
              'then that state comes while git\'s read of picker.txt held for the old head still runs.',
              () {
                expect(runningWhenTold, isTrue);
              },
            );

            test(
              'then git\'s read of picker.txt held for the old head ends once its SIGKILL is let go, its answer never let go.',
              () {
                expect(heldEnded, isTrue);
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "trim" of a repository whose main holds picker.txt of three lines, '
      'and whose commit "Remove the unused choice" removes its line 2, '
      'and your note at the base on that line, its agent\'s reply unread, the server restarted since,',
      () {
        late String repository;
        late String removed;
        late DecisionWorld world;
        late int pageId;
        late HeldGit git;

        setUpAll(() async {
          repository = await gitRepository(name: 'picker');
          final base = await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          removed = await commitChanges(
            repository,
            'Remove the unused choice',
            branch: 'trim',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 3\n'},
          );
          final opened = await _reviewOn(sessionBuilder, repository);
          (world, pageId, git) = (opened.world, opened.pageId, opened.git);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'picker.txt:2',
            element: '',
            address: base,
            text: 'Why drop it?',
          );
          await world.pages.reply(
            opened.chat.token,
            '${opened.topic}/n1',
            'Nothing reads it.',
          );
          await world.restart();
        });

        group(
          'when the app opens its review while git\'s answer for picker.txt is held, '
          'and you mark its change meanwhile, before the answer goes,',
          () {
            late ReviewState told;
            late List<String> blamed;

            setUpAll(() async {
              await git.holdAnswer('picker.txt');
              final events = <ReviewEvent>[];
              final following = world.reviews.get(pageId).listen(events.add);
              addTearDown(following.cancel);
              await until(
                () => events.isNotEmpty && git.held,
                what: 'the list, git\'s answer for picker.txt held',
              );
              final change = events.first.view!.files.single.changes.single.id;
              await world.reviews.mark(pageId, [change], marked: true);
              await until(
                () => events.any(
                  (event) => event.state?.marked.contains(change) ?? false,
                ),
                what: 'the mark told',
              );
              final marked = events.indexWhere(
                (event) => event.state?.marked.contains(change) ?? false,
              );
              await git.release();
              told = await toldOnceRead(
                events,
                (state) => state.commits.any(
                  (row) =>
                      row.key == removed &&
                      row.group == ReviewGroup.waitingOnYou,
                ),
                since: marked + 1,
              );
              blamed = _blamedIn(await git.calls());
            });

            test(
              'then the state told once the answer goes puts "Remove the unused choice" in Waiting on you.',
              () {
                expect(
                  [for (final row in told.commits) (row.key, row.group)],
                  [(removed, ReviewGroup.waitingOnYou)],
                );
              },
            );

            test(
              'then git blamed picker.txt once, the read held run to its end.',
              () {
                expect(blamed, ['picker.txt']);
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "options" of a repository whose main holds picker.txt of three lines, '
      'and whose branch commits "Add the choice", adding its line 4 "choice", then "Name the option", making it "option",',
      () {
        late String repository;
        late String choice;

        setUpAll(() async {
          repository = await gitRepository(name: 'picker');
          await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          choice = await commitChanges(
            repository,
            'Add the choice',
            branch: 'options',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 2\nline 3\nchoice\n'},
          );
          await commitChanges(
            repository,
            'Name the option',
            branch: 'options',
            at: '2026-11-27T10:00:00Z',
            files: {'picker.txt': 'line 1\nline 2\nline 3\noption\n'},
          );
        });

        group(
          'when you note its line 4 at "Add the choice", the server restarts, '
          'and the app opens the review while git\'s answer for picker.txt is held, then lets it go,',
          () {
            late List<ReviewEvent> events;
            late int toldOnHold;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              await opened.world.pages.note(
                opened.pageId,
                version: 0,
                path: 'picker.txt:4',
                element: '',
                address: choice,
                text: 'Is it a choice?',
              );
              await opened.world.restart();
              await opened.git.holdAnswer('picker.txt');
              events = <ReviewEvent>[];
              final following = opened.world.reviews
                  .get(opened.pageId)
                  .listen(events.add);
              addTearDown(following.cancel);
              await until(() => events.isNotEmpty);
              await until(() => opened.git.held);
              toldOnHold = events.length;
              await opened.git.release();
              await until(
                () => events.any(
                  (event) => event.state?.changed.isNotEmpty ?? false,
                ),
              );
            });

            test(
              'then its list comes first, its answer held, the note not yet changed since.',
              () {
                expect(
                  [toldOnHold, events.first.state!.changed],
                  [1, isEmpty],
                );
              },
            );

            test(
              'then, once its answer goes, its state is told again, the note changed since "Add the choice".',
              () {
                expect(
                  events
                      .lastWhere((event) => event.state != null)
                      .state!
                      .changed,
                  ['n1'],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "options" of a repository whose main holds picker.txt of three lines, '
      'and whose branch commits "Add the choice", adding its line 4 "choice", then "Name the option", making it "option", '
      'and your note on its line 4 at "Add the choice", the server restarted since,',
      () {
        late String repository;
        late DecisionWorld world;
        late int pageId;
        late HeldGit git;

        setUpAll(() async {
          repository = await gitRepository(name: 'picker');
          await commitChanges(
            repository,
            'Lay out the picker',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'picker.txt': numberedLines(3)},
          );
          final choice = await commitChanges(
            repository,
            'Add the choice',
            branch: 'options',
            at: '2026-11-27T09:00:00Z',
            files: {'picker.txt': 'line 1\nline 2\nline 3\nchoice\n'},
          );
          await commitChanges(
            repository,
            'Name the option',
            branch: 'options',
            at: '2026-11-27T10:00:00Z',
            files: {'picker.txt': 'line 1\nline 2\nline 3\noption\n'},
          );
          final opened = await _reviewOn(sessionBuilder, repository);
          (world, pageId, git) = (opened.world, opened.pageId, opened.git);
          await world.pages.note(
            pageId,
            version: 0,
            path: 'picker.txt:4',
            element: '',
            address: choice,
            text: 'Is it a choice?',
          );
          await world.restart();
        });

        group(
          'when the app opens its review while git\'s answer for picker.txt is held, '
          'and its agent commits "Add the help text" meanwhile, the answer never let go,',
          () {
            late ReviewState told;
            late bool heldEnded;

            setUpAll(() async {
              await git.holdAnswer('picker.txt');
              final events = <ReviewEvent>[];
              final following = world.reviews.get(pageId).listen(events.add);
              addTearDown(following.cancel);
              await until(
                () => events.isNotEmpty && git.held,
                what: 'the list, git\'s answer for picker.txt held',
              );
              final helped = await commitChanges(
                repository,
                'Add the help text',
                branch: 'options',
                at: '2026-11-27T11:00:00Z',
                files: {'help.txt': 'Pick a choice.\n'},
              );
              await until(
                () => events.any((event) => event.view?.head == helped),
                what: 'the new head told',
              );
              final head = events.indexWhere(
                (event) => event.view?.head == helped,
              );
              told = await toldOnceRead(
                events,
                (state) => state.changed.isNotEmpty,
                since: head + 1,
              );
              await until(
                () => git.heldEnded,
                what: 'git\'s held read of picker.txt ended',
              );
              heldEnded = git.heldEnded;
            });

            test(
              'then the state told after the new head has the note changed since "Add the choice".',
              () {
                expect(told.changed, ['n1']);
              },
            );

            test(
              'then git\'s read of picker.txt held for the old head ends, its answer never let go.',
              () {
                expect(heldEnded, isTrue);
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "brakes" of a repository whose main holds brakes.txt of twelve lines, '
      'and whose branch commits "Fix brakes one way", making its line 6 "branch setting", '
      'then merges the branch "other", whose "Fix brakes another way" made it "another setting", as "Resolve brakes conflict", making it "resolved setting",',
      () {
        late String repository;
        late String resolved;

        setUpAll(() async {
          repository = await gitRepository(name: 'brakes');
          final base = await commitChanges(
            repository,
            'Lay out brakes',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'brakes.txt': numberedLines(12)},
          );
          await commitChanges(
            repository,
            'Fix brakes one way',
            branch: 'brakes',
            at: '2026-11-27T09:00:00Z',
            files: {
              'brakes.txt': numberedLines(12, replaced: {6: 'branch setting'}),
            },
          );
          await gitIn(repository, ['checkout', '-q', '--detach', base]);
          await commitChanges(
            repository,
            'Fix brakes another way',
            branch: 'other',
            at: '2026-11-27T09:30:00Z',
            files: {
              'brakes.txt': numberedLines(
                12,
                replaced: {6: 'another setting'},
              ),
            },
          );
          await gitIn(repository, ['checkout', '-q', 'brakes']);
          await gitIn(repository, [
            'merge',
            '--no-ff',
            '--no-commit',
            '-s',
            'ours',
            'other',
          ], at: '2026-11-27T10:00:00Z');
          await writeIn(
            repository,
            'brakes.txt',
            numberedLines(12, replaced: {6: 'resolved setting'}),
          );
          await gitIn(repository, ['add', 'brakes.txt']);
          await gitIn(repository, [
            'commit',
            '-q',
            '-m',
            'Resolve brakes conflict',
          ], at: '2026-11-27T10:00:00Z');
          resolved = await gitIn(repository, ['rev-parse', 'HEAD']);
        });

        group(
          'when the app opens its review, and asks the lens of "Resolve brakes conflict" as its row shows,',
          () {
            late ReviewView view;
            late List<ReviewCommitChanges> lenses;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              view = (await opened.world.reviewViewing(
                opened.pageId,
              )).first.view!;
              lenses = await opened.world.reviews.commitChanges(
                opened.pageId,
                [resolved],
              );
            });

            test(
              'then "Resolve brakes conflict" lists brakes.txt among the files it changed.',
              () {
                expect(
                  view.commits
                      .singleWhere((commit) => commit.sha == resolved)
                      .files,
                  ['brakes.txt'],
                );
              },
            );

            test(
              'then its lens holds brakes.txt\'s one change, whose line it wrote.',
              () {
                expect(
                  [for (final lens in lenses) lens.changes],
                  [
                    [view.files.single.changes.single.id],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the branch "brakes" of a repository whose main holds brakes.txt of 32 lines, '
      'and whose branch commits "Fix the front brakes", making its line 4 "front", then "Fix the rear brakes", making its line 24 "rear",',
      () {
        late String repository;
        late String front;
        late String rear;

        setUpAll(() async {
          repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'Add brakes',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'brakes.txt': numberedLines(32)},
          );
          front = await commitChanges(
            repository,
            'Fix the front brakes',
            branch: 'brakes',
            at: '2026-11-27T09:00:00Z',
            files: {
              'brakes.txt': numberedLines(32, replaced: {4: 'front'}),
            },
          );
          rear = await commitChanges(
            repository,
            'Fix the rear brakes',
            branch: 'brakes',
            at: '2026-11-27T10:00:00Z',
            files: {
              'brakes.txt': numberedLines(
                32,
                replaced: {4: 'front', 24: 'rear'},
              ),
            },
          );
        });

        group(
          'when you mark both commits, the server restarts, and you take back the rear hunk\'s mark before either lens is read again,',
          () {
            late ReviewState state;

            setUpAll(() async {
              final opened = await _reviewOn(sessionBuilder, repository);
              final view = (await opened.world.reviewViewing(
                opened.pageId,
              )).first.view!;
              final rearHunk = view.files.single.changes.last.id;
              await opened.world.reviews.markCommit(
                opened.pageId,
                front,
                marked: true,
              );
              await opened.world.reviews.markCommit(
                opened.pageId,
                rear,
                marked: true,
              );
              await opened.world.restart();
              final events = await opened.world.reviewViewing(opened.pageId);
              await opened.world.reviews.mark(
                opened.pageId,
                [rearHunk],
                marked: false,
              );
              await until(
                () => events.any(
                  (event) =>
                      event.state != null &&
                      !event.state!.marked.contains(rearHunk),
                ),
              );
              state = events.lastWhere((event) => event.state != null).state!;
            });

            test(
              'then "Fix the front brakes" stands in Reviewed still, and "Fix the rear brakes", which wrote that hunk, in To review, neither counted.',
              () {
                expect(
                  [
                    for (final row in state.commits)
                      (row.key, row.group, row.changes, row.marked),
                  ],
                  [
                    (front, ReviewGroup.reviewed, null, null),
                    (rear, ReviewGroup.toReview, null, null),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The review of [repository]'s branch checked out, opened on a world of
/// its own by a coordinator there, that world reading git through a git
/// noting each call: the world, the review's page's id and topic, its chat's
/// coordinator, and that git.
Future<
  ({DecisionWorld world, int pageId, String topic, Teammate chat, HeldGit git})
>
_reviewOn(TestSessionBuilder sessionBuilder, String repository) async {
  final git = await HeldGit.make();
  final world = await DecisionWorld.start(
    sessionBuilder,
    git: git.git,
    gitEnvironment: git.environment,
  );
  final chat = await world.coordinatorInRepository(repository);
  final page = await world.reviews.openForChat(chat.chatId);
  return (
    world: world,
    pageId: page.id!,
    topic: page.topic,
    chat: chat,
    git: git,
  );
}

/// The files the git [calls] blamed, each by its path as git was given it,
/// in the order they were blamed.
List<String> _blamedIn(Iterable<String> calls) => [
  for (final call in calls)
    if (call.split(' ') case final words when words.contains('blame'))
      words.last,
];

/// The blames in the git [calls], in order, each by the lines it was
/// asked, `-L<first>,<last>`, or null for its whole file, and its path as
/// git was given it.
List<(String?, String)> _blamedLinesIn(Iterable<String> calls) => [
  for (final call in calls)
    if (call.split(' ') case final words when words.contains('blame'))
      (words.where((word) => word.startsWith('-L')).firstOrNull, words.last),
];

/// [change]'s lines, each its kind, its numbers at the base and at the
/// head, its text and its commit.
List<(ReviewLineKind, int?, int?, String, String?)> _linesOf(
  ReviewChange change,
) => [
  for (final line in change.lines)
    (line.kind, line.oldLine, line.newLine, line.text, line.commit),
];
