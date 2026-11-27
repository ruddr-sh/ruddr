import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show codeViewsBeyond;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/bench_json.dart';
import '../support/code_cursor.dart' show blameOn, caretIn, clickWord;
import '../support/files_fixtures.dart';
import '../support/go_to.dart';
import '../support/keys.dart';
import '../support/motion.dart' show midMotion;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode;
import 'review_long_captures_test.dart' show showDiffIn, thousandRemoved;
import 'review_folded_test.dart' show benchReview, linesOf;

// A long change opens in the review without stopping the app (A163): a
// folded file's lines growing open from its divider stand as no more rows
// than the code's view shows while they move, the rest of them standing
// once they settle; a change's removed lines folding away as it's marked,
// or opening back with show diff, as rows of their own only within a few
// views of the code's, wherever it shows them, the rest of them as a few
// rows each side as tall as they stand. On the bench's 80,781 lines of
// made-up JSON, in the shape of the one the owner opened. Go to reaches
// its lines once they're open, and the same file opens in Files.

/// Where the bench's results stand in the review and in herdr's Files.
const _path = 'benchmark/results/sync.json';

/// The bench's results' one change, its lines of [kind].
ReviewChange _benchChange(ReviewLineKind kind) => ReviewChange(
  id: 'j1',
  oldStart: kind == ReviewLineKind.removed ? 1 : 0,
  oldCount: kind == ReviewLineKind.removed ? BenchJson.count : 0,
  newStart: kind == ReviewLineKind.added ? 1 : 0,
  newCount: kind == ReviewLineKind.added ? BenchJson.count : 0,
  commits: const [ReviewPage.second],
  lines: linesOf(kind, BenchJson.lines),
);

/// Who wrote each of the bench's lines, as git blames them.
final _blame = CodeBlame(
  path: _path,
  head: ReviewPage.second,
  commits: [
    CodeBlameCommit(
      sha: ReviewPage.second,
      author: 'Robin Vale',
      at: DateTime(2026, 9, 20, 10, 15),
      subject: 'feat: Keep the benchmark',
    ),
  ],
  lines: List.filled(BenchJson.count, 0),
);

/// The last sample's `sample`, as Go to finds it in the repository.
final CodeFound _lastSample = (
  name: 'sample',
  kind: 16,
  container: '5254',
  place: (
    place: (
      path: _path,
      side: CodeSide.head,
      line: BenchJson.lastSampleLine,
      start: BenchJson.lastSample.indexOf('sample'),
      length: 'sample'.length,
      text: BenchJson.lastSample,
    ),
    changed: true,
    generated: false,
  ),
);

/// Starts the app on [backend]'s review given the window, the bench's
/// colours read by its grammar first.
Future<void> openBench(WidgetTester tester, FakeBackend backend) async {
  await readJsonColours(tester, BenchJson.text);
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
}

/// The bench's divider, folded, its 80,781 lines added or removed.
Finder get addedDivider => inReviewCode(
  find.bySemanticsLabel('80,781 lines added, too many to show at once'),
);
Finder get removedDivider => inReviewCode(
  find.bySemanticsLabel('80,781 lines removed, too many to show at once'),
);

/// How many rows the views of a change's removed lines that fold as rows
/// of their own hold: the code's and [codeViewsBeyond] more each side,
/// [holds] each, the list's cache past each standing for the few rows the
/// lines past them stand as.
int foldsAsRows(int holds) => (1 + 2 * codeViewsBeyond) * holds;

void main() {
  group(
    "Given the review of the branch \"bench\" given the window, its one file benchmark/results/sync.json added, its 80,781 lines folded as too long to show whole, its symbols read by its language's server, one for each property, git blaming it, Go to finding its last sample's sample, and its colours read by its grammar,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = benchReview(
          [
            ReviewFile(
              path: _path,
              status: ReviewFileStatus.added,
              folded: true,
              changes: [_benchChange(ReviewLineKind.added)],
            ),
          ],
          code: {_path: ReviewFileCode(headSymbols: BenchJson.symbols)},
          blames: {_path: _blame},
          symbols: [_lastSample],
        ),
      );

      testWidgets(
        'when its divider is clicked and its lines grow open, frame by frame, '
        "then they stand open in its place, and no frame of it left the view blank anywhere or built more rows than its view and the list's cache past it hold.",
        (tester) async {
          await openBench(tester, backend);

          await tester.tap(addedDivider);
          final worst = await codeAsItMoves(tester);

          expect(
            (addedDivider.evaluate().length, codeLine('{').evaluate().length),
            (0, 1),
          );
          expect(worst.blank, 0);
          expect(worst.built, lessThanOrEqualTo(codeRowsBuilt(tester).holds));
        },
      );

      testWidgets('when its divider is clicked and its lines settle, '
          'then its first three lines show.', (tester) async {
        await openBench(tester, backend);

        await tester.tap(addedDivider);
        await letPageSettle(tester);

        expect(
          [
            for (final line in ['{', BenchJson.line2, '  "results": {'])
              codeLine(line).evaluate().length,
          ],
          [1, 1, 1],
        );
      });

      testWidgets(
        'when its divider is clicked, its lines settle and the code is taken to its foot, '
        'then its last line shows there, line 80,781.',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(addedDivider);
          await letPageSettle(tester);

          await takeCodeToFoot(tester);

          expect(codeShown(tester).last, '80781 + }');
        },
      );

      testWidgets(
        'when its divider is clicked, its lines settle and a click puts the cursor on line 2, '
        'then its line ends with its author, its date and its subject.',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(addedDivider);
          await letPageSettle(tester);

          await clickWord(tester, reviewCode, BenchJson.line2, 'benchmark');

          expect(
            blameOn(tester, reviewCode, BenchJson.line2),
            'Robin Vale · Sep 20 · feat: Keep the benchmark',
          );
        },
      );

      testWidgets(
        'when its divider is clicked, its lines settle, a click puts the cursor on line 2, and Go to takes it to the last sample\'s sample, '
        'then the cursor stands on that sample in the code, on line 80,770.',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(addedDivider);
          await letPageSettle(tester);

          await clickWord(tester, reviewCode, BenchJson.line2, 'benchmark');
          await pressCtrlK(tester);
          await typeInGoTo(tester, 'sample');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(caretIn(tester, reviewCode), (
            line: BenchJson.lastSample,
            offset: BenchJson.lastSample.indexOf('sample'),
          ));
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench" given the window, its one file benchmark/results/sync.json removed, its 80,781 lines folded as too long to show whole and its colours read by its grammar,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = benchReview([
          ReviewFile(
            path: _path,
            status: ReviewFileStatus.removed,
            folded: true,
            changes: [_benchChange(ReviewLineKind.removed)],
          ),
        ]),
      );

      testWidgets(
        'when its divider is clicked, its lines settle, and its box is clicked and its lines fold away, frame by frame, '
        'then they stand folded into one row, its 80,781 removed lines reviewed, and no frame of it left the view blank anywhere or built more rows than the views of them that fold as rows hold.',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(removedDivider);
          await letPageSettle(tester);

          await tester.tap(boxOn('{'));
          final worst = await codeAsItMoves(tester);

          expect(codeShown(tester), [
            '80,781 removed lines, reviewed show diff',
          ]);
          expect(worst.blank, 0);
          expect(
            worst.built,
            lessThanOrEqualTo(foldsAsRows(codeRowsBuilt(tester).holds)),
          );
        },
      );

      testWidgets(
        'when its divider is clicked, its lines settle, the code is taken to its foot, and Mark file reviewed is clicked and its lines are midway folding away, '
        "then its last line still shows at the code's foot, line 80,781, folding where it stood.",
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(removedDivider);
          await letPageSettle(tester);
          await takeCodeToFoot(tester);

          await tester.tap(find.widgetWithText(Button, 'Mark file reviewed'));
          await tester.pump();
          await tester.pump(midMotion);

          expect(codeShown(tester).last, '80781 − }');
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench" given the window, its one file benchmark/results/sync.json removed, its 80,781 lines folded as too long to show whole, its change marked and its colours read by its grammar,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = benchReview(
          [
            ReviewFile(
              path: _path,
              status: ReviewFileStatus.removed,
              folded: true,
              changes: [_benchChange(ReviewLineKind.removed)],
            ),
          ],
          marked: {'j1'},
        ),
      );

      testWidgets(
        'when its divider is clicked, its lines settle, and show diff is clicked and its lines open back, frame by frame, '
        'then they stand open again from its first, and no frame of it left the view blank anywhere or built more rows than the views of them that fold as rows hold.',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(removedDivider);
          await letPageSettle(tester);

          await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
          final worst = await codeAsItMoves(tester);

          expect(codeShown(tester).first, startsWith('1 − {'));
          expect(worst.blank, 0);
          expect(
            worst.built,
            lessThanOrEqualTo(foldsAsRows(codeRowsBuilt(tester).holds)),
          );
        },
      );

      testWidgets(
        'when its divider is clicked, its lines settle, and show diff is clicked, its lines settle again and the code is taken to its foot, '
        'then its last line shows there, line 80,781.',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(removedDivider);
          await letPageSettle(tester);

          await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
          await letPageSettle(tester);
          await takeCodeToFoot(tester);

          expect(codeShown(tester).last, '80781 − }');
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench" given the window, its one file bench/results.txt removed whole, its 1,000 lines reviewed,',
    () {
      late FakeBackend backend;

      setUp(() => backend = thousandRemoved());

      testWidgets(
        'when show diff is clicked and its lines open back, frame by frame, '
        'then they stand open again from its first, and no frame of it left the view blank anywhere or built more rows than the views of them that fold as rows hold.',
        (tester) async {
          await showDiffIn(tester, backend);
          final worst = await codeAsItMoves(tester);

          expect(codeShown(tester).first, startsWith('1 − removed line 1'));
          expect(worst.blank, 0);
          expect(
            worst.built,
            lessThanOrEqualTo(foldsAsRows(codeRowsBuilt(tester).holds)),
          );
        },
      );
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop, its worktree holding benchmark/results/sync.json, the bench's 80,781 lines, and its colours read by its grammar, "
    'when the file opens, '
    'then its first lines show.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [CodeFiles.inLanguage('json', _path, BenchJson.text)],
        tokens: const {},
      );
      await readJsonColours(tester, BenchJson.text);
      await startOnHerdr(tester, backend);
      await openCode(tester);
      await showFiles(tester);

      await openFileInFiles(tester, _path);

      expect(
        [
          for (final line in ['{', BenchJson.line2, '  "results": {'])
            filesLineText(line).evaluate().length,
        ],
        [1, 1, 1],
      );
    },
  );
}
