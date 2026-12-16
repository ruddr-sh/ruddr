import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show CodeWrapButton;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/path_tree.dart' show PathTreeRow;
import 'package:ruddr_flutter/src/shell/review_history.dart'
    show HistoryCommitDetail, HistoryDiffLine;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_details.dart' show flashesAsFramesPass, flashesOnce;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_code_test.dart' show firstWrote, lensHeads, pickBox, secondWrote;

// History as the first design's (A154; review.md, *Round 4*, Commits, as the first design's
// History): the review's commits on one line, newest first, a dot on each
// while it has changes to review, green with its check once reviewed; a
// flag where your last review stood; a dashed ring where a force push
// replaced commits, the replaced ones under it; the open commit on its own
// ground, its facts, its message, Review its changes, Only its changes and
// its files, a file's diff opening under it; All changes or Since your
// review over it, and Review what's new in its head.

/// The line the second commit wrote in the picker's build, which Go to it
/// in this review lands on.
const _secondReturn = '    return ModelList(models, picked: picked);';

void main() {
  group(
    "Given the picker's review given the window, its first commit's change reviewed, your last review after it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              marked: {'c1'},
              seenAt: ReviewPage.seenAt,
              seen: [ReviewPage.seenAfterFirst],
            ),
          ),
        ),
      );

      testWidgets(
        'when Commits and then History are clicked, '
        "then History's line reads the second commit with its 2 changes left, your review, then the first commit checked.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          expect(historyShown(tester), [
            [
              'left',
              'fix',
              'Keep the picked model once',
              'c2c2c2c',
              'app-implementer · 13:30 · 3 changes',
              '2',
            ],
            ['flag', 'Your review  Nov 6, 13:20'],
            [
              'done',
              'feat',
              'Pick a model by its name',
              'a1a1a1a',
              'app-implementer · 13:10 · 1 change',
            ],
          ]);
        },
      );

      testWidgets(
        'when Commits is clicked, '
        "then the list's line reads the same, each commit's day in place of its time.",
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
              '2',
            ],
            ['flag', 'Your review  Nov 6, 13:20'],
            ['done', 'feat', 'Pick a model by its name', 'a1a1a1a', 'Nov 6'],
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, its first commit's change reviewed, your last review after it at 13:20, and its folder seen alone since, at 13:31, "
    'when Commits and then History are clicked, '
    "then your review's flag says its folder's own time, 13:31 (S459; review-r5/p2 A).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              marked: {'c1'},
              seenAt: ReviewPage.seenAt,
              seen: [
                ReviewSeen(
                  head: ReviewPage.first,
                  after: ReviewPage.first,
                  at: DateTime(2026, 11, 6, 13, 31),
                ),
              ],
            ),
          ),
        ),
      );

      expect(historyShown(tester), [
        [
          'left',
          'fix',
          'Keep the picked model once',
          'c2c2c2c',
          'app-implementer · 13:30 · 3 changes',
          '2',
        ],
        ['flag', 'Your review  Nov 6, 13:31'],
        [
          'done',
          'feat',
          'Pick a model by its name',
          'a1a1a1a',
          'app-implementer · 13:10 · 1 change',
        ],
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, none of its changes marked, its list on Commits, "
    "when the box on the picker's first change is clicked, "
    "then the list's line checks the first commit, and the second counts its 2 changes left.",
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);

      await tester.tap(boxOn(pickBox));
      await letPageSettle(tester);

      expect(historyListShown(tester), [
        ['left', 'fix', 'Keep the picked model once', 'c2c2c2c', 'Nov 6', '2'],
        ['done', 'feat', 'Pick a model by its name', 'a1a1a1a', 'Nov 6'],
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its branch force-pushed after its first commit, two commits replaced, "
    'when Commits and then History are clicked, '
    'then the push stands between the second commit and the first, the two commits it replaced under it, newest first.',
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(pushes: [ReviewPage.pushOntoFirst]),
        ),
      );

      expect(historyShown(tester), [
        [
          'left',
          'fix',
          'Keep the picked model once',
          'c2c2c2c',
          'app-implementer · 13:30 · 3 changes',
          '3',
        ],
        [
          'push',
          'Force-pushed',
          'e5e5e5e · Nov 6 · 2 commits replaced',
          'e5e5e5e',
          'test: Pick the model twice',
          'Dana Reyes · Nov 6',
          'f4f4f4f',
          'fix: Keep the model',
          'Dana Reyes · Nov 6',
        ],
        [
          'left',
          'feat',
          'Pick a model by its name',
          'a1a1a1a',
          'app-implementer · 13:10 · 1 change',
          '1',
        ],
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, your last review after f4f4f4f, the older of the two commits a force push then replaced, "
    'when Commits and then History are clicked, '
    'then your review stands between the two commits it replaced, e5e5e5e over it under the push, f4f4f4f under it.',
    (tester) async {
      const older = 'f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4';
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            pushes: [ReviewPage.pushOntoFirst],
            state: ReviewPage.stateOf(
              since: [ReviewPage.second],
              seenHead: older,
              seenAt: DateTime(2026, 11, 6, 13, 15),
              seen: [const ReviewSeen(head: older, after: older)],
            ),
          ),
        ),
      );

      expect(historyShown(tester), [
        [
          'left',
          'fix',
          'Keep the picked model once',
          'c2c2c2c',
          'app-implementer · 13:30 · 3 changes',
          '3',
        ],
        [
          'push',
          'Force-pushed',
          'e5e5e5e · Nov 6 · 2 commits replaced',
          'e5e5e5e',
          'test: Pick the model twice',
          'Dana Reyes · Nov 6',
        ],
        ['flag', 'Your review  Nov 6, 13:15'],
        ['replaced', 'f4f4f4f', 'fix: Keep the model', 'Dana Reyes · Nov 6'],
        [
          'left',
          'feat',
          'Pick a model by its name',
          'a1a1a1a',
          'app-implementer · 13:10 · 1 change',
          '1',
        ],
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its branch force-pushed from e5e5e5e to its head, back to e5e5e5e, then to its head again, "
    'when Commits and then History are clicked, '
    'then each of the three pushes stands on its line.',
    (tester) async {
      final away = ReviewPage.pushOntoFirst;
      final back = ReviewPush(
        at: away.at.add(const Duration(minutes: 1)),
        was: away.head,
        head: away.was,
        onto: ReviewPage.first,
        replaced: [ReviewPage.secondCommit],
      );
      final again = ReviewPush(
        at: away.at.add(const Duration(minutes: 2)),
        was: away.was,
        head: away.head,
        onto: away.onto,
        replaced: away.replaced,
      );
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(pushes: [away, back, again]),
        ),
      );

      expect(inHistory(find.text('Force-pushed')), findsNWidgets(3));
    },
  );

  testWidgets(
    "Given the picker's review given the window, work not committed yet over its second commit, its list on Commits, "
    'when its Not committed row is clicked, '
    'then History stands it open: not committed, over the second commit, with its 1 change to review.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            commits: [
              ReviewPage.firstCommit,
              ReviewPage.secondCommit,
              _working(
                sha: 'a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7',
                at: DateTime(2026, 11, 6, 13, 40),
                changes: const ['c2'],
              ),
            ],
          ),
        ),
      );
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);

      await tester.tap(inReviewList(find.text('Not committed')));
      await letPageSettle(tester);

      expect(historyDetailShown(tester).take(8), [
        'Commit',
        'Not committed',
        'Parent',
        'c2c2c2c',
        'Date',
        'Fri, Nov 6, 2026, 13:40',
        'Not committed',
        'Review its changes · 1',
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, the picker renamed to lib/src/chats/model_picker.dart after its second commit, git reading what the second alone changed, "
    "when History opens, the second commit, its picker.dart and its diff's Go to it in this review are clicked, and the frames pass as the code goes there, "
    'then History gives the code its place back, and the line the second commit wrote flashes once as the code lands on it.',
    (tester) async {
      const renamed = 'lib/src/chats/model_picker.dart';
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: const [
              ReviewFile(
                path: renamed,
                from: ReviewPage.picker,
                status: ReviewFileStatus.renamed,
                changes: [ReviewPage.pickChange, ReviewPage.keepChange],
              ),
              ReviewFile(
                path: ReviewPage.pickerTest,
                status: ReviewFileStatus.added,
                changes: [ReviewPage.testChange],
              ),
            ],
            commits: [
              ReviewPage.firstCommit,
              ReviewPage.secondCommit,
              ReviewCommit(
                sha: 'b6b6b6b6b6b6b6b6b6b6b6b6b6b6b6b6b6b6b6b6',
                subject: 'refactor: Move the picker to chats',
                author: 'Dana Reyes',
                at: DateTime(2026, 11, 6, 13, 35),
                files: const [renamed],
                parents: const [ReviewPage.second],
              ),
            ],
          ),
          commitDiffs: [ReviewPage.secondDiff],
        ),
      );
      await tester.tap(inHistory(find.text('Keep the picked model once')));
      await letPageSettle(tester);
      await tester.tap(
        find.descendant(of: historyDetail, matching: find.text('picker.dart')),
      );
      await letPageSettle(tester);

      await tester.tap(
        find.descendant(
          of: historyDiffOf(ReviewPage.picker),
          matching: find.text('Go to it in this review'),
        ),
      );
      final flashes = await flashesAsFramesPass(
        tester,
        _secondReturn,
        frames: 16,
        step: Motion.full.short ~/ 4,
      );

      expect(
        (history: reviewHistory.evaluate().length, once: flashesOnce(flashes)),
        (history: 0, once: true),
      );
    },
  );

  group(
    "Given the picker's review given the window, git reading what its second commit alone changed,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = ReviewPage.backend(commitDiffs: [ReviewPage.secondDiff]),
      );

      testWidgets(
        'when Commits and then History are clicked, '
        'then the second commit stands open under its row: its commit, parent, author and date, its message, its two buttons, then its two files.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          expect(historyDetailShown(tester), [
            'Commit',
            ReviewPage.second,
            'Parent',
            'a1a1a1a',
            'Author',
            'app-implementer',
            'Date',
            'Fri, Nov 6, 2026, 13:30',
            'fix: Keep the picked model once\n\n'
                'Picking the model you have keeps nothing.',
            'Review its changes · 3',
            'Only its changes',
            '2 files',
            '+6 −0',
            'ruddr_flutter',
            'lib/src/shell',
            'picker.dart',
            '+3 −0',
            'test/shell',
            'picker_test.dart',
            '+3 −0',
          ]);
        },
      );

      testWidgets('when History opens and its parent a1a1a1a is clicked, '
          'then the first commit stands open in its place.', (tester) async {
        await openHistoryExpanded(tester, backend);

        await tester.tap(
          find.descendant(of: historyDetail, matching: find.text('a1a1a1a')),
        );
        await letPageSettle(tester);

        expect(historyDetailShown(tester).take(2), [
          'Commit',
          ReviewPage.first,
        ]);
      });

      testWidgets(
        'when History opens and its Review its changes is clicked, '
        "then the code shows the second commit's 3 changes, the line the first wrote faded.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(reviewItsChanges);
          await letPageSettle(tester);

          expect(
            (
              heads: lensHeads(tester).join(' / '),
              first: lineOpacityOf(tester, firstWrote) < 1,
              second: lineOpacityOf(tester, secondWrote),
            ),
            (
              heads:
                  '${ReviewPage.picker} 2 changes / '
                  '${ReviewPage.pickerTest} 1 change',
              first: true,
              second: 1.0,
            ),
          );
        },
      );

      testWidgets(
        'when History opens and its Only its changes is clicked, '
        'then a diff of each of its two files opens under it, the lines it alone wrote numbered at the first commit and at it.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.widgetWithText(Button, 'Only its changes'),
            ),
          );
          await letPageSettle(tester);

          expect(historyDiffsShown(tester), [
            [
              ReviewPage.picker,
              '12 12 · final picked = ref.watch(pickedProvider);',
              '· 13 + return ModelList(models, picked: picked);',
              '13 14 · }',
              '40 41 · void pick(Model model) {',
              '· 42 + if (model == state) return;',
              '· 43 + state = model;',
              '41 44 · _keep(model);',
            ],
            [
              ReviewPage.pickerTest,
              '· 1 + void main() {',
              "· 2 + test('Given a model picked, …', () {});",
              '· 3 + }',
            ],
          ]);
        },
      );

      testWidgets('when History opens and picker.dart is clicked in its files, '
          'then its diff alone opens under it.', (tester) async {
        await openHistoryExpanded(tester, backend);

        await tester.tap(
          find.descendant(
            of: historyDetail,
            matching: find.text('picker.dart'),
          ),
        );
        await letPageSettle(tester);

        expect(
          [for (final diff in historyDiffsShown(tester)) diff.first],
          [ReviewPage.picker],
        );
      });

      testWidgets(
        'when History opens and picker.dart then picker_test.dart are clicked in its files, '
        "then picker_test.dart's diff alone shows under it, its row alone marked.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker.dart'),
            ),
          );
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker_test.dart'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              diffs: [
                for (final diff in historyDiffsShown(tester)) diff.first,
              ].join(', '),
              marked: markedFilesOf(tester).join(', '),
            ),
            (diffs: ReviewPage.pickerTest, marked: 'picker_test.dart'),
          );
        },
      );

      testWidgets(
        'when History opens and picker.dart is clicked in its files twice, '
        "then picker.dart's diff still shows under it.",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          final picker = find.descendant(
            of: historyDetail,
            matching: find.text('picker.dart'),
          );

          await tester.tap(picker);
          await letPageSettle(tester);
          await tester.tap(picker);
          await letPageSettle(tester);

          expect(
            [for (final diff in historyDiffsShown(tester)) diff.first],
            [ReviewPage.picker],
          );
        },
      );

      testWidgets(
        'when History opens, its Only its changes is clicked and then picker.dart in its files, '
        "then picker.dart's diff alone shows under it.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.widgetWithText(Button, 'Only its changes'),
            ),
          );
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker.dart'),
            ),
          );
          await letPageSettle(tester);

          expect(
            [for (final diff in historyDiffsShown(tester)) diff.first],
            [ReviewPage.picker],
          );
        },
      );

      testWidgets(
        "when History opens, picker.dart's diff is opened and then its Close is clicked, "
        'then no diff stands under the commit.',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker.dart'),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: historyDiffOf(ReviewPage.picker),
              matching: find.bySemanticsLabel('Close'),
            ),
          );
          await letPageSettle(tester);

          expect(historyDiffsShown(tester), isEmpty);
        },
      );

      testWidgets(
        "when History opens, picker.dart's diff is opened, its Go to it in this review clicked, and the frames pass as the code goes there, "
        'then History gives the code its place back, and the line the commit wrote flashes once as the code lands on it, in sight.',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker.dart'),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: historyDiffOf(ReviewPage.picker),
              matching: find.text('Go to it in this review'),
            ),
          );
          final flashes = await flashesAsFramesPass(
            tester,
            _secondReturn,
            frames: 16,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              history: reviewHistory.evaluate().length,
              once: flashesOnce(flashes),
              inSight: tester
                  .getRect(reviewCode)
                  .contains(tester.getCenter(codeLine(_secondReturn))),
            ),
            (history: 0, once: true, inSight: true),
          );
        },
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files and its motion is midway, '
        'then its diff has opened part of its height.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker.dart'),
            ),
          );
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);

          final diff = historyDiffOf(ReviewPage.picker);
          final shown = tester
              .getRect(diff)
              .intersect(uncutOf(tester, diff))
              .height;
          expect(
            (opening: shown > 0, partway: shown < tester.getSize(diff).height),
            (opening: true, partway: true),
          );
        },
      );

      testWidgets('when History opens and picker.dart is clicked in its files, '
          'then its diff has opened whole within the motion limit.', (
        tester,
      ) async {
        await openHistoryExpanded(tester, backend);

        await tester.tap(
          find.descendant(
            of: historyDetail,
            matching: find.text('picker.dart'),
          ),
        );
        await tester.pump();
        final moved = await settle(tester);

        final diff = historyDiffOf(ReviewPage.picker);
        expect(
          (
            whole:
                tester.getRect(diff).intersect(uncutOf(tester, diff)).height ==
                tester.getSize(diff).height,
            inTime: moved <= motionLimit,
          ),
          (whole: true, inTime: true),
        );
      });

      testWidgets(
        'when History opens, the first commit is clicked and its motion is midway, '
        "then the first's detail has opened part of its height.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(inHistory(find.text('Pick a model by its name')));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);

          final detail = inHistory(
            find.byWidgetPredicate(
              (widget) =>
                  widget is HistoryCommitDetail &&
                  widget.commit.sha == ReviewPage.first,
            ),
          );
          final shown = tester
              .getRect(detail)
              .intersect(uncutOf(tester, detail))
              .height;
          expect(
            (
              opening: shown > 0,
              partway: shown < tester.getSize(detail).height,
            ),
            (opening: true, partway: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading what its second commit alone changed, and reduced motion, "
    'when History opens and picker.dart is clicked in its files, '
    'then the next frame shows its diff whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [ReviewPage.secondDiff]),
      );

      await tester.tap(
        find.descendant(of: historyDetail, matching: find.text('picker.dart')),
      );
      await tester.pump();
      await tester.pump();

      final diff = historyDiffOf(ReviewPage.picker);
      expect(
        (
          whole:
              tester.getRect(diff).intersect(uncutOf(tester, diff)).height ==
              tester.getSize(diff).height,
          moving: moving(tester),
        ),
        (whole: true, moving: false),
      );
    },
  );

  group(
    "Given the picker's review given the window, its second commit landed since your review,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
              seenAt: ReviewPage.seenAt,
              seen: [ReviewPage.seenAfterFirst],
            ),
          ),
        ),
      );

      testWidgets(
        'when Commits is clicked, '
        'then its radios read All changes and Since your review, each with its 3 changes, All changes on.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(historyRadiosShown(tester), [
            'on All changes 3',
            'off Since your review 3',
          ]);
        },
      );

      testWidgets(
        'when Commits and then Since your review are clicked, '
        "then the code shows the changes the second commit touched, the first commit's lines faded, Since your review on.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('Since your review')));
          await letPageSettle(tester);

          expect(
            (
              heads: lensHeads(tester).join(' / '),
              first: lineOpacityOf(tester, firstWrote) < 1,
              radios: historyRadiosShown(tester).join(' / '),
            ),
            (
              heads:
                  '${ReviewPage.picker} 2 changes / '
                  '${ReviewPage.pickerTest} 1 change',
              first: true,
              radios: 'off All changes 3 / on Since your review 3',
            ),
          );
        },
      );

      testWidgets(
        "when History opens and its head's Review what's new · 3 is clicked, "
        "then the code shows the changes the second commit touched, the first commit's lines faded.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(
            inReview(find.widgetWithText(Button, "Review what's new · 3")),
          );
          await letPageSettle(tester);

          expect(
            (
              heads: lensHeads(tester).join(' / '),
              first: lineOpacityOf(tester, firstWrote) < 1,
            ),
            (
              heads:
                  '${ReviewPage.picker} 2 changes / '
                  '${ReviewPage.pickerTest} 1 change',
              first: true,
            ),
          );
        },
      );

      testWidgets(
        'when it opens, '
        "then the bar's Since your review counts the 3 changes the second commit touched.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(tester.getSemantics(sinceLens).label, 'Since your review, 3');
        },
      );
    },
  );

  group(
    "Given the picker's review given the window, a commit of generated code alone landed since your review,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: const [
              ReviewFile(path: ReviewPage.picker, changes: [_firstOnly]),
              ReviewFile(
                path: _generated,
                generated: true,
                changes: [
                  ReviewChange(
                    id: 'generated',
                    newCount: 1,
                    commits: [ReviewPage.second],
                    lines: [],
                  ),
                ],
              ),
            ],
            commits: [
              ReviewPage.firstCommit,
              ReviewCommit(
                sha: ReviewPage.second,
                subject: 'chore: Generate the picker',
                author: 'app-implementer',
                at: DateTime(2026, 11, 6, 13, 30),
                files: const [_generated],
                changes: const ['generated'],
                parents: const [ReviewPage.first],
              ),
            ],
            state: const ReviewState(
              head: ReviewPage.second,
              since: [ReviewPage.second],
              seenHead: ReviewPage.first,
              seen: [ReviewPage.seenAfterFirst],
              commits: [
                ReviewRow(key: ReviewPage.second, group: ReviewGroup.generated),
              ],
            ),
          ),
        ),
      );

      testWidgets(
        'when Commits is clicked, '
        'then its radios read All changes with its 1 change, on, and Since your review counting none.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(historyRadiosShown(tester), [
            'on All changes 1',
            'off Since your review 0',
          ]);
        },
      );

      testWidgets('when it opens, '
          "then the bar's Since your review stands, counting none.", (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(tester.getSemantics(sinceLens).label, 'Since your review, 0');
      });
    },
  );

  group(
    "Given the picker's review given the window, and the server failing its read of what the second commit alone changed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(commitDiffs: [ReviewPage.secondDiff])
          ..reviewCommitDiffFailures[null] = TimeoutException(
            'Not answered',
            const Duration(seconds: 20),
          ),
      );

      testWidgets('when Commits and then History are clicked, '
          "then the open commit's files say they couldn't be read, and why.", (
        tester,
      ) async {
        await openHistoryExpanded(tester, backend);

        expect(
          (
            failed: find
                .descendant(
                  of: historyDetail,
                  matching: find.text("Couldn't read its files"),
                )
                .evaluate()
                .length,
            why: find
                .descendant(
                  of: historyDetail,
                  matching: find.text("The server didn't answer in 20 s"),
                )
                .evaluate()
                .length,
          ),
          (failed: 1, why: 1),
        );
      });

      testWidgets(
        "when History opens, the server then answers, and the line saying its files couldn't be read is clicked, "
        'then the open commit counts the 6 lines its two files add, as its diff reads them, and the line is gone.',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          backend.reviewCommitDiffFailures.clear();

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text("Couldn't read its files"),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              read: historyDetailShown(tester).contains('+6 −0'),
              failed: historyDetailShown(
                tester,
              ).contains("Couldn't read its files"),
            ),
            (read: true, failed: false),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, and a slow server reading what its second commit alone changed, "
    'when Commits and then History are clicked, and the read has been on its way a while, '
    'then the open commit says it reads its files, beside the 2 files the review knows it by.',
    (tester) async {
      final backend = ReviewPage.backend(commitDiffs: [ReviewPage.secondDiff])
        ..reviewCommitDiffHeld = Completer<void>().future;
      await openHistoryExpanded(tester, backend);

      await tester.pump(onItsWayAfter);

      final shown = historyDetailShown(tester);
      expect(
        (
          files: shown.contains('2 files'),
          reading: shown.contains('Reading its files…'),
        ),
        (files: true, reading: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, work not committed yet over its second commit, open in History, "
    'when the agent saves another edit to it, '
    'then History keeps it open, now with its 2 changes to review.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          commits: [
            ReviewPage.firstCommit,
            ReviewPage.secondCommit,
            _working(
              sha: 'a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7',
              at: DateTime(2026, 11, 6, 13, 40),
              changes: const ['c2'],
            ),
          ],
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('Not committed')));
      await letPageSettle(tester);

      backend.tellReview(
        ReviewPage.reviewOf(
          commits: [
            ReviewPage.firstCommit,
            ReviewPage.secondCommit,
            _working(
              sha: 'b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8',
              at: DateTime(2026, 11, 6, 13, 41),
              changes: const ['c2', 'c3'],
            ),
          ],
        ),
      );
      await letPageSettle(tester);

      expect(historyDetailShown(tester).take(8), [
        'Commit',
        'Not committed',
        'Parent',
        'c2c2c2c',
        'Date',
        'Fri, Nov 6, 2026, 13:41',
        'Not committed',
        'Review its changes · 2',
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, work not committed yet writing the picker's line 20, made the lens by Not committed's Review its changes, "
    'when the agent saves another edit, writing line 20 anew, '
    'then the lens shows line 20 as the new edit wrote it, the old one gone.',
    (tester) async {
      const before = '  final label = "A picked model";';
      const after = '  final label = "The picked model";';
      final backend = ReviewPage.backend(
        review: _workingReview(
          sha: 'a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7a7',
          change: 'edit-1',
          line: before,
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('Not committed')));
      await letPageSettle(tester);
      await tester.tap(reviewItsChanges);
      await letPageSettle(tester);

      backend.tellReview(
        _workingReview(
          sha: 'b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8b8',
          change: 'edit-2',
          line: after,
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          now: codeLine(after).evaluate().length,
          was: codeLine(before).evaluate().length,
        ),
        (now: 1, was: 0),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, its branch force-pushed to e5e5e5e, then back to its head, and your last review after its head since, "
    'when Commits and then History are clicked, '
    'then your review stands over the second commit, the head pushed back, and over neither push.',
    (tester) async {
      final back = ReviewPage.pushOntoFirst;
      final away = ReviewPush(
        at: back.at.subtract(const Duration(minutes: 1)),
        was: back.head,
        head: back.was,
        onto: ReviewPage.first,
        replaced: [ReviewPage.secondCommit],
      );
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            pushes: [away, back],
            state: ReviewPage.stateOf(
              seenAt: DateTime(2026, 11, 6, 13, 31),
              seen: const [
                ReviewSeen(head: ReviewPage.second, after: ReviewPage.second),
              ],
            ),
          ),
        ),
      );

      expect(historyShown(tester), [
        ['flag', 'Your review  Nov 6, 13:31'],
        [
          'left',
          'fix',
          'Keep the picked model once',
          'c2c2c2c',
          'app-implementer · 13:30 · 3 changes',
          '3',
        ],
        [
          'push',
          'Force-pushed',
          'e5e5e5e · Nov 6 · 2 commits replaced',
          'e5e5e5e',
          'test: Pick the model twice',
          'Dana Reyes · Nov 6',
          'f4f4f4f',
          'fix: Keep the model',
          'Dana Reyes · Nov 6',
        ],
        [
          'push',
          'Force-pushed',
          'c2c2c2c · Nov 6 · 1 commit replaced',
          'c2c2c2c',
          'fix: Keep the picked model once',
          'app-implementer · Nov 6',
        ],
        [
          'left',
          'feat',
          'Pick a model by its name',
          'a1a1a1a',
          'app-implementer · 13:10 · 1 change',
          '1',
        ],
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading the second commit's test as a file too long to show, and the server failing its read of that file's lines in 20 s, "
    'when History opens and picker_test.dart is clicked in its files, '
    "then its diff says it couldn't read picker_test.dart, and why.",
    (tester) async {
      final backend =
          ReviewPage.backend(
              commitDiffs: [
                const ReviewCommitDiff(
                  key: ReviewPage.second,
                  sha: ReviewPage.second,
                  parent: ReviewPage.first,
                  files: [
                    ReviewFile(
                      path: ReviewPage.pickerTest,
                      status: ReviewFileStatus.added,
                      changes: [
                        ReviewChange(
                          id: 'c3',
                          newStart: 1,
                          newCount: 3,
                          lines: [],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            )
            ..reviewCommitDiffFailures[ReviewPage.pickerTest] =
                TimeoutException('Not answered', const Duration(seconds: 20));
      await openHistoryExpanded(tester, backend);

      await tester.tap(
        find.descendant(
          of: historyDetail,
          matching: find.text('picker_test.dart'),
        ),
      );
      await letPageSettle(tester);

      final diff = historyDiffOf(ReviewPage.pickerTest);
      expect(
        (
          failed: find
              .descendant(
                of: diff,
                matching: find.text("Couldn't read ${ReviewPage.pickerTest}"),
              )
              .evaluate()
              .length,
          why: find
              .descendant(
                of: diff,
                matching: find.text("The server didn't answer in 20 s"),
              )
              .evaluate()
              .length,
        ),
        (failed: 1, why: 1),
      );
    },
  );

  group(
    "Given the picker's review given the window, git reading the second commit's change to the picker as one line far wider than History,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          commitDiffs: [
            const ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [
                ReviewFile(
                  path: ReviewPage.picker,
                  changes: [
                    ReviewChange(
                      id: 'second-1',
                      oldStart: 12,
                      newStart: 13,
                      newCount: 1,
                      commits: [ReviewPage.second],
                      lines: [
                        ReviewLine(
                          kind: ReviewLineKind.added,
                          newLine: 13,
                          text: _wideLine,
                          commit: ReviewPage.second,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );

      testWidgets(
        'when History opens and picker.dart is clicked in its files, '
        'then the line wraps onto more rows inside its diff, its end in it.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker.dart'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              wraps: _rowsOf(tester, _wideLine) > 1,
              inside: tester
                  .getRect(historyDiffOf(ReviewPage.picker))
                  .contains(_endOf(tester, _wideLine)),
            ),
            (wraps: true, inside: true),
          );
        },
      );

      testWidgets(
        "when the code's Wrap is clicked off, History opens, picker.dart is clicked in its files and its line is dragged to its end, "
        'then the line stands on one row, its end come inside its diff.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(find.bySemanticsLabel(CodeWrapButton.label));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: historyDetail,
              matching: find.text('picker.dart'),
            ),
          );
          await letPageSettle(tester);
          await tester.dragFrom(
            tester.getTopLeft(_lineOf(_wideLine)) + const Offset(120, 9),
            const Offset(-4000, 0),
          );
          await letPageSettle(tester);

          expect(
            (
              rows: _rowsOf(tester, _wideLine),
              inside: tester
                  .getRect(historyDiffOf(ReviewPage.picker))
                  .contains(_endOf(tester, _wideLine)),
            ),
            (rows: 1, inside: true),
          );
        },
      );
    },
  );
}

/// The work not committed yet over the second commit, in the picker, as
/// git reads it at [sha] at [at], the agent having saved its [changes].
ReviewCommit _working({
  required String sha,
  required DateTime at,
  required List<String> changes,
}) => ReviewCommit(
  sha: sha,
  subject: '',
  author: '',
  at: at,
  files: const [ReviewPage.picker],
  changes: changes,
  uncommitted: true,
);

/// The picker's review with work not committed yet over its second
/// commit, as git reads it at [sha]: its [change] writing [line] as the
/// picker's line 20, after the first commit's change.
Review _workingReview({
  required String sha,
  required String change,
  required String line,
}) => ReviewPage.reviewOf(
  files: [
    ReviewFile(
      path: ReviewPage.picker,
      uncommitted: true,
      changes: [
        ReviewPage.pickChange,
        ReviewChange(
          id: change,
          newStart: 20,
          newCount: 1,
          commits: [sha],
          lines: [
            ReviewLine(
              kind: ReviewLineKind.added,
              newLine: 20,
              text: line,
              commit: sha,
            ),
          ],
        ),
      ],
    ),
  ],
  commits: [
    ReviewPage.firstCommit,
    ReviewPage.secondCommit,
    _working(sha: sha, at: DateTime(2026, 11, 6, 13, 40), changes: [change]),
  ],
  state: ReviewState(head: sha),
);

/// The picker's change of the first commit alone, its class's line.
const _firstOnly = ReviewChange(
  id: 'first',
  newStart: 1,
  newCount: 1,
  commits: [ReviewPage.first],
  lines: [
    ReviewLine(
      kind: ReviewLineKind.added,
      newLine: 1,
      text: 'class Picker {}',
      commit: ReviewPage.first,
    ),
  ],
);

/// The picker's generated code.
const _generated = 'lib/picker.g.dart';

/// A line of the picker far wider than History stands.
const _wideLine =
    '    final note = "a model picked once keeps its name, '
    'its provider, its window and its effort, and the next chat '
    'starts on it, whichever chat it was picked in, and the one after '
    'that, until another model is picked in its place, kept for the next";';

/// History's diff line reading [text].
Finder _lineOf(String text) => find.ancestor(
  of: inHistory(find.text(text)),
  matching: find.byType(HistoryDiffLine),
);

/// Where the last letter of History's diff line reading [text] ends, on
/// the screen, at the middle of its row.
Offset _endOf(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    inHistory(find.text(text)),
  );
  final end = TextPosition(offset: text.length);
  final caret = paragraph.getOffsetForCaret(end, Rect.zero);
  final height = paragraph.getFullHeightForCaret(end);
  return paragraph.localToGlobal(caret + Offset(-1, height / 2));
}

/// How many rows History's diff line reading [text] stands on, as its type
/// lays it out.
int _rowsOf(WidgetTester tester, String text) => {
  for (final box
      in tester
          .renderObject<RenderParagraph>(inHistory(find.text(text)))
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: text.length),
          ))
    box.top,
}.length;

/// The names of the open commit's files whose rows stand marked, as their
/// diffs show, in the order they stand.
List<String> markedFilesOf(WidgetTester tester) => [
  for (final row in tester.widgetList<PathTreeRow>(
    find.descendant(of: historyDetail, matching: find.byType(PathTreeRow)),
  ))
    if (row.selected) row.label,
];
