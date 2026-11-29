import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's marks (S115; review.md, Built in Ruddr): yours, per change,
/// kept in the database by the change's file and content; marking a file
/// or a commit marks its changes; a new head keeps marked the changes it
/// didn't touch, and those it touched come back to review.
void main() {
  withServerpod('A review\'s marks', (sessionBuilder, _) {
    group(
      'Given the review of the branch "picker", two commits beyond main: "feat: Draw a" at 9:00, which changes line 2 of lib/a.dart, then "feat: Draw b" at 9:30, which changes line 2 of lib/b.dart, read by the app,',
      () {
        late DecisionWorld world;
        late String repository;
        late String drawA;
        late int pageId;
        late List<ReviewEvent> events;

        /// The id of [path]'s one change in the review's [view].
        String changeOf(ReviewView view, String path) => view.files
            .singleWhere((file) => file.path == path)
            .changes
            .single
            .id;

        /// Each file's or commit's row of [rows]: its key, its group and
        /// how many of its changes are marked of how many.
        List<(String, ReviewGroup, int?, int?)> rowsOf(
          List<ReviewRow> rows,
        ) => [
          for (final row in rows) (row.key, row.group, row.marked, row.changes),
        ];

        /// The review's state the app is told after [action], waited for.
        Future<ReviewState> stateAfter(Future<void> Function() action) async {
          final told = events.length;
          await action();
          await until(() => events.length > told);
          return events.last.state!;
        }

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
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
          drawA = await commitChanges(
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
          events = await world.reviewViewing(pageId);
        });

        test(
          'when the app marks the commit "feat: Draw a", '
          'then its change alone is marked, its commit counted and reviewed, the other commit still to review, uncounted before its lens is read, lib/a.dart reviewed and lib/b.dart still to review.',
          () async {
            final state = await stateAfter(
              () => world.reviews.markCommit(pageId, drawA, marked: true),
            );
            final view = events.first.view!;

            expect(
              [state.marked, rowsOf(state.commits), rowsOf(state.files)],
              [
                [changeOf(view, 'lib/a.dart')],
                [
                  (drawA, ReviewGroup.reviewed, 1, 1),
                  (view.commits.last.sha, ReviewGroup.toReview, null, null),
                ],
                [
                  ('lib/a.dart', ReviewGroup.reviewed, 1, 1),
                  ('lib/b.dart', ReviewGroup.toReview, 0, 1),
                ],
              ],
            );
          },
        );

        test(
          'when the app marks the file lib/b.dart, '
          'then its change alone is marked, and the file reviewed.',
          () async {
            final state = await stateAfter(
              () => world.reviews.markFile(pageId, 'lib/b.dart', marked: true),
            );
            final view = events.first.view!;

            expect(
              [state.marked, rowsOf(state.files)],
              [
                [changeOf(view, 'lib/b.dart')],
                [
                  ('lib/a.dart', ReviewGroup.toReview, 0, 1),
                  ('lib/b.dart', ReviewGroup.reviewed, 1, 1),
                ],
              ],
            );
          },
        );

        group('and both its changes marked,', () {
          setUp(() async {
            final view = events.first.view!;
            await stateAfter(
              () => world.reviews.mark(pageId, [
                changeOf(view, 'lib/a.dart'),
                changeOf(view, 'lib/b.dart'),
              ], marked: true),
            );
          });

          test(
            'when the app takes lib/a.dart\'s mark back, '
            'then lib/b.dart\'s change alone stays marked.',
            () async {
              final state = await stateAfter(
                () =>
                    world.reviews.markFile(pageId, 'lib/a.dart', marked: false),
              );
              final view = events.first.view!;

              expect(state.marked, [changeOf(view, 'lib/b.dart')]);
            },
          );

          test(
            'when a commit at 10:00 changes line 2 of lib/b.dart again, '
            'then the review read at its head keeps lib/a.dart\'s change marked, and lib/b.dart\'s comes back to review.',
            () async {
              await commitChanges(
                repository,
                'fix: Draw b again',
                branch: 'picker',
                at: '2026-11-15T10:00:00Z',
                files: {
                  'lib/b.dart': numberedLines(3, replaced: {2: 'b 2 again'}),
                },
              );
              await until(
                () => events.any((event) => event.kind == ReviewEventKind.head),
              );
              final head = events.lastWhere(
                (event) => event.kind == ReviewEventKind.head,
              );

              expect(
                [head.state!.marked, rowsOf(head.state!.files)],
                [
                  [changeOf(head.view!, 'lib/a.dart')],
                  [
                    ('lib/a.dart', ReviewGroup.reviewed, 1, 1),
                    ('lib/b.dart', ReviewGroup.toReview, 0, 1),
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the review of the branch "names", whose commit "fix: Rename both" changes lines 5 and 25 of lib/names.dart alike, "old" to "new", read by the app, its change at line 5 marked, line 25\'s with it as the same change,',
      () {
        late DecisionWorld world;
        late String repository;
        late int pageId;
        late List<ReviewEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Name them',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/names.dart': numberedLines(
                30,
                replaced: {5: 'old', 25: 'old'},
              ),
            },
          );
          await commitChanges(
            repository,
            'fix: Rename both',
            branch: 'names',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/names.dart': numberedLines(
                30,
                replaced: {5: 'new', 25: 'new'},
              ),
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
          final atFive = events.first.view!.files.single.changes.first;
          final told = events.length;
          await world.reviews.mark(pageId, [atFive.id], marked: true);
          await until(() => events.length > told);
        });

        test(
          'when a commit "revert: Keep line 5" takes line 5 back to "old", '
          'then the review read at its head keeps line 25\'s change marked, its own, and lib/names.dart is reviewed.',
          () async {
            final revert = await commitChanges(
              repository,
              'revert: Keep line 5',
              branch: 'names',
              at: '2026-11-15T10:00:00Z',
              files: {
                'lib/names.dart': numberedLines(
                  30,
                  replaced: {5: 'old', 25: 'new'},
                ),
              },
            );
            await until(
              () => events.any(
                (event) =>
                    event.kind == ReviewEventKind.head &&
                    event.view!.head == revert,
              ),
            );
            final head = events.lastWhere(
              (event) => event.kind == ReviewEventKind.head,
            );

            expect(
              [head.state!.marked, head.state!.files.single.group],
              [
                [head.view!.files.single.changes.single.id],
                ReviewGroup.reviewed,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "readers", whose commit "fix: Keep leading spaces" changes trim() to trimRight() in both readHeader and readFooter of lib/readers.dart, the three lines around each the same, its notes\' twelve lines below them, read by the app,',
      () {
        /// lib/readers.dart: readHeader, then readFooter, each trimming its
        /// lines with [header] and [footer], then its notes, [notes].
        String readers({
          required String header,
          required String footer,
          required String notes,
        }) =>
            'List<String> readHeader(List<String> input) {\n'
            '  final result = <String>[];\n'
            '  for (final item in input) {\n'
            '    if (item.isEmpty) continue;\n'
            '    result.add(item.$header());\n'
            '  }\n'
            '  return result;\n'
            '}\n'
            '\n'
            'List<String> readFooter(List<String> input) {\n'
            '  final result = <String>[];\n'
            '  for (final item in input) {\n'
            '    if (item.isEmpty) continue;\n'
            '    result.add(item.$footer());\n'
            '  }\n'
            '  return result;\n'
            '}\n'
            '\n'
            '$notes';

        late DecisionWorld world;
        late String repository;
        late int pageId;
        late List<ReviewEvent> events;

        /// The change of the review [view] at [index], readHeader's first.
        String changeAt(ReviewView view, int index) =>
            view.files.single.changes[index].id;

        /// The review the app is told at the head [commit] landed, waited
        /// for.
        Future<ReviewEvent> headAfter(Future<String> Function() commit) async {
          final head = await commit();
          await until(
            () => events.any(
              (event) =>
                  event.kind == ReviewEventKind.head &&
                  event.view!.head == head,
            ),
          );
          return events.lastWhere(
            (event) => event.kind == ReviewEventKind.head,
          );
        }

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Read them',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/readers.dart': readers(
                header: 'trim',
                footer: 'trim',
                notes: numberedLines(12),
              ),
            },
          );
          await commitChanges(
            repository,
            'fix: Keep leading spaces',
            branch: 'readers',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/readers.dart': readers(
                header: 'trimRight',
                footer: 'trimRight',
                notes: numberedLines(12),
              ),
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        group(
          'and readHeader\'s change marked, readFooter\'s with it as the same change,',
          () {
            setUp(() async {
              final told = events.length;
              await world.reviews.mark(pageId, [
                changeAt(events.first.view!, 0),
              ], marked: true);
              await until(() => events.length > told);
            });

            test(
              'when a commit "revert: Trim the header" takes readHeader\'s back, '
              'then the review read at its head has no change marked, readFooter\'s, alone now, taking an id of its own, and lib/readers.dart is to review.',
              () async {
                final head = await headAfter(
                  () => commitChanges(
                    repository,
                    'revert: Trim the header',
                    branch: 'readers',
                    at: '2026-11-15T10:00:00Z',
                    files: {
                      'lib/readers.dart': readers(
                        header: 'trim',
                        footer: 'trimRight',
                        notes: numberedLines(12),
                      ),
                    },
                  ),
                );

                expect(
                  [
                    head.view!.files.single.changes.length,
                    head.state!.marked,
                    head.state!.files.single.group,
                  ],
                  [1, isEmpty, ReviewGroup.toReview],
                );
              },
            );
          },
        );

        group('and both its changes marked,', () {
          setUp(() async {
            final told = events.length;
            await world.reviews.markFile(
              pageId,
              'lib/readers.dart',
              marked: true,
            );
            await until(() => events.length > told);
          });

          test(
            'when a commit "docs: Name the last note" changes the last of the notes, '
            'then the review read at its head keeps both changes marked.',
            () async {
              final head = await headAfter(
                () => commitChanges(
                  repository,
                  'docs: Name the last note',
                  branch: 'readers',
                  at: '2026-11-15T10:00:00Z',
                  files: {
                    'lib/readers.dart': readers(
                      header: 'trimRight',
                      footer: 'trimRight',
                      notes: numberedLines(12, replaced: {12: 'the last'}),
                    ),
                  },
                ),
              );

              expect(head.state!.marked, [
                changeAt(head.view!, 0),
                changeAt(head.view!, 1),
              ]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
