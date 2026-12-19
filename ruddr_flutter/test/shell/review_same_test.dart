import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/code_layout.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/captures.dart' show captureWindow;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_code_test.dart' show keepBox, marksAsked, pickBox;

// The same change in several places (S201; review.md, Round 4): the
// server tells which changes are one ([ReviewChange.same]); each place
// says in how many it stands, `same change ×2`, at the end of its first
// line; what's left counts them once, and marking one marks them all, so
// the pill and Space pass by the places a mark already took.

void main() {
  readsSemantics();

  group(
    "Given the review given the window, the picker's two changes one same change, nothing marked yet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.withSame({'c1', 'c2'}),
        ),
      );

      testWidgets('when it opens, '
          'then the pill reads 1 of 1, the same change counted once.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(pillOf(tester), '1 of 1');
      });

      testWidgets(
        'when it opens, '
        'then each of its changes says same change ×2 at the end of its first line, where its box is.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(sameChangesSaid(tester), [
            (pickBox, 'same change ×2'),
            (keepBox, 'same change ×2'),
          ]);
        },
      );

      testWidgets(
        "when the first change's box is clicked, "
        "then the server is asked to mark it alone, and the picker's row shows its green check, its second change marked with it.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(boxOn(pickBox));
          await letPageSettle(tester);

          expect(
            [marksAsked(backend), markShown(tester, 'picker.dart')],
            [
              ['c1'],
              'green check',
            ],
          );
        },
      );
    },
  );

  group("Given the review given the window, the picker's second change and its test's change one same change, "
      "and the picker's first change marked, its second in front of you,", () {
    late FakeBackend backend;

    setUp(
      () => backend = ReviewPage.backend(
        review: ReviewPage.withSame({
          'c2',
          'c3',
        }, state: ReviewPage.stateOf(marked: {'c1'})),
      ),
    );

    testWidgets(
      'when it opens, '
      "then the picker's second change says same change ×2, its test's place counted, and its first change says nothing.",
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(sameChangesSaid(tester), [(keepBox, 'same change ×2')]);
      },
    );

    testWidgets(
      'when Mark and go to the next is clicked, '
      "then the picker stays shown, its test's row shows its green check, its change marked with the second, and nothing is left.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(
          find.widgetWithText(Button, 'Mark and go to the next'),
        );
        await letPageSettle(tester);

        expect(
          [
            inReview(
              find.textContaining(ReviewPage.pickerTest),
            ).evaluate().length,
            markShown(tester, 'picker_test.dart'),
            find.byType(ReviewPill).evaluate().length,
          ],
          [0, 'green check', 0],
        );
      },
    );
  });

  group(
    "Given the review given the window, whose picker's two changes each take out `  renderOld();`, one same change, nothing marked,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: [
              ReviewFile(
                path: ReviewPage.picker,
                changes: [
                  // Each at the head after the lines before it, the first's
                  // gone.
                  for (final (id, line, at) in [('c1', 2, 1), ('c2', 24, 22)])
                    ReviewChange(
                      id: id,
                      oldStart: line,
                      oldCount: 1,
                      newStart: at,
                      lines: [
                        ReviewLine(
                          kind: ReviewLineKind.removed,
                          text: '  renderOld();',
                          oldLine: line,
                        ),
                      ],
                      same: 'renderOld',
                    ),
                ],
              ),
            ],
          ),
        ),
      );

      testWidgets(
        "when the first one's box is clicked, "
        'then each stands as one row, its line reviewed, saying same change ×2 before its show diff, the lines between them folded.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(boxOn('  renderOld();').first);
          await letPageSettle(tester);

          expect(codeShown(tester), [
            '1 line',
            '1 removed line, reviewed same change ×2 show diff',
            '21 lines',
            '1 removed line, reviewed same change ×2 show diff',
          ]);
        },
      );
    },
  );

  group(
    "Given the review on a 320-point phone, whose picker's two changes each take out 12 lines of `  renderOld();`, one same change, both reviewed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: [
              ReviewFile(
                path: ReviewPage.picker,
                changes: [
                  for (final (id, line, at) in [('c1', 2, 1), ('c2', 30, 17)])
                    ReviewChange(
                      id: id,
                      oldStart: line,
                      oldCount: 12,
                      newStart: at,
                      lines: [
                        for (var at = line; at < line + 12; at++)
                          ReviewLine(
                            kind: ReviewLineKind.removed,
                            text: '  renderOld();',
                            oldLine: at,
                          ),
                      ],
                      same: 'renderOld',
                    ),
                ],
              ),
            ],
            state: ReviewPage.stateOf(marked: {'c1', 'c2'}),
          ),
        ),
      );

      testWidgets("when the first one's show diff is tapped, "
          'then its 12 removed lines show.', (tester) async {
        await openReviewOnPhone(tester, backend, size: const Size(320, 720));
        await openOnPhone(tester, 'picker.dart');

        await tester.tap(
          find.descendant(
            of: inPhoneCode(find.byType(ReviewRemovedRow)).first,
            matching: find.bySemanticsLabel('show diff'),
          ),
        );
        await letPageSettle(tester);

        expect(phoneText('renderOld();').evaluate().length, 12);
      });
    },
  );

  testWidgets(
    'Given a change of 2 places, its one line added, its rows wrapping where its count fits beside its text and show diff then doesn\'t, '
    'when its mark and its acceptance move together, as a click on its box starts them, '
    'then its line grows its row more as they go, from its own height as they start.',
    (tester) async {
      const line = ReviewLine(
        kind: ReviewLineKind.added,
        text: '  renderNew();',
        newLine: 2,
      );
      const change = ReviewChange(id: 'c1', lines: [line], same: 'renderNew');
      const sections = [
        ReviewSection(ReviewFile(path: 'lib/worker.js', changes: [change]), [
          change,
        ]),
      ];
      const same = {'renderNew': 2};
      final ends = codeEndsIn(const TextStyle(), TextScaler.noScaling);
      const advance = 8.0;
      final layout = CodeLayout();
      addTearDown(layout.dispose);
      layout.wrapAt(
        CodeWrap(
          wraps: true,
          width: line.text.length * advance + ends.sameOf(2) + ends.diff / 2,
          advance: advance,
        ),
        ends: ends,
      );
      layout.lay(codeRowsOf(sections, heads: false, same: same));
      // Its line's row, the fold of the line over it before it.
      int lineAt() => layout.rows.indexWhere((row) => row is CodeLine);
      final before = layout.heightAt(lineAt());
      final marking = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 1),
      );
      final accepting = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 1),
      );
      addTearDown(marking.dispose);
      addTearDown(accepting.dispose);

      unawaited(marking.forward());
      unawaited(accepting.forward());
      layout.lay(
        codeRowsOf(
          sections,
          heads: false,
          marked: {'c1'},
          folding: {'c1': accepting},
          marking: {'c1': marking},
          same: same,
        ),
        settled: codeRowsOf(sections, heads: false, marked: {'c1'}, same: same),
      );
      final start = layout.heightAt(lineAt());
      // The motions' clock starts on the first frame.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final halfway = layout.heightAt(lineAt());
      await tester.pumpAndSettle();
      final settled = layout.heightAt(lineAt());

      expect(
        [start, halfway > start && halfway < settled, settled],
        [before, true, before * 2],
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, its second change and its test's one same change, both marked, "
    'when the light theme is on and the window is captured, '
    "then the capture shows same change ×2 at the end of the second change's first line, before its show diff.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.withSame({
            'c2',
            'c3',
          }, state: ReviewPage.stateOf(marked: {'c2', 'c3'})),
        ),
      );
      await openReviewExpanded(tester);

      await captureWindow(tester, 'review-same.light');

      expect(
        codeShown(tester).where((row) => row.contains(keepBox.trim())).single,
        endsWith('same change ×2 show diff'),
      );
    },
  );
}
