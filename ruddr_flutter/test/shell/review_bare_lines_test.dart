import 'dart:async';

import 'package:flutter/widgets.dart' show Rect, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show LinePaint, RenderCodeLine;
import 'package:ruddr_flutter/src/shell/review_state.dart'
    show ChangesGrammar, FileTextsOf, changesGrammarProvider;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../phone/review_folders_test.dart' show showDesignPagesOnPhone;
import '../support/pages.dart' show letPageSettle, wideWindow;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_fold_test.dart' show linesOf;
import 'review_folders_test.dart' show inWorkLine;

// An opened file's code comes bare at once, and its changes' commits follow
// (S517; review.md, *Code first*: "Then the open file's code, bare, read for
// that file alone, then its colours and its changes' commits"): the lines
// never wait for the blame, which marks the rows that stand when it ends,
// none moving; a blame that fails leaves the lines drawn and says nothing.

/// lib/a.dart's one change a1, adding "a();" by the first commit and
/// "b();" by the second.
final aFile = ReviewFile(
  path: 'lib/a.dart',
  status: ReviewFileStatus.added,
  changes: [
    ReviewChange(
      id: 'a1',
      newStart: 1,
      newCount: 2,
      commits: const [ReviewPage.first, ReviewPage.second],
      lines: const [
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 1,
          text: 'a();',
          commit: ReviewPage.first,
        ),
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 2,
          text: 'b();',
          commit: ReviewPage.second,
        ),
      ],
    ),
  ],
);

/// Where the code draws its line reading [text] on either device.
Rect lineRectOf(WidgetTester tester, String text) =>
    tester.getRect(codeTextOf(text));

/// Whether the desktop's line reading [text] fades whole, as a lens's
/// other lines do, however far its fade has come.
bool lineFadedOf(WidgetTester tester, String text) => tester
    .renderObject<RenderCodeLine>(
      find.descendant(of: codeLine(text), matching: find.byType(LinePaint)),
    )
    .faded;

/// The folded file bench/results.json, adding one line by [commit], its
/// one change keeping its id whatever commit wrote it, as a force push
/// that keeps its contents leaves it.
ReviewFile resultsBy(String commit) => ReviewFile(
  path: 'bench/results.json',
  folded: true,
  status: ReviewFileStatus.added,
  newBlob: 'results-blob',
  changes: [
    ReviewChange(
      id: 'results-1',
      newStart: 1,
      newCount: 1,
      commits: [commit],
      lines: [
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 1,
          text: '{"runs": 3}',
          commit: commit,
        ),
      ],
    ),
  ],
);

/// The changes' grammar, its read of a folded file's lines, once its fold
/// opened and they came, held until [answer] completes, [started] once it
/// began: as a long file's colours come on a thread of their own, after
/// its lines. The review's own read, its folded files with no lines yet,
/// goes as it does.
class HeldFoldedColours extends ChangesGrammar {
  final started = Completer<void>();
  final answer = Completer<void>();

  @override
  Future<void> readFiles(Iterable<ReviewFile> files, {FileTextsOf? textsOf}) {
    if (files.any(
      (file) =>
          file.folded && file.changes.any((change) => change.lines.isNotEmpty),
    )) {
      if (!started.isCompleted) started.complete();
      return answer.future;
    }
    return super.readFiles(files, textsOf: textsOf);
  }
}

void main() {
  readsSemantics();

  setUpAll(startCodeThread);

  group(
    'Given the review of the branch "stages", sent in stages, its file lib/a.dart adding "a();" by its first commit, since your review, and "b();" by its second,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [aFile],
          commits: [
            stagesCommit(ReviewPage.first, 'feat: Add a', ['a1']),
            stagesCommit(ReviewPage.second, 'feat: Add b', ['a1']),
          ],
          since: const [ReviewPage.first],
        );
      });

      testWidgets(
        "when its review opens given the window, the server's blame holding their commits, "
        "then its code shows lib/a.dart's two lines (review-open/p1 A).",
        (tester) async {
          final blamed = Completer<void>();
          addTearDown(() => blamed.isCompleted ? null : blamed.complete());
          backend.reviewCommitsWait.add(blamed.future);
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(codeShown(tester), ['1 + a();', '2 + b();']);
        },
      );

      testWidgets(
        "when its review opens given the window, the server's blame holding their commits, and Since your review is clicked, "
        "then neither line fades, as who wrote them isn't known yet.",
        (tester) async {
          final blamed = Completer<void>();
          addTearDown(() => blamed.isCompleted ? null : blamed.complete());
          backend.reviewCommitsWait.add(blamed.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(sinceLens);
          await letPageSettle(tester);

          expect(
            [lineOpacityOf(tester, 'a();'), lineOpacityOf(tester, 'b();')],
            [1, 1],
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server's blame holding their commits, Since your review is clicked, and then their commits come, "
        'then "b();", which the second commit wrote, fades, and "a();" stands bright.',
        (tester) async {
          final blamed = Completer<void>();
          addTearDown(() => blamed.isCompleted ? null : blamed.complete());
          backend.reviewCommitsWait.add(blamed.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);

          blamed.complete();
          await letPageSettle(tester);

          expect(
            [lineOpacityOf(tester, 'a();'), lineOpacityOf(tester, 'b();') < 1],
            [1, true],
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server's blame holding their commits, Since your review is clicked, their commits come, and half a colour's motion passes, "
        'then "b();" is on its way to faded, less than bright and more than a lens leaves it (motion.md).',
        (tester) async {
          final blamed = Completer<void>();
          addTearDown(() => blamed.isCompleted ? null : blamed.complete());
          backend.reviewCommitsWait.add(blamed.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);

          blamed.complete();
          // The frames that take its commits in, at the same instant, its
          // fade starting on the first after them.
          for (
            var frame = 0;
            frame < 10 && !lineFadedOf(tester, 'b();');
            frame++
          ) {
            await tester.pump();
          }
          await tester.pump();
          await tester.pump(Motion.full.short ~/ 2);

          expect(
            lineOpacityOf(tester, 'b();'),
            inExclusiveRange(RenderCodeLine.lensOpacity, 1),
          );
        },
      );

      testWidgets(
        "when its review opens given the window, the server's blame holding their commits, Since your review is clicked, and then their commits come, "
        'then no row moves: "a();" and "b();" stand where they stood.',
        (tester) async {
          final blamed = Completer<void>();
          addTearDown(() => blamed.isCompleted ? null : blamed.complete());
          backend.reviewCommitsWait.add(blamed.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);
          final stood = [
            lineRectOf(tester, 'a();'),
            lineRectOf(tester, 'b();'),
          ];

          blamed.complete();
          await letPageSettle(tester);

          expect([
            lineRectOf(tester, 'a();'),
            lineRectOf(tester, 'b();'),
          ], stood);
        },
      );

      testWidgets(
        "when its review opens given the window, the server's blame failing, and Since your review is clicked, "
        'then its two lines stand drawn, neither faded, and nothing says it failed.',
        (tester) async {
          backend.reviewCommitsFailures['lib/a.dart'] = const Refused(
            "lib/a.dart can't be read",
          );
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(sinceLens);
          await letPageSettle(tester);

          expect(
            [
              codeShown(tester).where((row) => row.contains('();')).toList(),
              [lineOpacityOf(tester, 'a();'), lineOpacityOf(tester, 'b();')],
              inReview(find.textContaining("can't be read")).evaluate().length,
            ],
            [
              ['1 + a();', '2 + b();'],
              [1, 1],
              0,
            ],
          );
        },
      );

      testWidgets(
        "when its review opens on the phone, the server's blame holding their commits, and its list turns to Commits and Since your review is tapped there, "
        "then lib/a.dart's two lines show, neither faded.",
        (tester) async {
          final blamed = Completer<void>();
          addTearDown(() => blamed.isCompleted ? null : blamed.complete());
          backend.reviewCommitsWait.add(blamed.future);
          await showDesignPagesOnPhone(tester, backend);
          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('Since your review')));
          await letPageSettle(tester);

          expect(
            [
              lineOpacityIn(tester, phoneCode, 'a();'),
              lineOpacityIn(tester, phoneCode, 'b();'),
            ],
            [1, 1],
          );
        },
      );

      testWidgets(
        "when its review opens on the phone, the server's blame holding their commits, its list turns to Commits, Since your review is tapped there, and then their commits come, "
        'then "b();" fades, "a();" stands bright, and neither moves.',
        (tester) async {
          final blamed = Completer<void>();
          addTearDown(() => blamed.isCompleted ? null : blamed.complete());
          backend.reviewCommitsWait.add(blamed.future);
          await showDesignPagesOnPhone(tester, backend);
          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Since your review')));
          await letPageSettle(tester);
          final stood = [
            tester.getRect(phoneText('a();')),
            tester.getRect(phoneText('b();')),
          ];

          blamed.complete();
          await letPageSettle(tester);

          expect(
            [
              lineOpacityIn(tester, phoneCode, 'a();'),
              lineOpacityIn(tester, phoneCode, 'b();') < 1,
              [
                tester.getRect(phoneText('a();')),
                tester.getRect(phoneText('b();')),
              ],
            ],
            [1, true, stood],
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its folded file bench/results.json adding one line by its second commit, since your review,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [resultsBy(ReviewPage.second)],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Add results', ['results-1']),
          ],
          since: const [ReviewPage.second],
        );
      });

      testWidgets(
        'when its review opens given the window wide, Since your review is clicked, its fold is opened, and a force push rewrites that commit as a third, keeping the file and its change, '
        'then its line stands bright before the push and after, as the commit since your review wrote it at each head (SPEC §12.5).',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);
          await tester.tap(
            inReviewCode(
              find.bySemanticsLabel('1 line added, too many to show at once'),
            ),
          );
          await letPageSettle(tester);
          final before = lineOpacityOf(tester, '{"runs": 3}');

          backend.tellReview(
            reviewInFolders(
              page: ReviewPage.id,
              folders: const [
                ReviewFolder(
                  key: '',
                  name: 'stages',
                  branch: 'stages',
                  base: ReviewPage.base,
                  head: ReviewPage.third,
                ),
              ],
              files: [resultsBy(ReviewPage.third)],
              commits: [
                stagesCommit(ReviewPage.third, 'feat: Add results', [
                  'results-1',
                ]),
              ],
              since: const [ReviewPage.third],
            ),
          );
          await letPageSettle(tester);

          expect([before, lineOpacityOf(tester, '{"runs": 3}')], [1, 1]);
        },
      );

      testWidgets(
        'when its review opens given the window wide, Since your review is clicked, its fold is opened, and a third commit trims the file below the fold threshold, adding "new line" before "existing line" by the second, since your review at the third, '
        'then "new line" stands bright and "existing line", written before the commit since your review, fades as the lens\'s other lines do.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);
          await tester.tap(
            inReviewCode(
              find.bySemanticsLabel('1 line added, too many to show at once'),
            ),
          );
          await letPageSettle(tester);

          backend.tellReview(
            reviewInFolders(
              page: ReviewPage.id,
              folders: const [
                ReviewFolder(
                  key: '',
                  name: 'stages',
                  branch: 'stages',
                  base: ReviewPage.base,
                  head: ReviewPage.third,
                ),
              ],
              files: [
                ReviewFile(
                  path: 'bench/results.json',
                  status: ReviewFileStatus.added,
                  newBlob: 'trimmed-results-blob',
                  changes: [
                    ReviewChange(
                      id: 'results-2',
                      newStart: 1,
                      newCount: 2,
                      commits: const [ReviewPage.second, ReviewPage.third],
                      lines: const [
                        ReviewLine(
                          kind: ReviewLineKind.added,
                          newLine: 1,
                          text: 'new line',
                          commit: ReviewPage.third,
                        ),
                        ReviewLine(
                          kind: ReviewLineKind.added,
                          newLine: 2,
                          text: 'existing line',
                          commit: ReviewPage.second,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
              commits: [
                stagesCommit(ReviewPage.second, 'feat: Add results', [
                  'results-2',
                ]),
                stagesCommit(ReviewPage.third, 'refactor: Trim results', [
                  'results-2',
                ]),
              ],
              since: const [ReviewPage.third],
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              lineFadedOf(tester, 'new line'),
              lineFadedOf(tester, 'existing line'),
            ],
            [false, true],
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its folded file lib/values.dart adding 800 lines of Dart by its first commit,',
    () {
      const first = "final value1 = 'line 1'; // A value.";
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            ReviewFile(
              path: 'lib/values.dart',
              folded: true,
              status: ReviewFileStatus.added,
              changes: [
                ReviewChange(
                  id: 'values-1',
                  newStart: 1,
                  newCount: 800,
                  commits: const [ReviewPage.first],
                  lines: [
                    for (var number = 1; number <= 800; number++)
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: number,
                        text:
                            "final value$number = 'line $number'; // A value.",
                        commit: ReviewPage.first,
                      ),
                  ],
                ),
              ],
            ),
          ],
          commits: [
            stagesCommit(ReviewPage.first, 'feat: Add values', ['values-1']),
          ],
        );
      });

      testWidgets(
        'when its review opens given the window, and its fold is opened, '
        "then the first frame that draws its first line draws it bare, its keyword final in the code's ink, as a long file's lines go before their colours (S517).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(
            inReviewCode(
              find.bySemanticsLabel(
                '800 lines added, too many to show at once',
              ),
            ),
          );
          // Its colours are read on a thread of their own, whose replies
          // come in the machine's time, not the test's: until it's drawn,
          // each frame comes once the machine has handled what came
          // meanwhile, with no wait of its own.
          for (
            var turn = 0;
            turn < 1000 && codeTextOf(first).evaluate().isEmpty;
            turn++
          ) {
            await tester.runAsync(() => Future<void>(() {}));
            await tester.pump();
          }

          expect(
            colourOf(tester, codeTextOf(first), 'final'),
            Palette.of(tester.element(reviewCode)).codeInks.ink,
          );
        },
      );

      testWidgets(
        'when its review opens given the window, its fold is opened, its colours still being read, and the review goes, as the app does, before they come, '
        'then their coming throws nothing.',
        (tester) async {
          final grammar = HeldFoldedColours();
          await startWithReview(
            tester,
            backend,
            overrides: [changesGrammarProvider.overrideWithValue(grammar)],
          );
          await openReviewExpanded(tester);
          await tester.tap(
            inReviewCode(
              find.bySemanticsLabel(
                '800 lines added, too many to show at once',
              ),
            ),
          );
          await letPageSettle(tester);
          // Its colours' read began, as its lines came bare.
          await grammar.started.future.timeout(const Duration(seconds: 5));

          await tester.pumpWidget(const SizedBox.shrink());
          grammar.answer.complete();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );
    },
  );

  group(
    "Given the review of the picker, sent in stages, its texts given by their blobs, and the server's blame holding the commits of its lines,",
    () {
      late FakeBackend backend;

      setUp(() {
        final blamed = Completer<void>();
        addTearDown(() => blamed.isCompleted ? null : blamed.complete());
        backend = ReviewPage.backend()
          ..sendsStaged = true
          ..sendsTexts = true
          ..reviewCommitsWait.add(blamed.future);
      });

      testWidgets('when Whole file is clicked, '
          'then the picker stands whole from its line 1.', (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(inReview(find.text('Whole file')));
        await letPageSettle(tester);

        expect(
          codeShown(tester).take(3),
          linesOf(ReviewPage.pickerAtHead, 1, 3),
        );
      });
    },
  );
}
