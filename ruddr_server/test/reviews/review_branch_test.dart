import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/staged_reads.dart';

/// A review of a chat's branch (S115; review.md, Built in Ruddr): a page of
/// its chat, of the review kind, with no file, read from the chat's folder
/// against its repository's default branch: each changed file with its
/// status, its changes as hunks with both ends' line numbers, the
/// generated files marked apart; its commits, oldest first, each line
/// naming the commit that wrote or removed it, by blame.
void main() {
  withServerpod('A review of a chat\'s branch', (sessionBuilder, _) {
    /// [file]'s lines, change by change: each one's kind, its numbers at
    /// both ends, its text and the commit it names.
    List<List<(ReviewLineKind, int?, int?, String, String?)>> linesIn(
      ReviewFile file,
    ) => [
      for (final change in file.changes)
        [
          for (final line in change.lines)
            (line.kind, line.oldLine, line.newLine, line.text, line.commit),
        ],
    ];

    /// The file at [path] of [view].
    ReviewFile fileOf(ReviewView view, String path) =>
        view.files.singleWhere((file) => file.path == path);

    group(
      'Given a coordinator\'s chat on the branch "picker", two commits beyond main: "feat: Draw the picker" at 9:00, which adds lib/picker.dart, changes line 3 of lib/app.dart, removes lib/gone.dart, renames docs/old.md to docs/new.md and adds two generated files, then "fix: Name the picker" at 9:30, which changes line 2 of lib/picker.dart,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late String draw;
        late String name;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 15, 10),
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'chore: Lay the app out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'lib/app.dart': numberedLines(5),
              'lib/gone.dart': 'gone 1\ngone 2\n',
              'docs/old.md': 'Old notes\n',
            },
          );
          draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            moves: {'docs/old.md': 'docs/new.md'},
            files: {
              'lib/picker.dart': numberedLines(5),
              'lib/app.dart': numberedLines(5, replaced: {3: 'picked 3'}),
              'lib/gone.dart': null,
              'lib/model.g.dart': 'part of model;\n',
              'lib/src/generated/protocol.dart': 'protocol\n',
            },
          );
          name = await commitChanges(
            repository,
            'fix: Name the picker',
            branch: 'picker',
            at: '2026-11-15T09:30:00Z',
            files: {
              'lib/picker.dart': numberedLines(5, replaced: {2: 'named 2'}),
            },
          );
          first = await world.coordinatorInRepository(repository);
        });

        group(
          'when the app opens its review and reads it, each file\'s changes and each commit\'s lens as they show,',
          () {
            late Page page;
            late ReviewView view;

            setUpAll(() async {
              final opened = await world.reviews.openForChat(first.chatId);
              final listed = (await world.reviewViewing(
                opened.id!,
              )).first.view!;
              view = await readWhole(world.reviews, opened.id!, listed);
              page = (await world.pageRowsOf(first)).single;
            });

            test(
              'then the chat holds it as a page of the review kind on "review-picker", with no file.',
              () {
                expect(
                  (page.topic, page.kind, page.file, page.chatId),
                  (
                    'review-picker',
                    PageKind.review,
                    '',
                    first.chatId,
                  ),
                );
              },
            );

            test(
              'then its files come in git\'s order, each with its status, the renamed one with its path before, and the generated ones marked.',
              () {
                expect(
                  [
                    for (final file in view.files)
                      (file.path, file.status, file.from, file.generated),
                  ],
                  [
                    (
                      'docs/new.md',
                      ReviewFileStatus.renamed,
                      'docs/old.md',
                      false,
                    ),
                    ('lib/app.dart', ReviewFileStatus.changed, null, false),
                    ('lib/gone.dart', ReviewFileStatus.removed, null, false),
                    ('lib/model.g.dart', ReviewFileStatus.added, null, true),
                    ('lib/picker.dart', ReviewFileStatus.added, null, false),
                    (
                      'lib/src/generated/protocol.dart',
                      ReviewFileStatus.added,
                      null,
                      true,
                    ),
                  ],
                );
              },
            );

            test(
              'then lib/app.dart\'s changed line comes as one change, its lines numbered at both ends, the removed one and the added one naming the commit that changed them.',
              () {
                expect(linesIn(fileOf(view, 'lib/app.dart')), [
                  [
                    (ReviewLineKind.context, 1, 1, 'line 1', null),
                    (ReviewLineKind.context, 2, 2, 'line 2', null),
                    (ReviewLineKind.removed, 3, null, 'line 3', draw),
                    (ReviewLineKind.added, null, 3, 'picked 3', draw),
                    (ReviewLineKind.context, 4, 4, 'line 4', null),
                    (ReviewLineKind.context, 5, 5, 'line 5', null),
                  ],
                ]);
              },
            );

            test(
              'then each line of lib/picker.dart names the commit that wrote it.',
              () {
                expect(linesIn(fileOf(view, 'lib/picker.dart')), [
                  [
                    (ReviewLineKind.added, null, 1, 'line 1', draw),
                    (ReviewLineKind.added, null, 2, 'named 2', name),
                    (ReviewLineKind.added, null, 3, 'line 3', draw),
                    (ReviewLineKind.added, null, 4, 'line 4', draw),
                    (ReviewLineKind.added, null, 5, 'line 5', draw),
                  ],
                ]);
              },
            );

            test(
              'then each line of the removed lib/gone.dart names the commit that removed it.',
              () {
                expect(linesIn(fileOf(view, 'lib/gone.dart')), [
                  [
                    (ReviewLineKind.removed, 1, null, 'gone 1', draw),
                    (ReviewLineKind.removed, 2, null, 'gone 2', draw),
                  ],
                ]);
              },
            );

            test(
              'then the renamed docs/new.md has one change with no lines, of the commit that moved it.',
              () {
                final file = fileOf(view, 'docs/new.md');

                expect(
                  [
                    for (final change in file.changes)
                      [change.lines, change.commits],
                  ],
                  [
                    [
                      isEmpty,
                      [draw],
                    ],
                  ],
                );
              },
            );

            test(
              'then its commits come oldest first, each with its files and the changes it wrote lines in.',
              () {
                String changeOf(String path) =>
                    fileOf(view, path).changes.single.id;

                expect(
                  [
                    for (final commit in view.commits)
                      [
                        commit.sha,
                        commit.subject,
                        commit.at,
                        commit.files,
                        commit.changes,
                      ],
                  ],
                  [
                    [
                      draw,
                      'feat: Draw the picker',
                      DateTime.utc(2026, 11, 15, 9),
                      [
                        'docs/new.md',
                        'lib/app.dart',
                        'lib/gone.dart',
                        'lib/model.g.dart',
                        'lib/picker.dart',
                        'lib/src/generated/protocol.dart',
                      ],
                      [
                        changeOf('docs/new.md'),
                        changeOf('lib/app.dart'),
                        changeOf('lib/gone.dart'),
                        changeOf('lib/model.g.dart'),
                        changeOf('lib/picker.dart'),
                        changeOf('lib/src/generated/protocol.dart'),
                      ],
                    ],
                    [
                      name,
                      'fix: Name the picker',
                      DateTime.utc(2026, 11, 15, 9, 30),
                      ['lib/picker.dart'],
                      [changeOf('lib/picker.dart')],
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
      'Given a coordinator\'s chat on the branch "picker", made from main with no commit of its own,',
      () {
        late DecisionWorld world;
        late Teammate first;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          final repository = await gitRepository(name: 'app');
          await gitIn(repository, ['checkout', '-q', '-b', 'picker']);
          first = await world.coordinatorInRepository(repository);
        });

        test(
          'when the app opens its review, '
          'then it is refused until a folder holds a change of its own, and the chat holds no page.',
          () async {
            final refused = await failureOf(
              () => world.reviews.openForChat(first.chatId),
            );
            final pages = await world.pageRowsOf(first);

            expect(
              [refused, pages],
              [
                agentError(
                  AgentErrorKind.invalid,
                  'no folder holds your work yet: a review opens once one you '
                  'started in, wrote in or ran commands in holds a change of '
                  'yours, on a branch of your project\'s repository; what stood '
                  'there before your chat began is its branch\'s: '
                  '`ruddr review open --branch <name>`',
                ),
                isEmpty,
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
