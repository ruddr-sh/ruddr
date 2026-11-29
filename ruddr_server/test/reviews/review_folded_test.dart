import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';

/// A change too long to show whole in a review (S202; the first design's
/// `GENERATED_MAX_LINES`, GitHub's large diffs): past 20,000 changed
/// lines, or 1 MB of its lines' text, it comes folded, with none of its lines,
/// which are read as its fold opens, with the commits that wrote them; it
/// counts as any change, and its code is read once its fold opened. Here
/// the language is sled, served by the tests' fake server.
void main() {
  withServerpod('A change too long to show whole', (sessionBuilder, _) {
    /// Each file's or commit's row of [rows]: its key, its group and how
    /// many of its changes are marked of how many it counts.
    List<(String, ReviewGroup, int?, int?)> rowsOf(List<ReviewRow> rows) => [
      for (final row in rows) (row.key, row.group, row.marked, row.changes),
    ];

    group(
      'Given the review of the branch "bench", in a repository whose commit "feat: Keep the benchmark" makes line 2 of lib/sled.sled call "brake", and adds bench/table.sled of 20,001 lines, the first defining "brake", bench/minified.js of two lines of 600,000 "x" each, bench/accents.txt of two lines of 300,000 "é" each, bench/edge.txt of one line of 999,998 "x", and bench/under.json of 20,000 lines, sled served by the fake server, which logs each call on a document,',
      () {
        final long = 'x' * 600000;
        final accents = 'é' * 300000;
        final edge = 'x' * 999998;
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;
        late String log;
        late String benched;

        /// The documents the server was asked about, each by its path in
        /// the review, from the log's line [from] on.
        List<String> askedFrom(int from) => [
          for (final line in serverLines(log).skip(from))
            if (line.startsWith('asked '))
              if (line.split(' ').last case final uri)
                [
                      'lib/sled.sled',
                      'bench/table.sled',
                    ].where((path) => uri.endsWith('/$path')).firstOrNull ??
                    uri,
        ];

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('bench.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          // As the server wires them: the reviews follow the chats.
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            languages: Languages([sledLanguage(log, logAsks: true)]),
          );
          final repository = await gitRepository(name: 'bench');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/sled.sled': numberedLines(3)},
          );
          benched = await commitChanges(
            repository,
            'feat: Keep the benchmark',
            branch: 'bench',
            at: '2026-11-25T09:00:00Z',
            files: {
              'lib/sled.sled': numberedLines(
                3,
                replaced: {2: '  return brake(1)'},
              ),
              'bench/table.sled': 'fn brake(speed) {\n${numberedLines(20000)}',
              'bench/minified.js': '$long\n$long\n',
              'bench/accents.txt': '$accents\n$accents\n',
              'bench/edge.txt': '$edge\n',
              'bench/under.json': numberedLines(20000),
            },
          );
          coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
        });

        group('when the app reads it,', () {
          late ReviewView view;
          late ReviewState state;

          setUpAll(() async {
            final events = await world.reviewViewing(pageId);
            view = events.first.view!;
            state = events.first.state!;
          });

          test(
            'then bench/accents.txt, bench/minified.js and bench/table.sled come folded, each with one change counting the lines it adds, and bench/edge.txt, its 999,999 bytes of text within the bound, bench/under.json and lib/sled.sled come whole, none with its lines.',
            () {
              expect(
                [
                  for (final file in view.files)
                    [
                      file.path,
                      file.folded,
                      for (final change in file.changes)
                        [
                          change.oldCount,
                          change.newCount,
                          change.added,
                          change.lines.length,
                        ],
                    ],
                ],
                [
                  [
                    'bench/accents.txt',
                    true,
                    [0, 2, 2, 0],
                  ],
                  [
                    'bench/edge.txt',
                    false,
                    [0, 1, 1, 0],
                  ],
                  [
                    'bench/minified.js',
                    true,
                    [0, 2, 2, 0],
                  ],
                  [
                    'bench/table.sled',
                    true,
                    [0, 20001, 20001, 0],
                  ],
                  [
                    'bench/under.json',
                    false,
                    [0, 20000, 20000, 0],
                  ],
                  [
                    'lib/sled.sled',
                    false,
                    [3, 3, 1, 0],
                  ],
                ],
              );
            },
          );

          test(
            'then none of its files is generated code, each file\'s row stands To review with its changes, and its commit\'s row stands To review, uncounted until its lens is read.',
            () {
              expect(
                [
                  [for (final file in view.files) file.generated],
                  rowsOf(state.files),
                  rowsOf(state.commits),
                ],
                [
                  [false, false, false, false, false, false],
                  [
                    ('bench/accents.txt', ReviewGroup.toReview, 0, 1),
                    ('bench/edge.txt', ReviewGroup.toReview, 0, 1),
                    ('bench/minified.js', ReviewGroup.toReview, 0, 1),
                    ('bench/table.sled', ReviewGroup.toReview, 0, 1),
                    ('bench/under.json', ReviewGroup.toReview, 0, 1),
                    ('lib/sled.sled', ReviewGroup.toReview, 0, 1),
                  ],
                  [(view.commits.single.sha, ReviewGroup.toReview, null, null)],
                ],
              );
            },
          );
        });

        group('when the app opens bench/table.sled\'s fold,', () {
          late String id;
          late ReviewChange change;
          late List<String> asked;

          setUpAll(() async {
            final events = await world.reviewViewing(pageId);
            id = events.first.view!.files
                .singleWhere((file) => file.path == 'bench/table.sled')
                .changes
                .single
                .id;
            final from = serverLines(log).length;
            change = (await world.reviews.changes(
              pageId,
              'bench/table.sled',
            ))!.changes.single;
            asked = askedFrom(from);
          });

          test(
            'then its one change comes with its 20,001 added lines, each written by "feat: Keep the benchmark", under the id the view gave it.',
            () {
              expect(
                [
                  change.id,
                  [change.oldCount, change.newCount],
                  change.lines.length,
                  {
                    for (final line in change.lines)
                      (line.kind, line.oldLine, line.commit),
                  },
                  [
                    for (final line in [change.lines.first, change.lines.last])
                      (line.newLine, line.text),
                  ],
                ],
                [
                  id,
                  [0, 20001],
                  20001,
                  {(ReviewLineKind.added, null, benched)},
                  [(1, 'fn brake(speed) {'), (20001, 'line 20000')],
                ],
              );
            },
          );

          test('then the language server is asked nothing of it.', () {
            expect(asked, <String>[]);
          });
        });

        group(
          'when the app shows lib/sled.sled, and bench/table.sled once its fold opened,',
          () {
            late List<ReviewCode> codes;
            late List<String> asked;

            setUpAll(() async {
              await world.reviewViewing(pageId);
              final from = serverLines(log).length;
              await world.reviews.changes(pageId, 'bench/table.sled');
              codes = [
                for (final path in ['lib/sled.sled', 'bench/table.sled'])
                  ?await world.reviews.code(pageId, path),
              ];
              asked = askedFrom(from);
            });

            test(
              'then the code of both comes, bench/table.sled\'s with tokens from its first line to its last.',
              () {
                expect(
                  [
                    for (final code in codes) code.path,
                    [
                      codes.last.newTokens.first.line,
                      codes.last.newTokens.last.line,
                    ],
                  ],
                  [
                    'lib/sled.sled',
                    'bench/table.sled',
                    [1, 20001],
                  ],
                );
              },
            );

            test('then the language server is asked about both.', () {
              expect(asked.toSet(), {'lib/sled.sled', 'bench/table.sled'});
            });
          },
        );

        group(
          'when the app asks where "brake", called on line 2 of lib/sled.sled at the head, is defined,',
          () {
            late List<ReviewPlace> places;

            setUpAll(() async {
              await world.reviewViewing(pageId);
              places = await world.reviews.definition(
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                10,
              );
            });

            test(
              'then it is "brake"\'s name on line 1 of bench/table.sled at the head, a line its change adds.',
              () {
                expect(
                  [
                    for (final place in places)
                      (
                        place.path,
                        place.side,
                        place.line,
                        place.start,
                        place.text,
                        place.changed,
                      ),
                  ],
                  [
                    (
                      'bench/table.sled',
                      ReviewSide.head,
                      1,
                      3,
                      'fn brake(speed) {',
                      true,
                    ),
                  ],
                );
              },
            );
          },
        );

        group('when the app opens bench/minified.js\'s fold,', () {
          late ReviewChange change;

          setUpAll(() async {
            await world.reviewViewing(pageId);
            change = (await world.reviews.changes(
              pageId,
              'bench/minified.js',
            ))!.changes.single;
          });

          test(
            'then its one change comes with its two added lines of 600,000 characters each.',
            () {
              expect(
                [
                  for (final line in change.lines)
                    (line.kind, line.newLine, line.text == long),
                ],
                [
                  (ReviewLineKind.added, 1, true),
                  (ReviewLineKind.added, 2, true),
                ],
              );
            },
          );
        });

        group(
          'when you mark bench/table.sled\'s one change reviewed, and the app reads its commit\'s lens,',
          () {
            late ReviewState state;

            setUpAll(() async {
              final events = await world.reviewViewing(pageId);
              final id = events.first.view!.files
                  .singleWhere((file) => file.path == 'bench/table.sled')
                  .changes
                  .single
                  .id;
              await world.reviews.mark(pageId, [id], marked: true);
              addTearDown(
                () => world.reviews.mark(pageId, [id], marked: false),
              );
              final commit = events.first.view!.commits.single.sha;
              await world.reviews.commitChanges(pageId, [commit]);
              await until(
                () => events.any(
                  (event) => event.state?.commits.single.marked == 1,
                ),
              );
              state = events.lastWhere((event) => event.state != null).state!;
            });

            test(
              'then its row stands Reviewed, its one change marked, and its commit has one of its six changes marked.',
              () {
                expect(
                  [
                    rowsOf(
                      state.files,
                    ).where((row) => row.$1 == 'bench/table.sled').single,
                    rowsOf(state.commits).single.$3,
                  ],
                  [('bench/table.sled', ReviewGroup.reviewed, 1, 1), 1],
                );
              },
            );
          },
        );

        group(
          'when the app reads the review, and then follows the project\'s work,',
          () {
            late WorkRow? row;

            setUpAll(() async {
              await world.reviewViewing(pageId);
              row =
                  rowsHeld(
                        await followingWork(
                          world.reviews.work(world.projectOf(coordinator)),
                        ),
                      ).values
                      .where((row) => row.chatId == coordinator.chatId)
                      .firstOrNull;
            });

            test(
              'then its row counts its six files and the lines they add and remove, the folded ones\' among them.',
              () {
                expect(
                  [row?.files, row?.added, row?.removed],
                  [6, 1 + 20001 + 2 + 2 + 1 + 20000, 1],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "bench", never read, in a repository whose commit "feat: Keep the benchmark" adds bench/table.sled of 20,001 lines and bench/accents.txt of two lines of 300,000 "é" each,',
      () {
        final accents = 'é' * 300000;
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          // As the server wires them: the reviews follow the chats.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'bench');
          await commitChanges(
            repository,
            'chore: Start the benchmark',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'README.md': 'The benchmark.\n'},
          );
          await commitChanges(
            repository,
            'feat: Keep the benchmark',
            branch: 'bench',
            at: '2026-11-25T09:00:00Z',
            files: {
              'bench/table.sled': 'fn brake(speed) {\n${numberedLines(20000)}',
              'bench/accents.txt': '$accents\n$accents\n',
            },
          );
          coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openForChat(coordinator.chatId);
        });

        group('when the app follows the project\'s work,', () {
          late WorkRow? row;

          setUpAll(() async {
            row =
                rowsHeld(
                      await followingWork(
                        world.reviews.work(world.projectOf(coordinator)),
                      ),
                    ).values
                    .where((row) => row.chatId == coordinator.chatId)
                    .firstOrNull;
          });

          test(
            'then its row counts its two files and the 20,003 lines they add.',
            () {
              expect(
                [row?.files, row?.added, row?.removed],
                [2, 20001 + 2, 0],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
