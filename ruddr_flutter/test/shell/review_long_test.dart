import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ScrollPosition, TextScaler;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/code_layout.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart'
    show filesPlaceProvider;
import 'package:ruddr_flutter/src/shell/code_wrap.dart'
    show CodeSideways, CodeWrap, codeAdvanceOf, lineRowsOf;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show
        CodeLine,
        RenderCodeLine,
        codeMeasureStyle,
        codeFoot,
        codeLineHeight,
        codeScale,
        codeTop,
        codeViewsBeyond;
import 'package:ruddr_flutter/src/theme/tokens.dart' show Fonts;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/bench_json.dart';
import '../support/calls.dart' show containerOf;
import '../support/code_cursor.dart' show blameOn, caretIn, clickWord;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/go_to.dart';
import '../support/keys.dart';
import '../support/motion.dart' show midMotion;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_wrap_test.dart' show wrapButton;
import 'files_test.dart' show showKestrelFiles;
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
//
// And only its lines within a few views of the code's measure how they
// wrap (A164), as it opens and as it scrolls, in the review and in Files:
// the rest stand as many rows as their length takes, its scroll reaching
// as far as its lines do, and the cursor, Go to and the scopes kept over
// the code read its far lines as its near ones.

/// Where the bench's results stand in the review and in kestrel's Files.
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
  readsSemantics();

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
        'then its line ends with its author, its date and its subject (review-r5 v2).',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(addedDivider);
          await letPageSettle(tester);

          await clickWord(tester, reviewCode, BenchJson.line2, 'benchmark');

          expect(
            blameOn(tester, reviewCode, BenchJson.line2),
            'Robin Vale (Sep 20) • feat: Keep the benchmark',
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

      testWidgets(
        'when its divider is clicked and its lines settle, '
        "then the code measured no more of its lines than the views around its own hold.",
        (tester) async {
          await openBench(tester, backend);

          await tester.tap(addedDivider);
          await letPageSettle(tester);

          expect(
            codeLayoutIn(tester, reviewCode).linesMeasured,
            lessThanOrEqualTo(codeWindowLines(tester, reviewCode)),
          );
        },
      );

      testWidgets(
        'when its divider is clicked, its lines settle and the code is scrolled down a view at a time, ten times, '
        "then no scroll measured more of its lines than the views around the code's own hold.",
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(addedDivider);
          await letPageSettle(tester);

          final most = await codeMeasuredByViews(tester, reviewCode, 10);

          expect(most, lessThanOrEqualTo(codeWindowLines(tester, reviewCode)));
        },
      );

      testWidgets(
        'when its divider is clicked, its lines settle and the code is taken to its foot, '
        "then going there measured no more of its lines than the views around the code's own hold.",
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(addedDivider);
          await letPageSettle(tester);
          final before = codeLayoutIn(tester, reviewCode).linesMeasured;

          await takeCodeToFoot(tester);
          final measured =
              codeLayoutIn(tester, reviewCode).linesMeasured - before;

          expect(
            measured,
            lessThanOrEqualTo(codeWindowLines(tester, reviewCode)),
          );
        },
      );

      testWidgets(
        "when its divider is clicked, its lines settle, the code is taken to its foot, a click puts the cursor on the last sample's sample, and the cursor goes up a line, "
        'then it stands on line 80,769, as far along it.',
        (tester) async {
          await openBench(tester, backend);
          await tester.tap(addedDivider);
          await letPageSettle(tester);
          await takeCodeToFoot(tester);
          await clickWord(tester, reviewCode, BenchJson.lastSample, 'sample');
          final clicked = caretIn(tester, reviewCode);

          await pressKey(tester, LogicalKeyboardKey.arrowUp);
          await letPageSettle(tester);

          expect(caretIn(tester, reviewCode), (
            line: BenchJson.lines[BenchJson.lastSampleLine - 2],
            offset: clicked?.offset,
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

  group(
    "Given kestrel's Files on the desktop, its worktree holding benchmark/results/sync.json, the bench's 80,781 lines, and its colours read by its grammar,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [CodeFiles.inLanguage('json', _path, BenchJson.text)],
          tokens: const {},
        ),
      );

      testWidgets('when the file opens, '
          'then its first lines show.', (tester) async {
        await _showFiles(tester, backend);

        await openFileInFiles(tester, _path);

        expect(
          [
            for (final line in ['{', BenchJson.line2, '  "results": {'])
              filesLineText(line).evaluate().length,
          ],
          [1, 1, 1],
        );
      });

      testWidgets(
        'when the file opens, '
        "then its code measured no more of its lines than the views around the code's own hold.",
        (tester) async {
          await _showFiles(tester, backend);

          await openFileInFiles(tester, _path);

          expect(
            codeLayoutIn(tester, filesCode).linesMeasured,
            lessThanOrEqualTo(codeWindowLines(tester, filesCode)),
          );
        },
      );

      testWidgets(
        'when the file opens and its code is scrolled down a view at a time, ten times, '
        "then no scroll measured more of its lines than the views around the code's own hold.",
        (tester) async {
          await _showFiles(tester, backend);
          await openFileInFiles(tester, _path);

          final most = await codeMeasuredByViews(tester, filesCode, 10);

          expect(most, lessThanOrEqualTo(codeWindowLines(tester, filesCode)));
        },
      );

      testWidgets(
        'when the file opens and its code is taken to its foot, '
        "then going there measured no more of its lines than the views around the code's own hold.",
        (tester) async {
          await _showFiles(tester, backend);
          await openFileInFiles(tester, _path);
          final before = codeLayoutIn(tester, filesCode).linesMeasured;

          await takeCodeInToFoot(tester, filesCode);
          final measured =
              codeLayoutIn(tester, filesCode).linesMeasured - before;

          expect(
            measured,
            lessThanOrEqualTo(codeWindowLines(tester, filesCode)),
          );
        },
      );

      testWidgets(
        'when the file opens, '
        'then its code scrolls as far as its 80,781 lines stand, each as many rows as it wraps into, with the room over and under them.',
        (tester) async {
          await _showFiles(tester, backend);

          await openFileInFiles(tester, _path);

          final wrap = codeLayoutIn(tester, filesCode).wrap;
          final rows = BenchJson.lines.fold(
            0,
            (rows, line) => rows + lineRowsOf(line, wrap).count,
          );
          final scroll = codeScrollIn(tester, filesCode);
          expect(
            codeFootIn(tester, filesCode) + scroll.viewportDimension,
            closeTo(codeTop + rows * codeLineHeight + codeFoot, 0.01),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, its worktree holding a file whose 1,001st line, past a thousand short ones, is a comment of 500 accents, each an e and its combining accent,",
    () {
      const path = 'ruddr_server/lib/src/hc/accented.dart';
      final accents = '// ${'e\u0301' * 500}';
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            CodeFiles.dart(
              path,
              [...List.filled(1000, '// short'), accents].join('\n'),
            ),
          ],
        ),
      );

      testWidgets(
        'when the file opens and Wrap is turned off, '
        "then its code doesn't scroll sideways, the short lines near its view whole in it.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, path);

          await tester.tap(wrapButton);
          await letPageSettle(tester);

          expect(_sideways(tester).maxScrollExtent, 0);
        },
      );

      testWidgets(
        'when the file opens, Wrap is turned off and its code is taken to its foot, '
        'then its code scrolls sideways as far as that line stands measured.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, path);
          await tester.tap(wrapButton);
          await letPageSettle(tester);

          await takeCodeInToFoot(tester, filesCode);

          final (reach, line) = _sidewaysReach(tester, accents);
          expect(reach, closeTo(line, 0.01));
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop, its worktree holding a file whose last line, past a thousand short ones, follows 35 lines indented 40 spaces, each of twelve long names, which wrap earlier than their length says,",
    () {
      const path = 'ruddr_server/lib/src/hc/indented.dart';
      const last = '// Last line';
      final names =
          '${' ' * 40}${List.filled(12, 'someNestedConfigurationPropertyWithALongQualifiedName,').join(' ')}';
      final lines = [
        ...List.filled(1000, '// short'),
        ...List.filled(35, names),
        last,
      ];
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [CodeFiles.dart(path, lines.join('\n'))],
        ),
      );

      testWidgets(
        'when the file opens and Files goes to its last line, as a symbol there does, '
        'then that line is in view.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openFileInFiles(tester, path);

          containerOf(tester)
              .read(
                filesPlaceProvider((
                  project: Projects.kestrel.id,
                  chat: null,
                )).notifier,
              )
              .openFile(path, line: lines.length);
          await letPageSettle(tester);

          expect(filesLineText(last).hitTestable(), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench" given the window, its one file bench/indented.txt added in two changes, its first a thousand short lines then 35 indented 40 spaces, each of twelve long names, which wrap earlier than their length says, its second its last line,',
    () {
      const last = '// Last line';
      final names =
          '${' ' * 40}${List.filled(12, 'someNestedConfigurationPropertyWithALongQualifiedName,').join(' ')}';
      late FakeBackend backend;

      setUp(
        () => backend = benchReview([
          ReviewFile(
            path: 'bench/indented.txt',
            status: ReviewFileStatus.added,
            changes: [
              ReviewChange(
                id: 'names',
                newStart: 1,
                newCount: 1035,
                commits: const [ReviewPage.second],
                lines: linesOf(ReviewLineKind.added, [
                  for (var n = 1; n <= 1000; n++) '// line $n',
                  ...List.filled(35, names),
                ]),
              ),
              const ReviewChange(
                id: 'last',
                newStart: 1036,
                newCount: 1,
                commits: [ReviewPage.second],
                lines: [
                  ReviewLine(
                    kind: ReviewLineKind.added,
                    newLine: 1036,
                    text: last,
                  ),
                ],
              ),
            ],
          ),
        ]),
      );

      testWidgets(
        'when the code is clicked on its first line and Space is pressed, '
        'then the code goes on to its last line, which is in view.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await letPageSettle(tester);
          await tester.tap(inReviewCode(lineTextReading('// line 1')));
          await tester.pump();

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await letPageSettle(tester);

          expect(
            inReviewCode(lineTextReading(last)).hitTestable(),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review of the branch "bench" given the window, its one file bench/settings.txt with two changes twenty lines apart, a thousand removed lines and 35 indented ones that wrap earlier than their length says, then 600 added lines, '
    'when the code is clicked on the first removed line and Space is pressed, '
    'then the removal is marked and the code goes on to the next change, in view once the removed rows fold away.',
    (tester) async {
      const removed = '// obsolete setting 1';
      const target = '// Next change starts here';
      final names =
          '${' ' * 40}${List.filled(12, 'someNestedConfigurationPropertyWithALongQualifiedName,').join(' ')}';
      final prior = [
        for (var n = 1; n <= 1000; n++) '// obsolete setting $n',
        ...List.filled(35, names),
      ];
      final next = [target, for (var n = 2; n <= 600; n++) '// new setting $n'];
      final backend = benchReview([
        ReviewFile(
          path: 'bench/settings.txt',
          changes: [
            ReviewChange(
              id: 'deleted',
              oldStart: 1,
              oldCount: prior.length + 3,
              newStart: 1,
              newCount: 3,
              commits: const [ReviewPage.second],
              lines: [
                ...linesOf(ReviewLineKind.removed, prior),
                for (var line = 1; line <= 3; line++)
                  ReviewLine(
                    kind: ReviewLineKind.context,
                    oldLine: prior.length + line,
                    newLine: line,
                    text: '// retained setting $line',
                  ),
              ],
            ),
            ReviewChange(
              id: 'next',
              oldStart: prior.length + 18,
              oldCount: 3,
              newStart: 18,
              newCount: next.length + 3,
              commits: const [ReviewPage.second],
              lines: [
                for (var line = 18; line <= 20; line++)
                  ReviewLine(
                    kind: ReviewLineKind.context,
                    oldLine: prior.length + line,
                    newLine: line,
                    text: '// retained setting $line',
                  ),
                for (final (index, text) in next.indexed)
                  ReviewLine(
                    kind: ReviewLineKind.added,
                    newLine: 21 + index,
                    text: text,
                  ),
              ],
            ),
          ],
        ),
      ]);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await letPageSettle(tester);
      await tester.tap(inReviewCode(lineTextReading(removed)));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await letPageSettle(tester);

      expect(
        (
          backend.reviewMarks.single.changes.single,
          inReviewCode(lineTextReading(target)).hitTestable().evaluate().length,
        ),
        ('deleted', 1),
      );
    },
  );

  group(
    "Given a long file's code laid out unwrapped, 500 points tall, in the code's type with the window's as its fallback: 150 Ms, a thousand short lines, then 120 Cyrillic zhes with descenders, fewer letters drawn wider in the fallback,",
    () {
      const file = ReviewFile(path: 'metrics/units.txt', changes: []);
      final ms = 'M' * 150;
      final zhes = 'Җ' * 120;
      late CodeLayout layout;
      late CodeWrap wrap;

      setUp(() {
        final style = codeMeasureStyle.copyWith(fontFamilyFallback: [Fonts.ui]);
        wrap = CodeWrap(
          wraps: false,
          width: 800,
          advance: codeAdvanceOf(style, TextScaler.noScaling),
          style: style,
        );
        final texts = [ms, ...List.filled(1000, '# Metric'), zhes];
        layout = CodeLayout()
          ..wrapAt(wrap)
          ..lay([
            for (final (index, text) in texts.indexed)
              _contextLine(file, index + 1, text),
          ]);
        addTearDown(layout.dispose);
      });

      testWidgets('when its view stands at its top, '
          'then it scrolls sideways as far as the Ms.', (tester) async {
        layout.viewAt(0, 500);

        expect(layout.widest, closeTo(lineRowsOf(ms, wrap).width, 0.01));
      });

      testWidgets(
        'when its view comes to the line before the zhes, '
        'then it scrolls sideways as far as the zhes stand measured, wider than the Ms.',
        (tester) async {
          layout.viewAt(layout.offsetOf(1000), 500);

          final drawn = lineRowsOf(zhes, wrap).width;
          expect(drawn, greaterThan(lineRowsOf(ms, wrap).width));
          expect(layout.widest, closeTo(drawn, 0.01));
        },
      );
    },
  );
}

/// A context line of [file], numbered [number], reading [text].
CodeLine _contextLine(ReviewFile file, int number, String text) => CodeLine(
  file,
  null,
  ReviewLine(kind: ReviewLineKind.context, newLine: number, text: text),
  first: false,
);

/// Where Files' code stands scrolled sideways.
ScrollPosition _sideways(WidgetTester tester) => tester
    .widget<CodeSideways>(
      find.descendant(of: filesCode, matching: find.byType(CodeSideways)),
    )
    .controller
    .position;

/// How far Files' code scrolls sideways, its view's width with it; and how
/// wide [line] stands measured, as its code draws it, with the room at its
/// sides.
(double, double) _sidewaysReach(WidgetTester tester, String line) {
  final sideways = _sideways(tester);
  final wrap = codeLayoutIn(tester, filesCode).wrap;
  return (
    sideways.maxScrollExtent + sideways.viewportDimension,
    (lineRowsOf(line, wrap).width +
            RenderCodeLine.textStart +
            RenderCodeLine.textEnd) *
        codeScale,
  );
}

/// Starts the app on kestrel's Files, on [backend], the bench's colours read
/// by its grammar first.
Future<void> _showFiles(WidgetTester tester, FakeBackend backend) async {
  await readJsonColours(tester, BenchJson.text);
  await startOnKestrel(tester, backend);
  await openCode(tester);
  await showFiles(tester);
}
