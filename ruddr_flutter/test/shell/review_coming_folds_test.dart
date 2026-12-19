import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show
        CodeComing,
        CodeFold,
        CodeLine,
        CodeRow,
        ReviewComingRow,
        ReviewHeadRow,
        ReviewPhoneCode,
        codeFoldHeight;
import 'package:ruddr_flutter/src/widgets/still_bars.dart' show StillBars;

import '../support/motion.dart'
    show eachFrame, motionLimit, opacityOf, stepsEachFrameTo;
import '../support/pages.dart' show letPageSettle, wideWindow;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show historyFileRow, openHistoryExpanded;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../phone/review_folders_test.dart' show showDesignPagesOnPhone;
import 'review_folders_test.dart' show inWorkLine;

// A file's folds come with its lines (review.md, *Round 6*'s *A file
// opening*): while they're on their way, each fold stands empty at its
// height beside their still bars, shut whatever opened it, and its head
// names no symbol; once they come, the folds, their buttons and the names
// after them, and the head's symbol, rise with the lines, in one fade,
// where they stood.

/// How opaque the fold's words and the line reading [text] are drawn, as
/// one frame shows them.
({double words, double line}) foldAndLine(WidgetTester tester, String text) => (
  words: opacityOf(tester, foldWords.first),
  line: opacityOf(tester, codeTextOf(text)),
);

/// Whether the words, a fold's or a name's, were drawn as faded as the
/// line in every one of [frames], and the line stepped each frame from
/// faded to whole.
({bool together, bool rises}) oneFade(
  List<({double words, double line})> frames,
) => (
  together: listEquals(
    [for (final frame in frames) frame.words],
    [for (final frame in frames) frame.line],
  ),
  rises: stepsEachFrameTo(
    1,
  ).matches([for (final frame in frames) frame.line], {}),
);

/// The folds standing in the code and their words, as one frame shows
/// them; whether the one fold stands [tall] on the screen, and whether the
/// still bars of its change's lines stand right under it, drawn.
({int folds, int words, bool tall, bool besideBars}) foldWhileComing(
  WidgetTester tester, {
  required double tall,
}) {
  final folds = foldsStanding.evaluate().length;
  final fold = folds == 1 ? tester.getRect(foldsStanding) : Rect.zero;
  final drawn = find.descendant(
    of: inReview(find.byType(ReviewComingRow)),
    matching: find.byType(StillBars),
  );
  final bars = [
    for (final element in drawn.evaluate())
      tester.getRect(find.byElementPredicate((each) => each == element)),
  ];
  return (
    folds: folds,
    words: foldWords.evaluate().length,
    tall: (fold.height - tall).abs() < 0.01,
    besideBars: bars.any((bar) => (bar.top - fold.bottom).abs() < 0.5),
  );
}

/// Scrolls the review's code so that its row [index] stands at the view's
/// top, half a line of it above, and lets it settle there.
Future<void> standAtTop(WidgetTester tester, int index) async {
  final layout = codeLayoutIn(tester, reviewCode);
  codeScrollOf(tester).jumpTo(layout.offsetOf(index) + layout.metrics.line / 2);
  await letPageSettle(tester);
}

/// The still bars standing for [row], a row of a change whose lines are
/// on their way.
Finder comingRowOf(CodeRow row) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewComingRow && widget.row.id == row.id,
  ),
);

void main() {
  readsSemantics();

  group(
    'Given the review of the branch "stages", sent in stages, its file lib/a.dart adding "a();" at its line 26, under the 25 lines over it, folded,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            changedFile(
              'lib/a.dart',
              'a1',
              'a();',
              at: 26,
              by: ReviewPage.second,
            ),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1']),
          ],
        );
      });

      testWidgets(
        'when its review opens given the window, the server holding its lines until their still bars show, '
        'then the fold over its change stands empty at its height, right over the still bars of its lines, with no word, button or name.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);

          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          expect(foldWhileComing(tester, tall: codeFoldHeight), (
            folds: 1,
            words: 0,
            tall: true,
            besideBars: true,
          ));
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding its lines until their still bars show, and then they come, '
        "then the fold's words fade in as its line does, in one fade, a step each frame from faded to whole.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          held.complete();
          await tester.pump();
          await tester.pump();
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => foldAndLine(tester, 'a();'),
          );

          expect(oneFade(frames), (together: true, rises: true));
        },
      );

      testWidgets(
        'when its review opens given the window, the server holding its lines until their still bars show, and then they come and their fade settles, '
        'then in no frame do two folds draw their words in one row.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          held.complete();
          final crossing = await eachFrame(
            tester,
            motionLimit,
            () => foldsOverEachOther(tester),
          );

          expect(crossing, everyElement(0));
        },
      );

      testWidgets(
        'when All changes shows, the server holding its lines until their still bars show, '
        'then the fold over its change stands empty at its height, right over the still bars of its lines, with no word, button or name.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          expect(foldWhileComing(tester, tall: codeFoldHeight), (
            folds: 1,
            words: 0,
            tall: true,
            besideBars: true,
          ));
        },
      );

      testWidgets(
        'when All changes shows, the server holding its lines until their still bars show, and then they come, '
        "then the fold's words fade in as its line does, in one fade, a step each frame from faded to whole.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          held.complete();
          await tester.pump();
          await tester.pump();
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => foldAndLine(tester, 'a();'),
          );

          expect(oneFade(frames), (together: true, rises: true));
        },
      );

      testWidgets(
        'when its review opens on the phone and lib/a.dart is tapped in its list, the server holding its lines until their still bars show, '
        'then the fold over its change stands empty at its height, right over the still bars of its lines, with no word, button or name.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);

          await showDesignPagesOnPhone(tester, backend);
          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);
          await openOnPhone(tester, 'a.dart');
          await tester.pump(onItsWayAfter);

          expect(
            foldWhileComing(
              tester,
              tall: ReviewPhoneCode.foldHeight * PhoneShell.zoom,
            ),
            (folds: 1, words: 0, tall: true, besideBars: true),
          );
        },
      );

      testWidgets(
        'when its review opens on the phone and lib/a.dart is tapped in its list, the server holding its lines until their still bars show, and then they come, '
        "then the fold's words fade in as its line does, in one fade, a step each frame from faded to whole.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await showDesignPagesOnPhone(tester, backend);
          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);
          await openOnPhone(tester, 'a.dart');
          await tester.pump(onItsWayAfter);

          held.complete();
          await tester.pump();
          await tester.pump();
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => foldAndLine(tester, 'a();'),
          );

          expect(oneFade(frames), (together: true, rises: true));
        },
      );
    },
  );

  group(
    'Given the review of the branch "stages", sent in stages, its files lib/a.dart adding "a();" at its line 11, under the 10 lines over it, folded, '
    'and lib/b.dart adding "b();" at its line 26, under the 25 lines over it, folded,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = stagedReview(
          [
            changedFile(
              'lib/a.dart',
              'a1',
              'a();',
              at: 11,
              by: ReviewPage.second,
            ),
            changedFile(
              'lib/b.dart',
              'b1',
              'b();',
              at: 26,
              by: ReviewPage.second,
            ),
          ],
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stages', ['a1', 'b1']),
          ],
        );
      });

      testWidgets(
        'when its review opens given the window on lib/a.dart, you open lib/b.dart from its list, the server holding its lines until their still bars show, and then they come and their fade settles, '
        'then in no frame do two folds draw their words in one row, as lib/a.dart cross-fades into lib/b.dart.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);

          await tester.tap(inReviewList(find.text('b.dart')));
          final waiting = await eachFrame(
            tester,
            onItsWayAfter,
            () => foldsOverEachOther(tester),
          );
          held.complete();
          final coming = await eachFrame(
            tester,
            motionLimit,
            () => foldsOverEachOther(tester),
          );

          expect([...waiting, ...coming], everyElement(0));
        },
      );
    },
  );

  group(
    "Given the picker's review given the window, git reading the second commit's lib/a.dart as adding \"a();\" at its line 26, under the 25 lines over it, folded,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [
                changedFile(
                  'lib/a.dart',
                  'a1',
                  'a();',
                  at: 26,
                  by: ReviewPage.second,
                ),
              ],
            ),
          ],
        );
      });

      testWidgets(
        "when History opens, the server then holding its read of lib/a.dart's lines until their still bars show, and lib/a.dart is clicked in its files, "
        'then the fold over its change stands empty at its height, right over the still bars of its lines, with no word, button or name.',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewCommitDiffHeld = held.future;

          await tester.tap(historyFileRow('lib/a.dart'));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          expect(foldWhileComing(tester, tall: codeFoldHeight), (
            folds: 1,
            words: 0,
            tall: true,
            besideBars: true,
          ));
        },
      );

      testWidgets(
        "when History opens, the server then holding its read of lib/a.dart's lines until their still bars show, lib/a.dart is clicked in its files, and then they come, "
        "then the fold's words fade in as its line does, in one fade, a step each frame from faded to whole.",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewCommitDiffHeld = held.future;
          await tester.tap(historyFileRow('lib/a.dart'));
          await letPageSettle(tester);
          await tester.pump(onItsWayAfter);

          held.complete();
          await tester.pump();
          await tester.pump();
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => foldAndLine(tester, 'a();'),
          );

          expect(oneFade(frames), (together: true, rises: true));
        },
      );
    },
  );

  group(
    "Given the picker's review given the window, sent in stages, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = ReviewPage.backend()
          ..sendsStaged = true
          ..sendsTexts = true;
      });

      testWidgets(
        "when its review opens, the server holding the picker's lines until their still bars show, and Whole file is clicked, "
        "then none of the picker's lines shows, its fold standing empty beside its still bars.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            (
              line1: codeTextOf("  // The picker's line 1.").evaluate().length,
              words: foldWords.evaluate().length,
              bars: inReview(find.byType(ReviewComingRow)).evaluate().isEmpty,
            ),
            (line1: 0, words: 0, bars: false),
          );
        },
      );

      testWidgets(
        "when its review opens, the server holding the picker's lines until their still bars show, Whole file is clicked, and then they come, "
        'then the picker shows whole, its line 1 and its line 20 among its lines.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          held.complete();
          await letPageSettle(tester);

          expect(
            (
              line1: codeTextOf("  // The picker's line 1.").evaluate().length,
              line20: codeTextOf(
                "  // The picker's line 20.",
              ).evaluate().length,
            ),
            (line1: 1, line20: 1),
          );
        },
      );
    },
  );

  group(
    'Given the review of lib/stops.dart given a full-HD window, its 33 changes each adding a line every 30 lines from line 12, sent in stages,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsReview.backend()..sendsStaged = true);

      testWidgets(
        "the server holding its lines until their still bars show, and its 14th change's first bar at the code's top, half a line of it above, "
        'when Whole file is clicked and its lines then come, '
        'then line 401, the first of its 14th change, stands where that bar stood.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          final layout = codeLayoutIn(tester, reviewCode);
          final bar = layout.rows.indexWhere(
            (row) => row is CodeComing && row.change.id == 's14',
          );
          await standAtTop(tester, bar);
          final stood = tester.getTopLeft(comingRowOf(layout.rows[bar])).dy;

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          held.complete();
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(codeLine(StopsReview.line(401))).dy,
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets(
        "the server holding its lines until their still bars show, and the fold over its 14th change, its lines 374 to 400, at the code's top, half a line of it above, "
        'when Whole file is clicked and its lines then come, '
        "then line 374, the fold's first, stands where the fold stood.",
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewChangesWait.add(held.future);
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.pump(onItsWayAfter);
          final layout = codeLayoutIn(tester, reviewCode);
          final fold = layout.rows.indexWhere(
            (row) => row is CodeFold && row.from == 374,
          );
          await standAtTop(tester, fold);
          final stood = layout.offsetOf(fold) - codeScrollOf(tester).pixels;

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          held.complete();
          await letPageSettle(tester);

          final line = layout.rows.indexWhere(
            (row) => row is CodeLine && row.line.newLine == 374,
          );
          expect(
            layout.offsetOf(line) - codeScrollOf(tester).pixels,
            moreOrLessEquals(stood),
          );
        },
      );
    },
  );

  group("Given the picker's review given the window, sent in stages,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend()..sendsStaged = true);

    /// The picker's head's symbol, PickerView.build, where it shows.
    Finder pickerSymbol() => find.descendant(
      of: inReview(find.byType(ReviewHeadRow)),
      matching: find.text('PickerView.build'),
    );

    testWidgets(
      "when All changes shows, the server holding the picker's lines and its test's until their still bars show, and its language's code comes before them, "
      "then the picker's head names no symbol beside its still bars.",
      (tester) async {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend.reviewChangesWait.addAll([held.future, held.future]);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('All changes')));
        await letPageSettle(tester);
        await tester.pump(onItsWayAfter);

        backend.tellReview(
          backend
              .reviewOf(ReviewPage.id)!
              .withCode(ReviewPage.picker, ReviewPage.pickerCode),
        );
        await letPageSettle(tester);

        expect(
          (
            symbol: pickerSymbol().evaluate().length,
            bars: inReview(find.byType(ReviewComingRow)).evaluate().isEmpty,
          ),
          (symbol: 0, bars: false),
        );
      },
    );

    testWidgets(
      "when All changes shows, the server holding the picker's lines and its test's until their still bars show, its language's code comes before them, and then they come, "
      "then the picker's head's symbol fades in as its first line does, in one fade, a step each frame from faded to whole.",
      (tester) async {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend.reviewChangesWait.addAll([held.future, held.future]);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('All changes')));
        await letPageSettle(tester);
        await tester.pump(onItsWayAfter);
        backend.tellReview(
          backend
              .reviewOf(ReviewPage.id)!
              .withCode(ReviewPage.picker, ReviewPage.pickerCode),
        );
        await letPageSettle(tester);

        held.complete();
        await tester.pump();
        await tester.pump();
        final frames = await eachFrame(
          tester,
          motionLimit,
          () => (
            words: opacityOf(tester, pickerSymbol()),
            line: opacityOf(
              tester,
              codeTextOf(
                '  Widget build(BuildContext context, WidgetRef ref) {',
              ),
            ),
          ),
        );

        expect(oneFade(frames), (together: true, rises: true));
      },
    );
  });
}
