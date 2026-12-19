import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Opacity;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileMark;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/code_cursor.dart' show pathBarIn;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show historyListShown, markShown, reviewCommitOf;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/keys.dart';
import '../support/threads.dart' show iconNamed, restOn;
import '../support/buttons.dart';

// A review given the window (A101; review.md, *Round 2: Ruddr's own*;
// round 2's chain state, a file in place of a chain): its list at the
// code's left, Files as its tree (A149) and Commits in their three
// groups; the code of what
// it picked, a box to mark each change, an accepted change keeping its
// final code on the band (A150), folds between changes, Mark file
// reviewed, and the pill at its foot; a commit, or the commits since your
// review, as a lens.

/// The picker's lines, as the code shows them: its first change, the 26
/// lines folded before its second, and its second.
const pickerShown = [
  pickerAbove,
  '10   Widget build(BuildContext context, WidgetRef ref) {',
  '11     final models = ref.watch(modelsProvider);',
  '12 −     return ModelList(models);',
  '12 +     final picked = ref.watch(pickedProvider);',
  '13 +     return ModelList(models, picked: picked);',
  '14   }',
  '26 lines',
  '41   void pick(Model model) {',
  '42 +     if (model == state) return;',
  '43 +     state = model;',
  '44     _keep(model);',
  '45   }',
];

/// The first line of each of the picker's changes, and the test's; the
/// line the first commit added, and the one the second added after it.
const pickFirst = '  Widget build(BuildContext context, WidgetRef ref) {';
const keepFirst = '  void pick(Model model) {';
const testFirst = 'void main() {';
const firstWrote = '    final picked = ref.watch(pickedProvider);';

/// The first changed line of each of the picker's changes, where its box
/// stands (round 4's *A check on each change*; A150): the line the first
/// commit took out, and the first the second commit put in. Once the
/// first is accepted, its check stands on its first added line,
/// [firstWrote].
const pickBox = '    return ModelList(models);';
const keepBox = '    if (model == state) return;';

/// The 9 lines folded above the picker's first change (A273; review.md,
/// *Round 5*: every run of lines folds the same way).
const pickerAbove = '9 lines';

/// The picker's first change as the code shows it accepted (A150): its
/// removed line folded away, its added lines with no sign, show diff at
/// the first's end.
const pickAccepted = [
  '10   Widget build(BuildContext context, WidgetRef ref) {',
  '11     final models = ref.watch(modelsProvider);',
  '12     final picked = ref.watch(pickedProvider); show diff',
  '13     return ModelList(models, picked: picked);',
  '14   }',
];
const secondWrote = '    return ModelList(models, picked: picked);';

/// What the server was asked to mark, in order: the changes each asked
/// for named, then the file or the commit it named, if any.
List<String> marksAsked(FakeBackend backend) => [
  for (final mark in backend.reviewMarks)
    [
      ...mark.changes,
      if (mark.file case final file?) 'file $file',
      if (mark.commit case final commit?) 'commit ${shortSha(commit)}',
      if (!mark.marked) 'taken back',
    ].join(' '),
];

/// The heads of the files a lens shows, in their order.
List<String> lensHeads(WidgetTester tester) => [
  for (final row in codeShown(tester))
    if (row.startsWith('ruddr_flutter/')) row,
];

void main() {
  readsSemantics();

  group(
    'Given the review given the window, the picker waiting on you for a thread on it, and its test and first commit reviewed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              marked: {'c1', 'c3'},
              pickerGroup: ReviewGroup.waitingOnYou,
            ),
          ),
        ),
      );

      testWidgets(
        'when it opens, '
        'then Files lists the picker under Waiting on you, then its tree holds the picker and its test, the test checked.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              listed: reviewListed(tester).join(' / '),
              mark: markShown(tester, 'picker_test.dart'),
            ),
            (
              listed:
                  '1 change to review / Files / Threads / Commits / WAITING ON YOU / 1 / '
                  'picker.dart / 1 / In the review / 2 files · +7 −1 / '
                  'ruddr_flutter / 1 / lib/src/shell / 1 / picker.dart / 1 / '
                  'test/shell / picker_test.dart',
              mark: 'green check',
            ),
          );
        },
      );

      testWidgets(
        'when Commits is clicked, '
        "then History's line reads the second commit with its change left over the first, reviewed.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(historyListShown(tester), [
            [
              'left',
              'fix',
              'Keep the picked model once',
              'c2c2c2c',
              'Nov 6',
              '1',
            ],
            ['done', 'feat', 'Pick a model by its name', 'a1a1a1a', 'Nov 6'],
          ]);
        },
      );
    },
  );

  group('Given the review given the window, nothing marked yet,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      'when it opens, '
      "then the code shows the picker's changes, each line's number and sign, the lines between them folded.",
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(codeShown(tester), pickerShown);
      },
    );

    testWidgets('when it opens, '
        'then the pill reads 1 of 2, its first change in front of you.', (
      tester,
    ) async {
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(
        (pill: pillOf(tester), front: lineRowOf(tester, pickFirst).front),
        (pill: '1 of 2', front: true),
      );
    });

    testWidgets("when the first change's box is clicked, "
        'then the server marks it reviewed.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(boxOn(pickBox));
      await letPageSettle(tester);

      expect(marksAsked(backend), ['c1']);
    });

    testWidgets(
      "when the first change's box is clicked, "
      'then its removed line folds away and its added lines stay with no sign, show diff at the first one\'s end, the second change in front of you.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn(pickBox));
        await letPageSettle(tester);

        expect(codeShown(tester), [
          pickerAbove,
          ...pickAccepted,
          ...pickerShown.skip(7),
        ]);
        expect(
          (
            kept: lineOpacityOf(tester, keepFirst),
            front: lineRowOf(tester, keepFirst).front,
            pill: pillOf(tester),
          ),
          (kept: 1.0, front: true, pill: '1 of 1'),
        );
      },
    );

    testWidgets(
      "when the first change's box is clicked, "
      'then midway its added lines are fading as its removed line folds away, the second change rising.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final from = tester.getTopLeft(codeLine(keepFirst)).dy;

        await tester.tap(boxOn(pickBox));
        await tester.pump();
        await tester.pump(midMotion);
        final fading = lineOpacityOf(tester, firstWrote);
        final rising = tester.getTopLeft(codeLine(keepFirst)).dy;
        await letPageSettle(tester);
        final to = tester.getTopLeft(codeLine(keepFirst)).dy;

        expect(fading, inExclusiveRange(ReviewLineRow.reviewedLight, 1));
        expect(rising, inExclusiveRange(to, from));
      },
    );

    testWidgets(
      "when the picker is picked, its first change's box clicked, and the second's midway through its fold, "
      'then the first goes on folding from where it was, the lines between them still rising.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('picker.dart')));
        await letPageSettle(tester);
        final between = inReviewCode(find.bySemanticsLabel('26 lines'));

        await tester.tap(boxOn(pickBox));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(between).dy;
        await tester.tap(boxOn(keepBox));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        final folding = codeLine(pickBox).evaluate().length;
        final going = tester.getTopLeft(between).dy;
        await letPageSettle(tester);
        final folded = tester.getTopLeft(between).dy;

        expect(folding, 1);
        expect(going, inExclusiveRange(folded, midway));
      },
    );

    testWidgets("when the first change's box is clicked, "
        "then within motion.md's limit its removed line has folded away.", (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(boxOn(pickBox));
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      final within = tester.getTopLeft(codeLine(keepFirst)).dy;
      await letPageSettle(tester);

      expect(within, tester.getTopLeft(codeLine(keepFirst)).dy);
    });

    testWidgets('when Mark file reviewed is clicked, '
        "then midway the picker's check is fading in over its dot.", (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(find.widgetWithText(Button, 'Mark file reviewed'));
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);

      final fades = [
        for (final fade in tester.widgetList<Opacity>(
          find.descendant(
            of: inReviewList(find.byType(ReviewFileMark)).first,
            matching: find.byType(Opacity),
          ),
        ))
          fade.opacity > 0 && fade.opacity < 1,
      ];
      expect(fades, [true, true]);
    });

    testWidgets('when Mark file reviewed is clicked, '
        'then the server marks the picker whole.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(find.widgetWithText(Button, 'Mark file reviewed'));
      await letPageSettle(tester);

      expect(marksAsked(backend), ['c1 c2 file ${ReviewPage.picker}']);
    });

    testWidgets(
      'when Mark file reviewed is clicked, '
      "then the picker's row is checked where it stands in the tree, its test's 1 change left the tree's last.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(find.widgetWithText(Button, 'Mark file reviewed'));
        await letPageSettle(tester);

        expect(
          (
            listed: reviewListed(tester).join(' / '),
            mark: markShown(tester, 'picker.dart'),
          ),
          (
            listed:
                '1 change to review / Files / Threads / Commits / In the review / '
                '2 files · +7 −1 / ruddr_flutter / 1 / lib/src/shell / '
                'picker.dart / test/shell / 1 / picker_test.dart / 1',
            mark: 'green check',
          ),
        );
      },
    );

    testWidgets("when the pill's › is clicked, "
        'then it reads 2 of 2, the second change in front of you.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(inReview(find.bySemanticsLabel('The change after')));
      await letPageSettle(tester);

      expect(
        (pill: pillOf(tester), front: lineRowOf(tester, keepFirst).front),
        (pill: '2 of 2', front: true),
      );
    });

    testWidgets(
      'when it opens, '
      'then Mark and go to the next stands on the ink with round ends, as Send.',
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        final mark = find.widgetWithText(Button, 'Mark and go to the next');
        expect(faceOf(tester, mark), inkFace(paletteOf(tester, mark)));
      },
    );

    testWidgets('when the pointer rests on Mark and go to the next, '
        'then its tip says so, naming Space.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mark = find.widgetWithText(Button, 'Mark and go to the next');

      await restOn(tester, mark);

      expect(
        tipSays(mark, 'Mark and go to the next', keys: 'Space'),
        findsOneWidget,
      );
    });

    testWidgets("when the pointer rests on the pill's ‹, "
        'then its tip says The change before, naming K.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final before = inReview(iconNamed('The change before'));

      await restOn(tester, before);

      expect(tipSays(before, 'The change before', keys: 'K'), findsOneWidget);
    });

    testWidgets("when the pointer rests on the pill's ›, "
        'then its tip says The change after, naming J.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final after = inReview(iconNamed('The change after'));

      await restOn(tester, after);

      expect(tipSays(after, 'The change after', keys: 'J'), findsOneWidget);
    });

    testWidgets('when Mark and go to the next is clicked, '
        'then the first change is marked, the second in front of you.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(find.widgetWithText(Button, 'Mark and go to the next'));
      await letPageSettle(tester);

      expect(
        (
          marks: marksAsked(backend).join(', '),
          front: lineRowOf(tester, keepFirst).front,
          pill: pillOf(tester),
        ),
        (marks: 'c1', front: true, pill: '1 of 1'),
      );
    });

    testWidgets(
      'when Mark and go to the next is clicked, '
      "then the second change's box wears the accent's ring, and no bar runs down its start (review-r5 v2).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(
          find.widgetWithText(Button, 'Mark and go to the next'),
        );
        await letPageSettle(tester);

        final drawn = accentOn(tester, keepBox);
        expect(
          (edge: drawn.edge, halo: drawn.halo > 0, bar: drawn.bar),
          (edge: true, halo: true, bar: false),
        );
      },
    );

    testWidgets(
      'when Mark and go to the next is clicked and half a short motion passes, '
      "then the second change's ring is on its way in, its halo partly drawn, its edge not yet the accent (review-r5 v2).",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(
          find.widgetWithText(Button, 'Mark and go to the next'),
        );
        await tester.pump();
        await tester.pump(midMotion);

        final drawn = accentOn(tester, keepBox);
        expect(
          (edge: drawn.edge, halo: drawn.halo > 0),
          (edge: false, halo: true),
        );
      },
    );

    testWidgets('when Space is pressed after a click on the code, '
        'then the change clicked is marked, the next in front of you.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(inReviewCode(find.text(pickFirst)));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await letPageSettle(tester);

      expect(
        (
          marks: marksAsked(backend).join(', '),
          front: lineRowOf(tester, keepFirst).front,
        ),
        (marks: 'c1', front: true),
      );
    });
  });

  group(
    "Given the review given the window, the picker's first change marked, its second in front of you,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
        ),
      );

      testWidgets('when Mark and go to the next is clicked, '
          "then the picker's test shows, its change in front of you.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(
          find.widgetWithText(Button, 'Mark and go to the next'),
        );
        await letPageSettle(tester);

        expect(
          (
            head: pathBarIn(tester).join('/'),
            front: lineRowOf(tester, testFirst).front,
          ),
          (head: ReviewPage.pickerTest, front: true),
        );
      });

      testWidgets(
        'when it opens, '
        'then the first change stands accepted, its removed line folded away, show diff at its first added line\'s end.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(codeShown(tester).take(6), [pickerAbove, ...pickAccepted]);
        },
      );

      testWidgets(
        'when show diff is clicked, '
        'then its diff shows again in its place, its signs back, hide diff at its removed line\'s end.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
          await letPageSettle(tester);

          expect(codeShown(tester).take(7), [
            ...pickerShown.take(3),
            '12 −     return ModelList(models); hide diff',
            ...pickerShown.skip(4).take(3),
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given the review given the window, nothing marked yet, and reduced motion, '
    "when the first change's box is clicked, "
    'then the next frame shows it accepted, its removed line gone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);

      await tester.tap(boxOn(pickBox));
      await tester.pump();
      await tester.pump();

      expect(
        (shown: codeShown(tester).take(6).join('\n'), moving: moving(tester)),
        (shown: [pickerAbove, ...pickAccepted].join('\n'), moving: false),
      );
    },
  );

  group('Given the review given the window, Commits picked,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      "when the first commit is opened in History and its Review its changes clicked, "
      'then the code shows its one change, the line the second commit wrote in it faded, the lines around it not.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        await reviewCommitOf(tester, 'Pick a model by its name');

        expect(lensHeads(tester), ['${ReviewPage.picker} 1 change']);
        expect(
          (
            own: lineOpacityOf(tester, firstWrote),
            around: lineOpacityOf(tester, pickFirst),
            other: lineOpacityOf(tester, secondWrote) < 1,
          ),
          (own: 1.0, around: 1.0, other: true),
        );
      },
    );
  });

  group(
    "Given the review given the window, its first commit's changes made the lens from History,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets('when Mark commit reviewed is clicked, '
          "then the server marks the commit's change.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
        await reviewCommitOf(tester, 'Pick a model by its name');

        await tester.tap(find.widgetWithText(Button, 'Mark commit reviewed'));
        await letPageSettle(tester);

        expect(marksAsked(backend), ['c1 commit a1a1a1a']);
      });
    },
  );

  group(
    'Given the review given the window, its second commit landed since your review,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
            ),
          ),
        ),
      );

      testWidgets(
        'when Since your review is clicked, '
        "then the code shows the changes it touched, in both files, the first commit's lines faded.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(sinceLens);
          await letPageSettle(tester);

          expect(lensHeads(tester), [
            '${ReviewPage.picker} 2 changes',
            '${ReviewPage.pickerTest} 1 change',
          ]);
          expect(
            (
              first: lineOpacityOf(tester, firstWrote) < 1,
              second: lineOpacityOf(tester, '    state = model;'),
            ),
            (first: true, second: 1.0),
          );
        },
      );

      testWidgets('when Seen is clicked, '
          'then the server takes the commits since in, and the lens goes.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(inReview(find.text('Seen')));
        await letPageSettle(tester);

        expect(
          (
            seen: backend.reviewsSeen.join(', '),
            lens: sinceLens.evaluate().length,
          ),
          (seen: '${ReviewPage.id}', lens: 0),
        );
      });
    },
  );

  group('Given a review you never looked at,', () {
    late FakeBackend backend;

    setUp(
      () => backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(state: ReviewPage.stateOf(seenHead: null)),
      ),
    );

    testWidgets('when it opens, '
        'then the server says it was seen at its head.', (tester) async {
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(
        (
          seen: backend.reviewsSeen.join(', '),
          head: backend.reviewOf(ReviewPage.id)?.state.seenHead,
        ),
        (seen: '${ReviewPage.id}', head: ReviewPage.second),
      );
    });
  });
}
