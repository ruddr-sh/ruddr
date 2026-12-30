import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewFoldRow;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileCounts;

import '../support/app.dart' show mouseIn;
import '../support/captures.dart';
import '../support/code_cursor.dart' show caretIn, pathBarIn;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show listRowOf, markShown, reviewCommitOf, treeRowOf, treeShown;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_language_test.dart' show line42, modelAt, openPicker;

// A change too long to show whole in a review (S202): the server sends it
// folded, with none of its lines, and the code draws it with generated
// code's fold, saying how many lines it adds and removes and that they're
// too many to show at once, its box on the fold; a click on the fold asks
// the server for its lines and opens them, and nothing opens it by
// itself. It counts as any change: its file sits in the review's tree as
// any does (round 4's *Files*), its dot until its
// change is marked, its change left counted and its lines on hover, and
// its box marks it, checking the file.

/// A review of the branch "bench" holding [files], in one commit, made up,
/// the changes [marked] names marked; with what its language's server
/// read of its files, [code], by their paths, git's blames of them,
/// [blames], and the symbols Go to finds, [symbols].
FakeBackend benchReview(
  List<ReviewFile> files, {
  Set<String> marked = const {},
  Map<String, ReviewFileCode> code = const {},
  Map<String, CodeBlame> blames = const {},
  List<CodeFound> symbols = const [],
}) {
  var review = reviewInFolders(
    page: ReviewPage.id,
    marked: marked,
    folders: const [
      ReviewFolder(
        key: '',
        name: 'bench',
        branch: 'bench',
        base: ReviewPage.base,
        head: ReviewPage.second,
      ),
    ],
    files: files,
    commits: [
      ReviewCommit(
        sha: ReviewPage.second,
        key: ReviewPage.second,
        subject: 'feat: Keep the benchmark',
        author: 'implementer',
        at: DateTime.utc(2026, 11, 25, 9),
        changes: [
          for (final file in files)
            for (final change in file.changes) change.id,
        ],
      ),
    ],
  );
  for (final MapEntry(key: path, value: read) in code.entries) {
    review = review.withCode(path, read);
  }
  return ReviewPage.backend(review: review, blames: blames, symbols: symbols);
}

/// Lines of [kind] reading [texts], numbered from 1.
List<ReviewLine> linesOf(ReviewLineKind kind, List<String> texts) => [
  for (final (at, text) in texts.indexed)
    ReviewLine(
      kind: kind,
      oldLine: kind == ReviewLineKind.removed ? at + 1 : null,
      newLine: kind == ReviewLineKind.added ? at + 1 : null,
      text: text,
    ),
];

/// The divider of results.json, its 3 lines folded.
Finder get resultsDivider => inReviewCode(
  find.bySemanticsLabel('3 lines added, too many to show at once'),
);

void main() {
  readsSemantics();

  group(
    'Given the review of the branch "bench", nothing marked, whose files are bench/results.json, folded as too long to show whole, its one change adding the 3 lines "{", "  \\"runs\\": 3" and "}", and lib/bench.dart, adding "void bench() {}",',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = benchReview([
          ReviewFile(
            path: 'bench/results.json',
            folded: true,
            changes: [
              ReviewChange(
                id: 'r1',
                commits: const [ReviewPage.second],
                lines: linesOf(ReviewLineKind.added, ['{', '  "runs": 3', '}']),
              ),
            ],
          ),
          ReviewFile(
            path: 'lib/bench.dart',
            changes: [
              ReviewChange(
                id: 'b1',
                commits: const [ReviewPage.second],
                lines: linesOf(ReviewLineKind.added, ['void bench() {}']),
              ),
            ],
          ),
        ]);
      });

      testWidgets(
        'when its review opens given the window, '
        'then the code shows results.json folded into one divider, saying its 3 lines added are too many to show at once, none of them asked of the server.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [codeShown(tester), backend.reviewChangesRead],
            [
              ['3 lines added, too many to show at once'],
              <String>[],
            ],
          );
        },
      );

      testWidgets(
        'when its review opens given the window, '
        "then its tree holds results.json under bench, beside bench.dart under lib, results.json's dot shown and its row counting its 1 change left.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            [
              treeShown(tester),
              markShown(tester, 'results.json'),
              listRowOf(tester, 'results.json'),
            ],
            [
              ['bench', '  results.json', 'lib', '  bench.dart'],
              'dot',
              ['results.json', '1'],
            ],
          );
        },
      );

      testWidgets(
        "when its review opens given the window and the pointer rests on results.json's row, where its count stands, "
        'then its 1 change left gives its place to the 3 lines it adds.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final mouse = await mouseIn(tester);

          await mouse.moveTo(
            tester.getCenter(
              find.descendant(
                of: treeRowOf('results.json'),
                matching: find.byType(ReviewFileCounts),
              ),
            ),
          );
          await letPageSettle(tester);

          expect(listRowOf(tester, 'results.json'), ['results.json', '+3 −0']);
        },
      );

      testWidgets(
        'when its review opens given the window, '
        'then the backend is told results.json is shown with its fold closed.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            {
              for (final shown in backend.reviewFilesShown)
                if (shown.contains('bench/results.json')) shown,
            },
            {'${ReviewPage.id.value} bench/results.json'},
          );
        },
      );

      testWidgets(
        'when its review opens given the window and its divider is clicked, '
        'then the backend is told results.json is shown with its fold opened, its lines read.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(resultsDivider);
          await letPageSettle(tester);

          expect(
            backend.reviewFilesShown,
            contains('${ReviewPage.id.value} bench/results.json opened'),
          );
        },
      );

      testWidgets(
        'when its review opens given the window and its divider is clicked, '
        'then its lines are asked of the server, and the code shows its 3 lines in its place.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(resultsDivider);
          await letPageSettle(tester);

          expect(
            [backend.reviewChangesRead, codeShown(tester)],
            [
              ['bench/results.json'],
              ['1 + {', '2 +   "runs": 3', '3 + }'],
            ],
          );
        },
      );

      testWidgets(
        'when its review opens given the window and its divider\'s box is clicked, '
        "then its one change is marked, and results.json's row shows its green check with no change left, bench.dart's its dot and its 1.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(
            inReviewCode(find.bySemanticsLabel('Mark reviewed')),
          );
          await letPageSettle(tester);

          expect(
            [
              [for (final mark in backend.reviewMarks) mark.changes],
              [
                markShown(tester, 'results.json'),
                listRowOf(tester, 'results.json'),
              ],
              [
                markShown(tester, 'bench.dart'),
                listRowOf(tester, 'bench.dart'),
              ],
            ],
            [
              [
                ['r1'],
              ],
              [
                'green check',
                ['results.json'],
              ],
              [
                'dot',
                ['bench.dart', '1'],
              ],
            ],
          );
        },
      );

      testWidgets(
        "when its list goes to Commits and its commit's changes are made the lens from History, "
        'then results.json\'s divider has its box as big as bench.dart\'s line\'s, in the same column.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await reviewCommitOf(tester, 'Keep the benchmark');

          final boxes = inReviewCode(find.bySemanticsLabel('Mark reviewed'));
          final divider = tester.getRect(boxes.at(0));
          final line = tester.getRect(boxes.at(1));
          expect(
            [boxes.evaluate().length, divider.size, divider.center.dx],
            [2, line.size, line.center.dx],
          );
        },
      );

      testWidgets(
        'when the light theme is on, its review opens given the window and the window is captured, '
        'then the capture shows results.json\'s divider alone in the code.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await captureWindow(tester, 'review-folded-file.light');

          expect(codeShown(tester), [
            '3 lines added, too many to show at once',
          ]);
        },
      );

      testWidgets(
        'when the dark theme is on, its review opens given the window and the window is captured, '
        'then the capture shows results.json\'s divider alone in the code.',
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await captureWindow(tester, 'review-folded-file.dark');

          expect(codeShown(tester), [
            '3 lines added, too many to show at once',
          ]);
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench", whose commit "feat: Keep the benchmark" adds a/first.dart\'s line, then one line in each of b/f1.dart to b/f20.dart, all 20 marked, then c/results.json, folded as too long to show whole, its one change adding 3 lines,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = benchReview(
          [
            ReviewFile(
              path: 'a/first.dart',
              changes: [
                ReviewChange(
                  id: 'a1',
                  commits: const [ReviewPage.second],
                  lines: linesOf(ReviewLineKind.added, ['final first = 1;']),
                ),
              ],
            ),
            for (var at = 1; at <= 20; at++)
              ReviewFile(
                path: 'b/f$at.dart',
                changes: [
                  ReviewChange(
                    id: 'f$at',
                    commits: const [ReviewPage.second],
                    lines: linesOf(ReviewLineKind.added, ['final f$at = $at;']),
                  ),
                ],
              ),
            ReviewFile(
              path: 'c/results.json',
              folded: true,
              changes: [
                ReviewChange(
                  id: 'r1',
                  commits: const [ReviewPage.second],
                  lines: linesOf(ReviewLineKind.added, [
                    '{',
                    '  "runs": 3',
                    '}',
                  ]),
                ),
              ],
            ),
          ],
          marked: {for (var at = 1; at <= 20; at++) 'f$at'},
        );
      });

      testWidgets(
        "when its list goes to Commits, its commit's changes are made the lens from History, the code is clicked on first.dart's line and Space is pressed, "
        'then first.dart\'s change is marked, and the code goes on to results.json\'s divider, which stands in view.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await reviewCommitOf(tester, 'Keep the benchmark');
          await tester.tap(inReviewCode(find.text('final first = 1;')));
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await letPageSettle(tester);

          final code = tester.getRect(reviewCode);
          final divider = resultsDivider.evaluate().isEmpty
              ? null
              : tester.getRect(resultsDivider);
          expect(
            [
              [for (final mark in backend.reviewMarks) mark.changes],
              divider != null &&
                  divider.top >= code.top &&
                  divider.bottom <= code.bottom,
            ],
            [
              [
                ['a1'],
              ],
              true,
            ],
          );
        },
      );

      testWidgets(
        "when its list goes to Commits, its commit's changes are made the lens from History, the code is clicked on first.dart's line and Space is pressed, "
        "then results.json's box on its divider wears the accent's ring, the change in front of you (review-r5 v2).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await reviewCommitOf(tester, 'Keep the benchmark');
          await tester.tap(inReviewCode(find.text('final first = 1;')));
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await letPageSettle(tester);

          final ring = boxRingOn(
            tester,
            inReviewCode(
              find.byWidgetPredicate(
                (widget) =>
                    widget is ReviewFoldRow &&
                    widget.fold.file.path == 'c/results.json',
              ),
            ),
          );
          expect(
            (edge: ring.edge, halo: ring.halo > 0),
            (edge: true, halo: true),
          );
        },
      );
    },
  );

  group(
    'Given the picker\'s review, its code shown, and lib/large.dart, added whole and folded as too long to show whole, whose one change adds "final model = 1;" as its first line, where the language says model on the picker\'s line 42 is defined,',
    () {
      const target = 'lib/large.dart';
      const definition = 'final model = 1;';
      late FakeBackend backend;

      setUp(() {
        final original = ReviewPage.reviewOf();
        backend = ReviewPage.backend(
          review: Review(
            page: ReviewPage.id,
            branch: original.branch,
            baseBranch: original.baseBranch,
            base: original.base,
            head: original.head,
            files: [
              ...original.files,
              ReviewFile(
                path: target,
                status: ReviewFileStatus.added,
                folded: true,
                changes: [
                  ReviewChange(
                    id: 'large',
                    commits: const [ReviewPage.second],
                    lines: linesOf(ReviewLineKind.added, [definition]),
                  ),
                ],
              ),
            ],
            commits: original.commits,
            state: original.state,
          ).withCode(ReviewPage.picker, ReviewPage.pickerCode),
          files: const {
            (ReviewPage.id, target, CodeSide.head): [definition],
          },
          definitions: {
            modelAt: [
              (
                path: target,
                side: CodeSide.head,
                line: 1,
                start: 6,
                length: 5,
                text: definition,
              ),
            ],
          },
        );
      });

      testWidgets('when model on line 42 is clicked with Ctrl held, '
          'then its definition offers to go to it in this diff.', (
        tester,
      ) async {
        await openPicker(tester, backend);

        await ctrlClickWord(tester, line42, 'model');

        expect(
          find.descendant(
            of: theDefinition,
            matching: find.bySemanticsLabel('Go to it in this diff'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and Go to it in this diff is clicked, '
        'then large.dart\'s lines are read, and the code shows its first line in sight.',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Go to it in this diff'),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              backend.reviewChangesRead,
              codeLine(definition).evaluate().isNotEmpty &&
                  tester
                      .getRect(reviewCode)
                      .contains(tester.getCenter(codeLine(definition))),
            ],
            [
              [target],
              true,
            ],
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and its definition\'s Open file clicked, '
        'then large.dart\'s lines are read, and the cursor stands on model on its first line (A689).',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Open file'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              read: backend.reviewChangesRead.join(' '),
              cursor: caretIn(tester, reviewCode),
            ),
            (
              read: target,
              cursor: (line: definition, offset: definition.indexOf('model')),
            ),
          );
        },
      );
    },
  );

  group(
    'Given the picker\'s review, its code shown, and lib/large.dart, changed and folded as too long to show whole, whose one change adds "final another = 42;" as its line 501, where the language says model on the picker\'s line 42 is defined on its line 1, above that change,',
    () {
      const target = 'lib/large.dart';
      const definition = 'final model = 1;';
      late FakeBackend backend;

      setUp(() {
        final original = ReviewPage.reviewOf();
        backend = ReviewPage.backend(
          review: Review(
            page: ReviewPage.id,
            branch: original.branch,
            baseBranch: original.baseBranch,
            base: original.base,
            head: original.head,
            files: [
              ...original.files,
              const ReviewFile(
                path: target,
                folded: true,
                changes: [
                  ReviewChange(
                    id: 'large',
                    commits: [ReviewPage.second],
                    lines: [
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 501,
                        text: 'final another = 42;',
                      ),
                    ],
                  ),
                ],
              ),
            ],
            commits: original.commits,
            state: original.state,
          ).withCode(ReviewPage.picker, ReviewPage.pickerCode),
          files: const {
            (ReviewPage.id, target, CodeSide.head): [definition],
          },
          definitions: {
            modelAt: [
              (
                path: target,
                side: CodeSide.head,
                line: 1,
                start: 6,
                length: 5,
                text: definition,
              ),
            ],
          },
        );
      });

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, '
        'then its definition offers to open the file, and not to go to it in this diff.',
        (tester) async {
          await openPicker(tester, backend);

          await ctrlClickWord(tester, line42, 'model');

          expect(
            [
              for (final label in ['Open file', 'Go to it in this diff'])
                find
                    .descendant(
                      of: theDefinition,
                      matching: find.bySemanticsLabel(label),
                    )
                    .evaluate()
                    .length,
            ],
            [1, 0],
          );
        },
      );

      testWidgets(
        'when model on line 42 is clicked with Ctrl held, and its definition\'s Open file clicked, '
        'then large.dart opens at its change, still folded, the cursor nowhere in it (A689).',
        (tester) async {
          await openPicker(tester, backend);
          await ctrlClickWord(tester, line42, 'model');

          await tester.tap(
            find.descendant(
              of: theDefinition,
              matching: find.bySemanticsLabel('Open file'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              file: pathBarIn(tester).join('/'),
              read: backend.reviewChangesRead.join(' '),
              cursor: caretIn(tester, reviewCode),
            ),
            (file: target, read: '', cursor: null),
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench" whose one file is bench/results.json, folded as too long to show whole, its one change removing 1,200 lines and adding 80,780,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = benchReview([
          ReviewFile(
            path: 'bench/results.json',
            folded: true,
            changes: [
              ReviewChange(
                id: 'r1',
                commits: const [ReviewPage.second],
                lines: [
                  ...linesOf(ReviewLineKind.removed, [
                    for (var at = 1; at <= 1200; at++) '"run $at"',
                  ]),
                  ...linesOf(ReviewLineKind.added, [
                    for (var at = 1; at <= 80780; at++) '"run $at"',
                  ]),
                ],
              ),
            ],
          ),
        ]);
      });

      testWidgets(
        'when its review opens given the window, '
        'then its divider says its 80,780 lines added and 1,200 removed are too many to show at once.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(codeShown(tester), [
            '80,780 lines added, 1,200 removed, too many to show at once',
          ]);
        },
      );
    },
  );
}
