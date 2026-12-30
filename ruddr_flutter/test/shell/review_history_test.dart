import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart'
    show EditableText, Scrollable, Text, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind, Member;
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show CodeWrapButton;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show CodeLine, ReviewLineRow, ReviewPhoneLine, codeLineHeight;
import 'package:ruddr_flutter/src/shell/review_history.dart' show HistoryRow;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart' show Palette;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/app.dart' show turnWheel;
import '../support/code_cursor.dart'
    show blameOn, caretIn, clickWord, codeAcrossIn;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart' show TeamState;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_details.dart' show groundsAsFramesPass;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart' show CodeWork, withMembers;
import 'code_ground_test.dart' show groundUnder;
import 'review_code_test.dart' show firstWrote, lensHeads, pickBox, secondWrote;

// History as the first design's (A154; review.md, *Round 4*, Commits): the
// review's commits on one line, newest first, a dot on each
// while it has changes to review, green with its check once reviewed; a
// flag where your last review stood; a dashed ring where a force push
// replaced commits, the replaced ones under it; the open commit on its own
// ground with its header (round 5's *Commits*; A296), its message's body
// and Review its changes, then its files, each opening its lines under its
// row in the code view; All changes or Since your review over it, and
// Review what's new in its head.

/// The line the second commit wrote in the picker's build, which Go to it
/// in this review lands on.
const _secondReturn = '    return ModelList(models, picked: picked);';

/// The first commit's row in History, under the second's files.
final _firstCommitRow = find.ancestor(
  of: inHistory(find.text('Pick a model by its name')),
  matching: find.byType(HistoryRow),
);

/// How far the second commit's file at [path] stands open under its row:
/// how far the row under it stands from it, past [folded], as far as it
/// stands with the file folded; the picker's test the last, the first
/// commit's row under it.
double _openUnder(WidgetTester tester, String path, double folded) {
  final under = path == ReviewPage.picker
      ? historyFileRow(ReviewPage.pickerTest)
      : _firstCommitRow;
  return tester.getRect(under).top -
      tester.getRect(historyFileRow(path)).top -
      folded;
}

void main() {
  readsSemantics();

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
        "then History's line reads the second commit open, its header saying who wrote it, when and its sha, your review, then the first commit checked (round 5: a commit opens with its header).",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          expect(historyShown(tester), [
            [
              'left',
              'fix',
              'Keep the picked model once',
              'app-implementer · Nov 6, 13:30 · c2c2c2c',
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
          'app-implementer · Nov 6, 13:30 · c2c2c2c',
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
          'app-implementer · Nov 6, 13:30 · c2c2c2c',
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
          'app-implementer · Nov 6, 13:30 · c2c2c2c',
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

      expect(historyHeadShown(tester), [
        'Not committed',
        'Nov 6, 13:40',
        'Review its changes · 1',
      ]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, the picker renamed to lib/src/chats/model_picker.dart after its second commit, git reading what the second alone changed, "
    "when History opens, the second commit, its picker.dart and its diff's Go to it in this review are clicked, and the frames pass as the code goes there, "
    'then History gives the code its place back, and the cursor stands on the line the second commit wrote, on the one ground at every frame (L723).',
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
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      await tester.tap(
        inHistory(find.bySemanticsLabel('Go to it in this review')),
      );
      final drawn = await groundsAsFramesPass(
        tester,
        [_secondReturn],
        frames: 16,
        step: Motion.full.short ~/ 4,
      );

      expect(
        (
          history: reviewHistory.evaluate().length,
          cursor: caretIn(tester, reviewCode),
          drawn: drawn.single,
        ),
        (
          history: 0,
          cursor: (line: _secondReturn, offset: 0),
          drawn: (grounds: 1, flash: 0.0),
        ),
      );
    },
  );

  group(
    "Given the picker's review given the window, git reading what its second commit alone changed, and its files' texts at the first commit and at it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      testWidgets(
        'when Commits and then History are clicked, '
        'then the second commit opens with its header: its type and subject, who wrote it, when, its sha and its 2 files adding 6 lines, then its body and Review its changes · 3 (round 5: a commit opens with its header).',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          expect(historyHeadShown(tester), [
            'fix',
            'Keep the picked model once',
            'app-implementer · Nov 6, 13:30 · c2c2c2c · 2 files · +6 −0',
            'Picking the model you have keeps nothing.',
            'Review its changes · 3',
          ]);
        },
      );

      testWidgets(
        'when Commits and then History are clicked, '
        'then a screen reader hears that a click opens picker.dart with its row, and picker_test.dart with its own (A629).',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          expect(
            (
              picker: heardOf(tester, historyFileRow(ReviewPage.picker)).tip,
              its: heardOf(tester, historyFileRow(ReviewPage.pickerTest)).tip,
            ),
            (picker: 'Open picker.dart', its: 'Open picker_test.dart'),
          );
        },
      );

      testWidgets(
        'when History opens and picker.dart is clicked in its files, '
        'then a screen reader hears that a click folds it with its row (A629).',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          expect(
            heardOf(tester, historyFileRow(ReviewPage.picker)).tip,
            'Fold picker.dart',
          );
        },
      );

      testWidgets(
        'when Commits and then History are clicked, '
        'then its 2 files stand under its header, each by its folder and name, with the lines it adds, none open.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          expect(historyFilesShown(tester), [
            'shell/picker.dart +3 −0',
            'shell/picker_test.dart +3 −0',
          ]);
        },
      );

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
        'when History opens and picker.dart is clicked in its files, '
        'then its lines open under its row in the code view, numbered at the second commit, its changes among the lines around them, those folded (round 5: a file opens under its own row).',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          expect(
            (
              files: historyFilesShown(tester).join(' / '),
              code: historyCodeShown(tester).join(' / '),
              under:
                  tester.getRect(historyFileRow(ReviewPage.picker)).bottom <=
                  tester.getRect(historyLine(_secondReturn)).top,
            ),
            (
              files:
                  'open shell/picker.dart +3 −0 / '
                  'shell/picker_test.dart +3 −0',
              code:
                  '11 lines / '
                  '12     final picked = ref.watch(pickedProvider); / '
                  '13 +     return ModelList(models, picked: picked); / '
                  '14   } / '
                  '26 lines / '
                  '41   void pick(Model model) { / '
                  '42 +     if (model == state) return; / '
                  '43 +     state = model; / '
                  '44     _keep(model); / '
                  '1 line',
              under: true,
            ),
          );
        },
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files and its fold of 26 lines opened whole, '
        "then those lines show from the picker as it read at the second commit, from line 15, the fold gone (round 5: a file's lines open with their folds).",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.tap(
            inHistory(find.bySemanticsLabel(RegExp('^All 26 lines'))),
          );
          await letPageSettle(tester);

          final code = historyCodeShown(tester);
          expect(
            (
              first: code.contains("15   // The picker's line 15."),
              next: code.contains("16   // The picker's line 16."),
              folded: code.contains('26 lines'),
            ),
            (first: true, next: true, folded: false),
          );
        },
      );

      testWidgets(
        'when History opens and picker.dart then picker_test.dart are clicked in its files, '
        "then picker_test.dart's 3 lines alone show, under its row, its row alone open (round 5: one file open at a time, as L279).",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.tap(historyFileRow(ReviewPage.pickerTest));
          await letPageSettle(tester);

          expect(
            (
              files: historyFilesShown(tester).join(' / '),
              code: historyCodeShown(tester).join(' / '),
            ),
            (
              files:
                  'shell/picker.dart +3 −0 / '
                  'open shell/picker_test.dart +3 −0',
              code:
                  '1 + void main() { / '
                  "2 +   test('Given a model picked, …', () {}); / "
                  '3 + }',
            ),
          );
        },
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files, picker_test.dart after it, and the motion is midway, '
        "then picker.dart's lines have folded back into its row by the share picker_test.dart's have grown open under its own, both partway (A296: the old file folds in place as the new opens, on the code's one clock).",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          final pickerFolded = _openUnder(tester, ReviewPage.picker, 0);
          final testFolded = _openUnder(tester, ReviewPage.pickerTest, 0);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);
          final pickerWhole = historyOpenAtRest(tester, ReviewPage.picker);

          await tester.tap(historyFileRow(ReviewPage.pickerTest));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);

          final picker =
              _openUnder(tester, ReviewPage.picker, pickerFolded) / pickerWhole;
          final test =
              _openUnder(tester, ReviewPage.pickerTest, testFolded) /
              historyOpenAtRest(tester, ReviewPage.pickerTest);
          expect(
            (
              pickerPartway: picker > 0 && picker < 1,
              testPartway: test > 0 && test < 1,
              oneClock: (picker + test - 1).abs() < .01,
            ),
            (pickerPartway: true, testPartway: true, oneClock: true),
          );
        },
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files, picker_test.dart after it, and the frames pass as their lines move, '
        "then the commit's header and picker.dart's row stand where they stood in every frame (A296: the rows above them stand still).",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);
          ({double head, double row}) standing() => (
            head: tester.getRect(historyHead).top,
            row: tester.getRect(historyFileRow(ReviewPage.picker)).top,
          );
          final stood = standing();

          await tester.tap(historyFileRow(ReviewPage.pickerTest));
          final frames = await eachFrame(tester, motionLimit, standing);

          expect(frames.toSet(), {stood});
        },
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files and the frames pass as its lines open, '
        "then the commit's header and picker.dart's row stand where they stood in every frame (A296: the rows above them stand still).",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          ({double head, double row}) standing() => (
            head: tester.getRect(historyHead).top,
            row: tester.getRect(historyFileRow(ReviewPage.picker)).top,
          );
          final stood = standing();

          await tester.tap(historyFileRow(ReviewPage.picker));
          final frames = await eachFrame(tester, motionLimit, standing);

          expect(frames.toSet(), {stood});
        },
      );

      testWidgets(
        'when History opens and picker.dart is clicked in its files twice, '
        'then its lines fold back to its row, no file open (round 5: a click on the file folds it back).',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          expect(
            (
              files: historyFilesShown(tester).join(' / '),
              code: historyCodeShown(tester).join(' / '),
            ),
            (
              files:
                  'shell/picker.dart +3 −0 / '
                  'shell/picker_test.dart +3 −0',
              code: '',
            ),
          );
        },
      );

      testWidgets(
        "when History opens, picker.dart is clicked in its files, its Go to it in this review clicked, and the frames pass as the code goes there, "
        'then History gives the code its place back, and the cursor stands on the line the commit wrote, in sight, on the one ground at every frame (L723).',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.tap(
            inHistory(find.bySemanticsLabel('Go to it in this review')),
          );
          final drawn = await groundsAsFramesPass(
            tester,
            [_secondReturn],
            frames: 16,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (
              history: reviewHistory.evaluate().length,
              cursor: caretIn(tester, reviewCode),
              drawn: drawn.single,
              inSight: tester
                  .getRect(reviewCode)
                  .contains(tester.getCenter(codeLine(_secondReturn))),
            ),
            (
              history: 0,
              cursor: (line: _secondReturn, offset: 0),
              drawn: (grounds: 1, flash: 0.0),
              inSight: true,
            ),
          );
        },
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files and its motion is midway, '
        "then its lines have opened part of their height, picker_test.dart's row on its way down.",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          final folded = _openUnder(tester, ReviewPage.picker, 0);

          await tester.tap(historyFileRow(ReviewPage.picker));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);

          final opened = _openUnder(tester, ReviewPage.picker, folded);
          expect(
            (
              opening: opened > 0,
              partway: opened < historyOpenAtRest(tester, ReviewPage.picker),
            ),
            (opening: true, partway: true),
          );
        },
      );

      testWidgets('when History opens and picker.dart is clicked in its files, '
          'then its lines have opened whole within the motion limit.', (
        tester,
      ) async {
        await openHistoryExpanded(tester, backend);
        final folded = _openUnder(tester, ReviewPage.picker, 0);

        await tester.tap(historyFileRow(ReviewPage.picker));
        await tester.pump();
        final moved = await settle(tester);

        final opened = _openUnder(tester, ReviewPage.picker, folded);
        expect(
          (
            whole:
                (opened - historyOpenAtRest(tester, ReviewPage.picker)).abs() <
                .5,
            inTime: moved <= motionLimit,
          ),
          (whole: true, inTime: true),
        );
      });

      testWidgets(
        'when History opens, the first commit is clicked and its motion is midway, '
        "then what stands under the first's header has opened part of its height.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(inHistory(find.text('Pick a model by its name')));
          await tester.pump();
          await tester.pump();
          await tester.pump(midMotion);

          final more = inHistory(
            find.byWidgetPredicate(
              (widget) =>
                  widget is HistoryRow && widget.label == 'a1a1a1a message',
            ),
          );
          final shown = tester
              .getRect(more)
              .intersect(uncutOf(tester, more))
              .height;
          expect(
            (opening: shown > 0, partway: shown < tester.getSize(more).height),
            (opening: true, partway: true),
          );
        },
      );
    },
  );

  // A full-HD window, as the review's own fold test gives it
  // (review_fold_test.dart): in History's view of the drawing's window,
  // line 41 stands midway in the list's cache past the view's foot.
  testWidgets(
    "Given the picker's review given a full-HD window, git reading what its second commit alone changed, and its files' texts at the first commit and at it, "
    'when History opens, picker.dart is clicked in its files and its fold of 26 lines opened whole, '
    "then midway its lines are growing open, line 41 between where it stood and where it comes to rest (A296; motion.md: a fold's lines grow open from it).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
        size: wideWindow,
      );
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);
      final pick = historyLine('  void pick(Model model) {');
      final before = tester.getTopLeft(pick).dy;

      await tester.tap(
        inHistory(find.bySemanticsLabel(RegExp('^All 26 lines'))),
      );
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(pick).dy;
      await letPageSettle(tester);
      final after = tester.getTopLeft(pick).dy;

      expect(midway, inExclusiveRange(before, after));
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading what its second commit alone changed, its files' texts at the first commit and at it, and reduced motion, "
    'when History opens and picker.dart is clicked in its files, '
    'then the next frame shows its lines whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );
      final folded = _openUnder(tester, ReviewPage.picker, 0);

      await tester.tap(historyFileRow(ReviewPage.picker));
      await tester.pump();
      await tester.pump();

      final opened = _openUnder(tester, ReviewPage.picker, folded);
      expect(
        (
          whole:
              (opened - historyOpenAtRest(tester, ReviewPage.picker)).abs() <
              .5,
          moving: moving(tester),
        ),
        (whole: true, moving: false),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading what its second commit alone changed, its files' texts at the first commit and at it, and Dart's server's code of picker.dart at it, "
    'when History opens and picker.dart is clicked in its files, '
    "then its line 12 draws ref in the variables' ink and watch in the functions', as the code reads them (round 5: a file's lines open with their colours).",
    (tester) async {
      final backend = ReviewPage.backend(
        commitDiffs: [ReviewPage.secondDiffWhole],
        commitTexts: ReviewPage.secondTexts,
        commitCodes: {
          (ReviewPage.second, ReviewPage.picker): ReviewPage.pickerCode,
        },
      );
      await openHistoryExpanded(tester, backend);

      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      const line12 = '    final picked = ref.watch(pickedProvider);';
      final line = inHistory(lineTextReading(line12));
      final inks = Palette.of(tester.element(historyCode)).codeInks;
      expect(
        [colourOf(tester, line, 'ref'), colourOf(tester, line, 'watch')],
        [inks.variable, inks.function],
      );
    },
  );

  group(
    "Given the picker's review at its third commit, git reading what its second commit alone changed, its files' texts at the first commit and at it, and git blaming picker.dart's line 13 on the second commit there, and on the third at the review's head,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            ReviewPage.backend(
                review: ReviewPage.atThird(),
                commitDiffs: [ReviewPage.secondDiffWhole],
                commitTexts: ReviewPage.secondTexts,
                blames: {
                  ReviewPage.picker: CodeBlame(
                    path: ReviewPage.picker,
                    head: ReviewPage.third,
                    commits: const [
                      CodeBlameCommit(
                        sha: ReviewPage.third,
                        author: 'Dana Reyes',
                        subject: 'refactor: Move the picker',
                      ),
                    ],
                    lines: List.filled(ReviewPage.pickerAtHead.length, 0),
                  ),
                },
              )
              ..reviewCommitBlames[(
                ReviewPage.id,
                ReviewPage.second,
                ReviewPage.picker,
              )] = CodeBlame(
                path: ReviewPage.picker,
                head: ReviewPage.second,
                commits: const [
                  CodeBlameCommit(
                    sha: ReviewPage.second,
                    author: 'app-implementer',
                    subject: 'fix: Keep the picked model once',
                  ),
                ],
                lines: List.filled(ReviewPage.pickerAtHead.length, 0),
              ),
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files and a click puts the cursor on its line 13, '
        'then its line ends with the second commit, as git blames it there (round 5: blame at the commit).',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await clickWord(tester, historyCode, _secondReturn, 'ModelList');

          expect(
            blameOn(tester, historyCode, _secondReturn),
            'app-implementer • fix: Keep the picked model once',
          );
        },
      );

      testWidgets(
        'when History opens, picker.dart is clicked in its files, a note on its line 13 is written and sent, '
        'then the server keeps it on line 13 at the second commit, where it was written (round 5: notes at the commit).',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.tap(inHistory(find.text(_secondReturn)));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await letPageSettle(tester);
          await tester.enterText(
            inHistory(find.byType(EditableText)),
            'Why here?',
          );
          await tester.pump();
          await tester.tap(inHistory(find.text('Add note')));
          await letPageSettle(tester);

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                '$page ${entry.path} ${entry.address} ${entry.words}',
            ],
            [
              '${ReviewPage.id} ${ReviewPage.picker}:13 ${ReviewPage.second} Why here?',
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review at its third commit, your note on picker.dart's lines 42 and 43 written on the second commit, git reading what the second alone changed and its files' texts at the first commit and at it, "
    'when History opens and picker.dart is clicked in its files, '
    "then your note's card stands in History under line 43 (round 5: a file's lines open with their notes).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.atThird(),
          view: ReviewPage.viewOf([ReviewPage.note]),
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      final card = inHistory(
        find.byWidgetPredicate(
          (widget) => widget is NoteCard && widget.thread.note?.id == 'n1',
        ),
      );
      expect(
        (
          card: card.evaluate().length,
          under:
              tester.getRect(card).top >=
              tester.getRect(historyLine('    state = model;')).bottom,
        ),
        (card: 1, under: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading what its second commit alone changed, its files' texts at the first commit and at it, Dart's server's code of picker.dart at it, and its language saying of watch on line 12 there what it said at the second commit, "
    'when History opens, picker.dart is clicked in its files and the pointer rests on its watch on line 12 for the hover delay, '
    'then what the language said at the second commit shows (round 5: hovers at the commit).',
    (tester) async {
      const said = "The second commit's watch";
      final backend =
          ReviewPage.backend(
              commitDiffs: [ReviewPage.secondDiffWhole],
              commitTexts: ReviewPage.secondTexts,
              commitCodes: {
                (ReviewPage.second, ReviewPage.picker): ReviewPage.pickerCode,
              },
            )
            ..reviewCommitHovers[(
                  ReviewPage.second,
                  (
                    page: ReviewPage.id,
                    path: ReviewPage.picker,
                    side: CodeSide.head,
                    line: 12,
                    start: 23,
                  ),
                )] =
                said;
      await openHistoryExpanded(tester, backend);
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        wordIn(
          tester,
          inHistory(
            lineTextReading('    final picked = ref.watch(pickedProvider);'),
          ),
          'watch',
        ),
      );
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);
      final shown = find
          .descendant(
            of: theHover,
            matching: find.textContaining(said, findRichText: true),
          )
          .evaluate()
          .length;
      await mouse.removePointer();

      expect(shown, 1);
    },
  );

  group(
    "Given the picker's review given the window, git reading its second commit as adding helpers.dart, sixty lines long,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [ReviewPage.helpersFile],
            ),
          ],
        ),
      );

      testWidgets(
        'when History opens, helpers.dart is clicked in its files and History is taken to its foot, '
        "then the second commit's header and helpers.dart's row stand at History's top, one over the other (round 5: scrolled down, the commit and the file stand at the top).",
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.helpersFile.path));
          await letPageSettle(tester);

          await takeCodeInToFoot(tester, historyCode);

          final head = tester.getRect(historyHead);
          final row = tester.getRect(
            historyFileRow(ReviewPage.helpersFile.path),
          );
          expect(
            (
              scrolled: codeScrollIn(tester, historyCode).pixels > head.height,
              head: head.top == tester.getRect(reviewHistory).top,
              row: row.top >= head.bottom && row.top - head.bottom < row.height,
            ),
            (scrolled: true, head: true, row: true),
          );
        },
      );

      testWidgets(
        "when History opens, helpers.dart is clicked in its files, History is taken to its foot and helpers.dart's row is clicked, "
        'then its lines fold back to its row, no file open (round 5: a click on the file folds it back).',
        (tester) async {
          await openHistoryExpanded(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.helpersFile.path));
          await letPageSettle(tester);
          await takeCodeInToFoot(tester, historyCode);

          await tester.tap(historyFileRow(ReviewPage.helpersFile.path));
          await letPageSettle(tester);

          expect(
            (
              files: historyFilesShown(tester).join(' / '),
              code: historyCodeShown(tester).join(' / '),
            ),
            (files: 'shell/helpers.dart +60 −0', code: ''),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, thirty-five commits before its second, and git reading the second as adding helpers.dart, sixty lines long, "
    "when History opens, helpers.dart is clicked in its files, its code is scrolled a view and a third of a line down its lines and helpers.dart's row, standing at the top, is clicked, "
    'then its lines fold back to its row, which stands where it was clicked (A296: a click on the open file folds it back to its row).',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          commits: [
            for (var index = 0; index < 35; index++)
              ReviewCommit(
                sha: index.toRadixString(16).padLeft(40, 'f'),
                subject: 'fix: Earlier picker change',
                author: 'Dana Reyes',
                at: DateTime(2026, 11, 5, 12, index),
              ),
            ReviewPage.secondCommit,
          ],
        ),
        commitDiffs: [
          ReviewCommitDiff(
            key: ReviewPage.second,
            sha: ReviewPage.second,
            parent: ReviewPage.first,
            files: [ReviewPage.helpersFile],
          ),
        ],
      );
      await openHistoryExpanded(tester, backend);
      final row = historyFileRow(ReviewPage.helpersFile.path);
      await tester.tap(row);
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(
        scroll.pixels + scroll.viewportDimension + codeLineHeight / 3,
      );
      await letPageSettle(tester);
      final clicked = tester.getRect(row).top;

      await tester.tap(row);
      await letPageSettle(tester);

      expect(
        (
          files: historyFilesShown(tester).join(' / '),
          code: historyCodeShown(tester).join(' / '),
          stands: tester.getRect(row.hitTestable()).top,
        ),
        (files: 'shell/helpers.dart +60 −0', code: '', stands: clicked),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading the second commit's test as a file whose lines come read for it alone, and the server failing that read in 20 s, "
    'when History opens and picker_test.dart is clicked in its files, '
    "then its lines' place says it couldn't read its code, and why.",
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
                          added: 3,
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

      await tester.tap(historyFileRow(ReviewPage.pickerTest));
      await letPageSettle(tester);

      expect(
        (
          failed: inHistory(
            find.text("Couldn't read its code"),
          ).evaluate().length,
          why: inHistory(
            find.textContaining('20 s', findRichText: true),
          ).evaluate().isNotEmpty,
        ),
        (failed: 1, why: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review at its third commit, a note written at the first commit on picker.dart's line 12, which the second commit keeps, git reading what the second alone changed and its files' texts at the first commit and at it, "
    'when History opens and picker.dart is clicked in its files, '
    "then the note stands nowhere in History, the second commit's line 12 not the one it was written on (A296: a note at the parent stands on the lines the commit removed).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.atThird(),
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 15),
              id: 'n-parent',
              note: 'n-parent',
              words: 'These words are on the parent only.',
              path: '${ReviewPage.picker}:12',
              text: '    final picked = ref.watch(pickedProvider);',
              address: ReviewPage.first,
            ),
          ]),
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      expect(
        (
          line12: historyLine(
            '    final picked = ref.watch(pickedProvider);',
          ).evaluate().length,
          note: inHistory(
            find.text('These words are on the parent only.'),
          ).evaluate().length,
        ),
        (line12: 1, note: 0),
      );
    },
  );

  testWidgets(
    "Given the picker's review at its third commit, its second commit taking picker.dart's line 12 out and keeping the line after it, and a note written at the first commit on lines 12 to 13, "
    'when History opens and picker.dart is clicked in its files, '
    "then the note stands under those lines in History (A296: a note at the parent stands on the lines the commit removed).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.atThird(files: [_dropsLine12]),
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 15),
              id: 'n-parent',
              note: 'n-parent',
              words: 'Why drop only the old call?',
              path: '${ReviewPage.picker}:12-13',
              text: '$_dropped\n$_keptAfter',
              address: ReviewPage.first,
            ),
          ]),
          commitDiffs: [
            const ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [_dropsLine12],
            ),
          ],
        ),
      );

      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      final note = inHistory(find.text('Why drop only the old call?'));
      expect(
        (
          note: note.evaluate().length,
          under:
              tester.getTopLeft(note).dy >
              tester.getRect(historyLine(_keptAfter)).bottom,
        ),
        (note: 1, under: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, "
    'when History opens and long_list.dart is clicked in its files, '
    "then its lines open under its row, the code having measured no more of them than the views around its own hold (A296; review.md, *Loading*: wrapping measured once, as rows show).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [LongReview.listFile],
            ),
          ],
        ),
      );

      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);

      expect(
        (
          first: historyLine(LongReview.listLine(1)).evaluate().length,
          few:
              codeLayoutIn(tester, historyCode).linesMeasured <=
              codeWindowLines(tester, historyCode),
        ),
        (first: 1, few: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, "
    'when History opens and long_list.dart is clicked in its files, then clicked again, '
    "then its lines fold back into its row, the code having measured no more of them than the views around its own hold (A296; review.md, *Loading*: wrapping measured once, as rows show).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [LongReview.listFile],
            ),
          ],
        ),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      // The code's layout and its views' lines, read while its lines stand
      // open: with none open, History's rows stand in one list.
      final layout = codeLayoutIn(tester, historyCode);
      final window = codeWindowLines(tester, historyCode);

      await tester.tap(historyFileRow(LongReview.longList));
      // Its lines folding back a screen's frame at a time, as the window
      // draws them: the frames near its end stand its fold's foot in view.
      await eachFrame(tester, motionLimit, () => null);
      await letPageSettle(tester);

      expect(
        (
          first: historyLine(LongReview.listLine(1)).evaluate().length,
          few: layout.linesMeasured <= window,
        ),
        (first: 0, few: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    'when History opens, long_list.dart is clicked in its files, the code taken to its foot and picker.dart clicked, '
    "then the code measures no more lines than the views around its own hold, and in no frame moves more rows of either file than its view holds (the coordinator's ruling on A296, round 4: a moving run moves only the rows in History's view).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [LongReview.listFile, ReviewPage.secondDiff.files.first],
            ),
          ],
        ),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      await takeCodeInToFoot(tester, historyCode);
      final layout = codeLayoutIn(tester, historyCode);
      final window = codeWindowLines(tester, historyCode);
      final view = codeViewLines(tester, historyCode);
      final before = layout.linesMeasured;

      await tester.tap(historyFileRow(ReviewPage.picker));
      // The most rows of one file moving in each frame.
      final moving = await eachFrame(tester, motionLimit, () {
        final ofFile = <String, int>{};
        for (final at in layout.moving) {
          final path = layout.rows[at].file.path;
          ofFile[path] = (ofFile[path] ?? 0) + 1;
        }
        return ofFile.values.fold(0, (most, rows) => rows > most ? rows : most);
      });
      await letPageSettle(tester);

      expect(
        (
          measured: layout.linesMeasured - before <= window,
          moved: moving.first > 0,
          few: moving.every((rows) => rows <= view),
        ),
        (measured: true, moved: true, few: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, "
    'when History opens and long_list.dart is clicked in its files, '
    "then in every frame of its lines' opening its row stands where a click takes it (the coordinator's ruling on A296, round 4: a moving run keeps both its ends).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [LongReview.listFile],
            ),
          ],
        ),
      );
      final row = historyFileRow(LongReview.longList);

      await tester.tap(row);
      final clickable = await eachFrame(
        tester,
        motionLimit,
        () => row.hitTestable().evaluate().length,
      );
      await letPageSettle(tester);

      expect(clickable.toSet(), {1});
    },
  );

  testWidgets(
    "Given the picker's review given the window, thirty-five commits before its second, and git reading the second as adding lib/long_list.dart, 2,000 lines long, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled twenty views and a third of a line down its lines, and its row, pinned under the header, clicked, "
    "then a line in the middle of the view stands where it stood in every frame it's drawn in, until the fold has cut it away (the coordinator's ruling on A296, round 4: the rows in view never jump).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            commits: [
              for (var index = 0; index < 35; index++)
                ReviewCommit(
                  sha: index.toRadixString(16).padLeft(40, 'f'),
                  subject: 'fix: Earlier picker change',
                  author: 'Dana Reyes',
                  at: DateTime(2026, 11, 5, 12, index),
                ),
              ReviewPage.secondCommit,
            ],
          ),
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [LongReview.listFile],
            ),
          ],
        ),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(
        scroll.pixels + 20 * scroll.viewportDimension + codeLineHeight / 3,
      );
      await letPageSettle(tester);
      final shown = historyCodeShown(tester);
      final middle = historyLine(
        LongReview.listLine(
          int.parse(shown[shown.length ~/ 2].split(' ').first),
        ),
      );
      final stood = tester.getRect(middle).top;

      await tester.tap(row);
      // Where the line stands in each frame it's drawn in, none once the
      // fold has cut it away.
      final standing = await eachFrame(
        tester,
        motionLimit,
        () => middle.evaluate().isEmpty || drawnShareOf(tester, middle) <= 0
            ? null
            : tester.getRect(middle).top,
      );
      await letPageSettle(tester);

      expect(
        (
          first:
              standing.first != null && (standing.first! - stood).abs() < .01,
          moved: standing.nonNulls.any((top) => (top - stood).abs() >= .01),
        ),
        (first: true, moved: false),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled twenty views and a third of a line down its lines, and its row, pinned under the header, clicked, "
    "then the row stands where it was clicked in every frame and at rest, and a line in the middle of the view where it stood until the fold cuts it away (A334: what you clicked doesn't move, the room the fold leaves holding History's view).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      await _scrollDown(tester, views: 20, lines: 1 / 3);
      final middle = _middleLine(tester);
      final clicked = tester.getRect(row).top;
      final stood = tester.getRect(middle).top;

      await tester.tap(row);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => (row: tester.getRect(row).top, middle: _topDrawn(tester, middle)),
      );
      await letPageSettle(tester);
      final rest = tester.getRect(row).top;

      expect(
        (
          row: [
            ...frames.map((frame) => frame.row),
            rest,
          ].every((top) => (top - clicked).abs() < .01),
          first: _near(frames.first.middle, stood),
          moved: frames.any(
            (frame) => frame.middle != null && !_near(frame.middle, stood),
          ),
        ),
        (row: true, first: true, moved: false),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is tapped in its files, its code scrolled twenty views and a third of a line down its lines, and its row, pinned under the header, tapped, "
    "then the row stands where it was tapped in every frame and at rest, and a line in the middle of the view where it stood until the fold cuts it away (A334: what you tapped doesn't move, the room the fold leaves holding History's view).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      await _scrollDown(tester, views: 20, lines: 1 / 3);
      final middle = _middleLine(tester);
      final tapped = tester.getRect(row).top;
      final stood = tester.getRect(middle).top;

      await tester.tap(row);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => (row: tester.getRect(row).top, middle: _topDrawn(tester, middle)),
      );
      await letPageSettle(tester);
      final rest = tester.getRect(row).top;

      expect(
        (
          row: [
            ...frames.map((frame) => frame.row),
            rest,
          ].every((top) => (top - tapped).abs() < .01),
          first: _near(frames.first.middle, stood),
          moved: frames.any(
            (frame) => frame.middle != null && !_near(frame.middle, stood),
          ),
        ),
        (row: true, first: true, moved: false),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    'when History opens, long_list.dart is clicked in its files, the code taken to its foot and picker.dart clicked, '
    "then a line in the middle of the view stands where it stood until the fold cuts it away, and picker.dart's row glides up after it, never down, in every frame (A334: nothing in the view moves but the lines folding and what they carry).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      await takeCodeInToFoot(tester, historyCode);
      final middle = _middleLine(tester);
      final next = historyFileRow(ReviewPage.picker);
      final stood = tester.getRect(middle).top;
      final clicked = tester.getRect(next).top;

      await tester.tap(next);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () =>
            (next: tester.getRect(next).top, middle: _topDrawn(tester, middle)),
      );
      await letPageSettle(tester);

      final tops = [clicked, ...frames.map((frame) => frame.next)];
      expect(
        (
          first: _near(frames.first.middle, stood),
          moved: frames.any(
            (frame) => frame.middle != null && !_near(frame.middle, stood),
          ),
          down: [
            for (var at = 1; at < tops.length; at++)
              if (tops[at] > tops[at - 1] + .01) tops[at],
          ].join(', '),
        ),
        (first: true, moved: false, down: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    'when History opens, long_list.dart is tapped in its files, the code taken to its foot and picker.dart tapped, '
    "then a line in the middle of the view stands where it stood until the fold cuts it away, and picker.dart's row glides up after it, never down, in every frame (A334: nothing in the view moves but the lines folding and what they carry).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      await takeCodeInToFoot(tester, historyCode);
      final middle = _middleLine(tester);
      final next = historyFileRow(ReviewPage.picker);
      final stood = tester.getRect(middle).top;
      final tapped = tester.getRect(next).top;

      await tester.tap(next);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () =>
            (next: tester.getRect(next).top, middle: _topDrawn(tester, middle)),
      );
      await letPageSettle(tester);

      final tops = [tapped, ...frames.map((frame) => frame.next)];
      expect(
        (
          first: _near(frames.first.middle, stood),
          moved: frames.any(
            (frame) => frame.middle != null && !_near(frame.middle, stood),
          ),
          down: [
            for (var at = 1; at < tops.length; at++)
              if (tops[at] > tops[at - 1] + .01) tops[at],
          ].join(', '),
        ),
        (first: true, moved: false, down: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled twenty views and a third of a line down its lines, its row, pinned under the header, clicked, and the wheel turned three lines down over History once its lines have folded, "
    "then the row stands where it was clicked, History's rows ending at its view's foot (A334: scrolling down finds nothing past the room that holds the view).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      await _scrollDown(tester, views: 20, lines: 1 / 3);
      final clicked = tester.getRect(row).top;
      await tester.tap(row);
      await letPageSettle(tester);

      await turnWheel(
        tester,
        tester.getCenter(historyCode),
        3 * codeLineHeight,
      );
      await letPageSettle(tester);

      expect(tester.getRect(row).top, clicked);
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled twenty views and a third of a line down its lines, its row, pinned under the header, clicked, and the wheel turned three lines up over History once its lines have folded, "
    "then the row comes down as far as History scrolled up, its rows ending at its view's foot still (A334: scrolling up takes the room away as it goes).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      await _scrollDown(tester, views: 20, lines: 1 / 3);
      await tester.tap(row);
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      final was = (row: _topInView(tester, row), scroll: scroll.pixels);

      await turnWheel(
        tester,
        tester.getCenter(historyCode),
        -3 * codeLineHeight,
      );
      await letPageSettle(tester);

      final scrolled = was.scroll - scroll.pixels;
      expect(
        (
          scrolled: scrolled > 0,
          row: _near(_topInView(tester, row) - was.row, scrolled),
          foot: _near(scroll.maxScrollExtent, scroll.pixels),
        ),
        (scrolled: true, row: true, foot: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is tapped in its files, its code scrolled twenty views and a third of a line down its lines, its row, pinned under the header, tapped, and History dragged three lines down once its lines have folded, "
    "then the row comes down as far as History scrolled up, its rows ending at its view's foot still (A334: scrolling up takes the room away as it goes).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      await _scrollDown(tester, views: 20, lines: 1 / 3);
      await tester.tap(row);
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      final was = (row: _topInView(tester, row), scroll: scroll.pixels);

      await tester.drag(historyCode, Offset(0, 3 * codeLineHeight));
      await letPageSettle(tester);

      final scrolled = was.scroll - scroll.pixels;
      expect(
        (
          scrolled: scrolled > 0,
          row: _near(_topInView(tester, row) - was.row, scrolled),
          foot: _near(scroll.maxScrollExtent, scroll.pixels),
        ),
        (scrolled: true, row: true, foot: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled to its end, and the first commit's row clicked, "
    "then the row stands where it was clicked as the click comes, and rises only as far as the second commit's rows over it fold away, in every frame, standing there at rest (A334: what you clicked moves only as the rows above it fold).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);

      final (:clicked, :frames, :rest) = await _clickFirstCommit(tester);

      expect(_risesAsTheyFold(clicked: clicked, frames: frames, rest: rest), (
        asClicked: true,
        folded: true,
        off: '',
      ));
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is tapped in its files, its code scrolled to its end, and the first commit's row tapped, "
    "then the row stands where it was tapped as the tap comes, and rises only as far as the second commit's rows over it fold away, in every frame, standing there at rest (A334: what you tapped moves only as the rows above it fold).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);

      final (:clicked, :frames, :rest) = await _clickFirstCommit(tester);

      expect(_risesAsTheyFold(clicked: clicked, frames: frames, rest: rest), (
        asClicked: true,
        folded: true,
        off: '',
      ));
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled twenty views and a third of a line down its lines, its row, pinned under the header, clicked, and the first commit's row clicked once its lines have folded, "
    "then the row stands where it was clicked as the click comes, and rises only as far as the second commit's rows over it fold away, in every frame, standing there at rest (A334: what you clicked moves only as the rows above it fold).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      await _scrollDown(tester, views: 20, lines: 1 / 3);
      await tester.tap(row);
      await letPageSettle(tester);

      final (:clicked, :frames, :rest) = await _clickFirstCommit(tester);

      expect(_risesAsTheyFold(clicked: clicked, frames: frames, rest: rest), (
        asClicked: true,
        folded: true,
        off: '',
      ));
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is tapped in its files, its code scrolled twenty views and a third of a line down its lines, its row, pinned under the header, tapped, and the first commit's row tapped once its lines have folded, "
    "then the row stands where it was tapped as the tap comes, and rises only as far as the second commit's rows over it fold away, in every frame, standing there at rest (A334: what you tapped moves only as the rows above it fold).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      final row = historyFileRow(LongReview.longList);
      await tester.tap(row);
      await letPageSettle(tester);
      await _scrollDown(tester, views: 20, lines: 1 / 3);
      await tester.tap(row);
      await letPageSettle(tester);

      final (:clicked, :frames, :rest) = await _clickFirstCommit(tester);

      expect(_risesAsTheyFold(clicked: clicked, frames: frames, rest: rest), (
        asClicked: true,
        folded: true,
        off: '',
      ));
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled to its end, the first commit's row clicked, and the second's clicked again midway through the first's opening, "
    "then the first commit's row stands where it stood as the click comes, and the second's where it was clicked, in every frame and at rest (A334: what you clicked doesn't move; what leaves folds away in place).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);
      await tester.tap(_firstCommitRow.hitTestable());
      await tester.pump();
      await tester.pump(midMotion);
      final second = _secondCommitRow.hitTestable().first;
      final (:first, :clicked, :frames, :rest) = await _clickAgain(
        tester,
        second,
      );

      expect(
        (
          first: _near(frames.first.first, first),
          off: _offFrom(clicked, frames: frames, rest: rest),
        ),
        (first: true, off: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is tapped in its files, its code scrolled to its end, the first commit's row tapped, and the second's tapped again midway through the first's opening, "
    "then the first commit's row stands where it stood as the tap comes, and the second's where it was tapped, in every frame and at rest (A334: what you tapped doesn't move; what leaves folds away in place).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);
      await tester.tap(_firstCommitRow.hitTestable());
      await tester.pump();
      await tester.pump(midMotion);
      final second = _secondCommitRow.hitTestable().first;
      final (:first, :clicked, :frames, :rest) = await _clickAgain(
        tester,
        second,
      );

      expect(
        (
          first: _near(frames.first.first, first),
          off: _offFrom(clicked, frames: frames, rest: rest),
        ),
        (first: true, off: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, on a branch of 300 commits, "
    "when History opens, its rows scrolled ten views down, and the commit in the middle of its view clicked, "
    "then the row and the commit's row over it stand where they stood in every frame and at rest (A334: a long History's header and commit rows stand still).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(review: LongBranch.of(300)),
      );
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.pixels + 10 * scroll.viewportDimension);
      await letPageSettle(tester);
      final (:middle, :over) = _middleCommitRows(tester);
      final stood = (
        middle: tester.getRect(middle).top,
        over: tester.getRect(over).top,
      );

      await tester.tap(middle);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => (
          middle: tester.getRect(middle).top,
          over: tester.getRect(over).top,
        ),
      );
      await letPageSettle(tester);
      await tester.pump(motionLimit);
      final rest = (
        middle: tester.getRect(middle).top,
        over: tester.getRect(over).top,
      );

      expect(
        [...frames, rest].every(
          (each) =>
              _near(each.middle, stood.middle) && _near(each.over, stood.over),
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, with motion reduced, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is clicked in its files, its code scrolled to its end, and the first commit's row clicked, "
    "then in the click's frame the second commit's row stands where its header stood, and the first's right under it, where the motion would leave them (A334; motion.md: under reduced motion, one frame reaches the end state).",
    (tester) async {
      setReducedMotion(tester);
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);
      final header = tester.getRect(_secondCommitRow.hitTestable().first).top;

      await tester.tap(_firstCommitRow.hitTestable());
      await tester.pump();

      final second = tester.getRect(_secondCommitRow.first);
      expect(
        (
          second: _near(second.top, header),
          first: _near(tester.getRect(_firstCommitRow).top, second.bottom),
        ),
        (second: true, first: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, with motion reduced, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart is tapped in its files, its code scrolled to its end, and the first commit's row tapped, "
    "then in the tap's frame the second commit's row stands where its header stood, and the first's right under it, where the motion would leave them (A334; motion.md: under reduced motion, one frame reaches the end state).",
    (tester) async {
      setReducedMotion(tester);
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);
      final header = tester.getRect(_secondCommitRow.hitTestable().first).top;

      await tester.tap(_firstCommitRow.hitTestable());
      await tester.pump();

      final second = tester.getRect(_secondCommitRow.first);
      expect(
        (
          second: _near(second.top, header),
          first: _near(tester.getRect(_firstCommitRow).top, second.bottom),
        ),
        (second: true, first: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, on a branch of five commits, each changing picker.dart, "
    "when History opens, its fourth commit is clicked, then its third midway through the fourth's opening, "
    "then in the click's frame the second commit's row stands right under the third's as it's drawn, which opens from its own header (A334; motion.md: what opens grows from where it was asked).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: _fiveCommits,
          commitDiffs: _pickerIn(_fiveCommits),
        ),
      );
      await tester.tap(_commitRow(4).hitTestable());
      await tester.pump();
      await tester.pump(midMotion);

      await tester.tap(_commitRow(3).hitTestable());
      await tester.pump();

      final heading = tester.getRect(_commitRow(3));
      expect(
        _near(
          tester.getRect(_commitRow(2)).top,
          uncutOf(tester, _commitRow(3)).intersect(heading).bottom,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, on a branch of five commits, each changing picker.dart, "
    "when History opens, its fourth commit is tapped, then its third midway through the fourth's opening, "
    "then in the tap's frame the second commit's row stands right under the third's as it's drawn, which opens from its own header (A334; motion.md: what opens grows from where it was asked).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          review: _fiveCommits,
          commitDiffs: _pickerIn(_fiveCommits),
        ),
      );
      await tester.tap(_commitRow(4).hitTestable());
      await tester.pump();
      await tester.pump(midMotion);

      await tester.tap(_commitRow(3).hitTestable());
      await tester.pump();

      final heading = tester.getRect(_commitRow(3));
      expect(
        _near(
          tester.getRect(_commitRow(2)).top,
          uncutOf(tester, _commitRow(3)).intersect(heading).bottom,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, on a branch of five commits, each changing picker.dart, "
    "when History opens, its fourth commit is clicked, then its third midway through the fourth's opening, "
    "then in the click's frame the fifth's, the fourth's and the third's rows stand where they stood as the click came (A334: what you clicked doesn't move; motion.md: nothing in the view jumps).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: _fiveCommits,
          commitDiffs: _pickerIn(_fiveCommits),
        ),
      );
      await tester.tap(_commitRow(4).hitTestable());
      await tester.pump();
      await tester.pump(midMotion);
      final rows = {
        'fifth': _commitRow(5),
        'fourth': _commitRow(4),
        'third': _commitRow(3),
      };
      final stood = _topsOf(tester, rows);
      final wasMoving = moving(tester);

      await tester.tap(_commitRow(3).hitTestable());
      await tester.pump();

      expect(
        (moving: wasMoving, moved: _movedFrom(tester, rows, stood)),
        (moving: true, moved: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, on a branch of five commits, each changing picker.dart, "
    "when History opens, its fourth commit is tapped, then its third midway through the fourth's opening, "
    "then in the tap's frame the fifth's, the fourth's and the third's rows stand where they stood as the tap came (A334: what you tapped doesn't move; motion.md: nothing in the view jumps).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          review: _fiveCommits,
          commitDiffs: _pickerIn(_fiveCommits),
        ),
      );
      await tester.tap(_commitRow(4).hitTestable());
      await tester.pump();
      await tester.pump(midMotion);
      final rows = {
        'fifth': _commitRow(5),
        'fourth': _commitRow(4),
        'third': _commitRow(3),
      };
      final stood = _topsOf(tester, rows);
      final wasMoving = moving(tester);

      await tester.tap(_commitRow(3).hitTestable());
      await tester.pump();

      expect(
        (moving: wasMoving, moved: _movedFrom(tester, rows, stood)),
        (moving: true, moved: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, on a branch of five commits, each changing picker.dart, "
    "when History opens, its fourth commit is clicked, then picker.dart in its files as it comes into the view, before the fourth's opening ends, "
    "then in the click's frame the fifth's and the fourth's rows and picker.dart's stand where they stood as the click came (A334: what you clicked doesn't move; motion.md: nothing in the view jumps).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: _fiveCommits,
          commitDiffs: _pickerIn(_fiveCommits),
        ),
      );
      await tester.tap(_commitRow(4).hitTestable());
      await tester.pump();
      await tester.pump(midMotion);
      final file = await _comesIntoView(
        tester,
        historyFileRow(ReviewPage.picker),
      );
      final rows = {
        'fifth': _commitRow(5),
        'fourth': _commitRow(4),
        'picker.dart': file,
      };
      final stood = _topsOf(tester, rows);
      final wasMoving = moving(tester);

      await tester.tap(file);
      await tester.pump();

      expect(
        (moving: wasMoving, moved: _movedFrom(tester, rows, stood)),
        (moving: true, moved: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, on a branch of five commits, each changing picker.dart, "
    "when History opens, its fourth commit is tapped, then picker.dart in its files as it comes into the view, before the fourth's opening ends, "
    "then in the tap's frame the fifth's and the fourth's rows and picker.dart's stand where they stood as the tap came (A334: what you tapped doesn't move; motion.md: nothing in the view jumps).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          review: _fiveCommits,
          commitDiffs: _pickerIn(_fiveCommits),
        ),
      );
      await tester.tap(_commitRow(4).hitTestable());
      await tester.pump();
      await tester.pump(midMotion);
      final file = await _comesIntoView(
        tester,
        historyFileRow(ReviewPage.picker),
      );
      final rows = {
        'fifth': _commitRow(5),
        'fourth': _commitRow(4),
        'picker.dart': file,
      };
      final stood = _topsOf(tester, rows);
      final wasMoving = moving(tester);

      await tester.tap(file);
      await tester.pump();

      expect(
        (moving: wasMoving, moved: _movedFrom(tester, rows, stood)),
        (moving: true, moved: ''),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding sixteen files, then lib/wrapped.dart, whose first line wraps taller than three of its lines, then eight more files, "
    "when History opens, wrapped.dart's row is scrolled to stand three lines over the view's foot and clicked, "
    "then midway through its opening only its first line moves, the one that fills the room under its row (A334: a first open moves only the rows that fit below its row).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_sixteenThenWrapped]),
      );
      final row = historyFileRow(_wrapped);
      final view = tester.getRect(historyCode);
      final line = codeLayoutIn(tester, historyCode).metrics.line;
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(
        scroll.pixels + tester.getRect(row).bottom - (view.bottom - 3 * line),
      );
      await letPageSettle(tester);
      final room = view.bottom - tester.getRect(row).bottom;

      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);

      final layout = codeLayoutIn(tester, historyCode);
      final first = layout.rows.whereType<CodeLine>().first;
      expect(
        (
          room: room > 2 * line,
          wraps: layout.restOf(first) > room,
          moved: [
            for (final at in layout.moving)
              if (layout.rows[at] case final CodeLine moving)
                moving.line.newLine,
          ].join(', '),
        ),
        (room: true, wraps: true, moved: '1'),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding sixteen files, then lib/wrapped.dart, whose first line wraps taller than three of its lines, then eight more files, "
    "when History opens, wrapped.dart's row is scrolled to stand three lines over the view's foot and tapped, "
    "then midway through its opening only its first line moves, the one that fills the room under its row (A334: a first open moves only the rows that fit below its row).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_sixteenThenWrapped]),
      );
      final row = historyFileRow(_wrapped);
      final view = tester.getRect(historyCode);
      final line = codeLayoutIn(tester, historyCode).metrics.line;
      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(
        scroll.pixels + tester.getRect(row).bottom - (view.bottom - 3 * line),
      );
      await letPageSettle(tester);
      final room = view.bottom - tester.getRect(row).bottom;

      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);

      final layout = codeLayoutIn(tester, historyCode);
      final first = layout.rows.whereType<CodeLine>().first;
      expect(
        (
          room: room > 2 * line,
          wraps: layout.restOf(first) > room,
          moved: [
            for (final at in layout.moving)
              if (layout.rows[at] case final CodeLine moving)
                moving.line.newLine,
          ].join(', '),
        ),
        (room: true, wraps: true, moved: '1'),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding helpers.dart, twelve lines long, then changing picker.dart, "
    'when History opens, helpers.dart is clicked in its files and clicked again midway through its opening, '
    "then picker.dart's row, under it, glides back up from where it stood, never down, in every frame (A334: a close that cuts into an opening folds back from where it stands).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_twelveThenPicker]),
      );
      final row = historyFileRow(ReviewPage.helpersFile.path);
      final next = historyFileRow(ReviewPage.picker);
      final folded = tester.getRect(next).top;
      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);
      final stood = tester.getRect(next).top;

      await tester.tap(row);
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(next).top,
      );
      await letPageSettle(tester);

      expect(
        (
          opening: stood > folded,
          first: _near(tops.first, stood),
          down: [
            for (var at = 1; at < tops.length; at++)
              if (tops[at] > tops[at - 1] + .01) tops[at],
          ].join(', '),
          rest: _near(tester.getRect(next).top, folded),
        ),
        (opening: true, first: true, down: '', rest: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding helpers.dart, twelve lines long, then changing picker.dart, "
    'when History opens, helpers.dart is tapped in its files and tapped again midway through its opening, '
    "then picker.dart's row, under it, glides back up from where it stood, never down, in every frame (A334: a close that cuts into an opening folds back from where it stands).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_twelveThenPicker]),
      );
      final row = historyFileRow(ReviewPage.helpersFile.path);
      final next = historyFileRow(ReviewPage.picker);
      final folded = tester.getRect(next).top;
      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);
      final stood = tester.getRect(next).top;

      await tester.tap(row);
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(next).top,
      );
      await letPageSettle(tester);

      expect(
        (
          opening: stood > folded,
          first: _near(tops.first, stood),
          down: [
            for (var at = 1; at < tops.length; at++)
              if (tops[at] > tops[at - 1] + .01) tops[at],
          ].join(', '),
          rest: _near(tester.getRect(next).top, folded),
        ),
        (opening: true, first: true, down: '', rest: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding helpers.dart, twelve lines long, then changing picker.dart, "
    'when History opens, helpers.dart is clicked in its files, its lines come to rest, and it is clicked again, then once more midway through its folding back, '
    "then picker.dart's row, under it, glides back down from where it stood, never up, in every frame (A334: an opening that cuts into a close grows from where it stands).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_twelveThenPicker]),
      );
      final row = historyFileRow(ReviewPage.helpersFile.path);
      final next = historyFileRow(ReviewPage.picker);
      await tester.tap(row);
      await letPageSettle(tester);
      final open = tester.getRect(next).top;
      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);
      final stood = tester.getRect(next).top;

      await tester.tap(row);
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(next).top,
      );
      await letPageSettle(tester);

      expect(
        (
          folding: stood < open,
          first: _near(tops.first, stood),
          up: [
            for (var at = 1; at < tops.length; at++)
              if (tops[at] < tops[at - 1] - .01) tops[at],
          ].join(', '),
          rest: _near(tester.getRect(next).top, open),
        ),
        (folding: true, first: true, up: '', rest: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding helpers.dart, twelve lines long, then changing picker.dart, "
    'when History opens, helpers.dart is tapped in its files, its lines come to rest, and it is tapped again, then once more midway through its folding back, '
    "then picker.dart's row, under it, glides back down from where it stood, never up, in every frame (A334: an opening that cuts into a close grows from where it stands).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_twelveThenPicker]),
      );
      final row = historyFileRow(ReviewPage.helpersFile.path);
      final next = historyFileRow(ReviewPage.picker);
      await tester.tap(row);
      await letPageSettle(tester);
      final open = tester.getRect(next).top;
      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);
      final stood = tester.getRect(next).top;

      await tester.tap(row);
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(next).top,
      );
      await letPageSettle(tester);

      expect(
        (
          folding: stood < open,
          first: _near(tops.first, stood),
          up: [
            for (var at = 1; at < tops.length; at++)
              if (tops[at] < tops[at - 1] - .01) tops[at],
          ].join(', '),
          rest: _near(tester.getRect(next).top, open),
        ),
        (folding: true, first: true, up: '', rest: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding helpers.dart, twelve lines long, then changing picker.dart, "
    "when History opens, helpers.dart is clicked in its files, its lines come to rest, and picker.dart is clicked, then once more midway through helpers.dart's folding back, "
    "then picker.dart's row glides on up from where it stood, never down, helpers.dart's lines folding on from where they stood (A334: a close that cuts into an opening folds back from where it stands).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_twelveThenPicker]),
      );
      final next = historyFileRow(ReviewPage.picker);
      final folded = tester.getRect(next).top;
      await tester.tap(historyFileRow(ReviewPage.helpersFile.path));
      await letPageSettle(tester);
      await tester.tap(next);
      await tester.pump();
      await tester.pump(midMotion);
      final stood = tester.getRect(next).top;

      await tester.tap(next);
      final tops = await eachFrame(
        tester,
        motionLimit,
        () => tester.getRect(next).top,
      );
      await letPageSettle(tester);

      expect(
        (
          gliding: stood > folded,
          first: _near(tops.first, stood),
          down: [
            for (var at = 1; at < tops.length; at++)
              if (tops[at] > tops[at - 1] + .01) tops[at],
          ].join(', '),
          rest: _near(tester.getRect(next).top, folded),
        ),
        (gliding: true, first: true, down: '', rest: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as adding sixteen files, then lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart's row is scrolled to stand near the view's foot and clicked, "
    "then midway through its opening its lines move, no more of them than fit under its row in the view (A334: a first open moves only the rows that fit below its row).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(commitDiffs: [_sixteenThenLong]),
      );
      final row = historyFileRow(LongReview.longList);
      await Scrollable.ensureVisible(tester.element(row), alignment: .9);
      await letPageSettle(tester);
      final room =
          tester.getRect(historyCode).bottom - tester.getRect(row).bottom;

      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);
      final layout = codeLayoutIn(tester, historyCode);
      final fit = (room / layout.metrics.line).ceil() + 1;
      final moved = [
        for (final at in layout.moving)
          if (layout.rows[at] is CodeLine) at,
      ].length;

      expect(
        (room: room > 0, moved: moved > 0, fit: moved <= fit),
        (room: true, moved: true, fit: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding sixteen files, then lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    "when History opens, long_list.dart's row is scrolled to stand near the view's foot and tapped, "
    "then midway through its opening its lines move, no more of them than fit under its row in the view (A334: a first open moves only the rows that fit below its row).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_sixteenThenLong]),
      );
      final row = historyFileRow(LongReview.longList);
      await Scrollable.ensureVisible(tester.element(row), alignment: .9);
      await letPageSettle(tester);
      final room =
          tester.getRect(historyCode).bottom - tester.getRect(row).bottom;

      await tester.tap(row);
      await tester.pump();
      await tester.pump(midMotion);
      final layout = codeLayoutIn(tester, historyCode);
      final fit = (room / layout.metrics.line).ceil() + 1;
      final moved = [
        for (final at in layout.moving)
          if (layout.rows[at] is CodeLine) at,
      ].length;

      expect(
        (room: room > 0, moved: moved > 0, fit: moved <= fit),
        (room: true, moved: true, fit: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading its second commit as changing docs/long_notes.txt, the long picker's lines in plain text, at both ends of the 300 lines between, and its texts at the first commit and at it, "
    'when History opens, long_notes.txt is clicked in its files and its fold of 300 lines is opened whole, '
    "then those lines show under the fold's place, the code having measured no more of its lines midway than its view and its list's cache hold (A296, as A163 for the review's own; review.md, *Loading*: rows measured only as they show).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [
                ReviewFile(
                  path: _longNotes,
                  oldBlob: _longNotesAtFirst,
                  newBlob: _longNotesAtSecond,
                  changes: LongReview.pickerFile.changes,
                ),
              ],
            ),
          ],
          commitTexts: {
            (ReviewPage.second, _longNotesAtFirst): LongReview.pickerAtBase
                .join('\n'),
            (ReviewPage.second, _longNotesAtSecond): LongReview.pickerAtHead
                .join('\n'),
          },
        ),
      );
      await tester.tap(historyFileRow(_longNotes));
      await letPageSettle(tester);
      final holds = codeLinesHeld(tester, historyCode);
      final before = codeLayoutIn(tester, historyCode).linesMeasured;

      await tester.tap(
        inHistory(
          find.bySemanticsLabel(RegExp('^All ${LongReview.folded} lines')),
        ),
      );
      await tester.pump();
      await tester.pump(midMotion);
      final midway = codeLayoutIn(tester, historyCode).linesMeasured - before;
      await letPageSettle(tester);

      expect(
        (
          first: historyLine(LongReview.pickerLine(3)).evaluate().length,
          few: midway <= holds,
        ),
        (first: 1, few: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading its second commit as adding lib/long_list.dart, 2,000 lines long, then changing picker.dart, "
    'when History opens, long_list.dart is tapped in its files and, once its lines come to rest, its code taken to its foot in one jump, '
    "then its last line, line 2,000, shows there (A296: the phone's code stands as its layout does once its lines come to rest).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(commitDiffs: [_longThenPicker]),
      );
      await tester.tap(historyFileRow(LongReview.longList));
      await letPageSettle(tester);

      final scroll = codeScrollIn(tester, historyCode);
      scroll.jumpTo(scroll.maxScrollExtent);
      await letPageSettle(tester);

      expect(
        historyLine(LongReview.listLine(LongReview.listed)).evaluate().length,
        1,
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading what its second commit alone changed and its files' texts at the first commit and at it, "
    "when History opens, picker.dart is clicked in its files, a click puts the cursor on its line 13 and c is pressed, "
    "then a new note's box opens under line 13 in History (A296: c notes the cursor's lines, as the review's code's does).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      await clickWord(tester, historyCode, _secondReturn, 'ModelList');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await letPageSettle(tester);

      final box = inHistory(find.byType(EditableText));
      expect(
        (
          box: box.evaluate().length,
          under:
              tester.getRect(box).top >=
              tester.getRect(historyLine(_secondReturn)).bottom,
        ),
        (box: 1, under: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading what its second commit alone changed and its files' texts at the first commit and at it, "
    'when History opens and picker.dart is clicked in its files, '
    "then its lines and the first commit's row under them stand on the code's own ground (A296; review-r6/p1 A: one ground for the code, in a review as in Files).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      final ground = Palette.of(tester.element(historyCode)).codeInks.ground;
      expect(
        (
          line: groundUnder(tester, historyLine(_secondReturn)),
          commit: groundUnder(tester, _firstCommitRow),
        ),
        (line: ground, commit: ground),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, git reading what its second commit alone changed and its files' texts at the first commit and at it, "
    'when History opens and picker.dart is tapped in its files, '
    "then its lines and the first commit's row under them stand on the code's own ground, as given the window (A296; review-r6/p1 A: one ground for the code, in a review as in Files).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      final ground = Palette.of(tester.element(historyCode)).codeInks.ground;
      expect(
        (
          line: groundUnder(tester, historyLine(_secondReturn)),
          commit: groundUnder(tester, _firstCommitRow),
        ),
        (line: ground, commit: ground),
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, its second commit landed in T209's round 2 by app-implementer of Brief's team, chat 34, and Design pages' team, the review's own, with an app-implementer of its own, chat 32, "
    'when History opens, '
    "then the second commit's header shows the face of Brief's app-implementer, chat 34 (A296: who landed it, as its team names them).",
    (tester) async {
      final briefs = TeamState.member(
        id: 34,
        name: 'app-implementer',
        of: CodeWork.brief,
        kind: AgentKind.claude,
        seed: 'b7q1',
      );
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            commits: [
              ReviewPage.firstCommit,
              ReviewCommit(
                sha: ReviewPage.second,
                subject: 'fix: Keep the picked model once',
                author: 'app-implementer',
                at: DateTime(2026, 11, 6, 13, 30),
                files: const [ReviewPage.picker, ReviewPage.pickerTest],
                changes: const ['c1', 'c2', 'c3'],
                parents: const [ReviewPage.first],
                landed: [
                  CodeLanded(
                    unit: 'T209',
                    round: 2,
                    member: 'app-implementer',
                    coordinator: CodeWork.brief.id,
                  ),
                ],
              ),
            ],
          ),
          commitDiffs: [ReviewPage.secondDiffWhole],
          chats: [
            ...withMembers(DecisionsPage.chats, {
              CodeWork.designPages.id: [
                Member(chat: CodeWork.implementer.id, name: 'app-implementer'),
              ],
              CodeWork.brief.id: [
                Member(chat: briefs.id, name: 'app-implementer'),
              ],
            }),
            CodeWork.implementer,
            briefs,
          ],
        ),
      );

      expect(historyHeadFace(tester), briefs.id);
    },
  );

  group(
    "Given the picker's review on the phone, your note on picker.dart's lines 42 and 43 written on the second commit, git reading what the second alone changed and its files' texts at the first commit and at it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      testWidgets(
        'when History opens, picker.dart is tapped in its files and its line 13 is long pressed, '
        "then the sheet comes up with a new note on line 13 (A296: a note on a commit's line, as the phone's code writes one).",
        (tester) async {
          await openHistoryOnPhone(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.longPress(historyLine(_secondReturn));
          await letPageSettle(tester);

          expect(
            inReviewSheet(find.text('On “picker.dart 13”')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when History opens, picker.dart is tapped in its files and its line 42 is tapped, '
        "then the sheet comes up on your note's thread, with its words (A296: a commit's threads, as the phone's code places them).",
        (tester) async {
          await openHistoryOnPhone(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.tap(historyLine('    if (model == state) return;'));
          await letPageSettle(tester);

          expect(
            inReviewSheet(find.textContaining(ReviewPage.note.words!)),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone, its second commit landed in T209's round 2 and changing two files, "
    'when History opens, '
    "then the header's facts read whole, who landed it, its unit and round, when and its sha, none cut (A296).",
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            commits: [
              ReviewPage.firstCommit,
              ReviewCommit(
                sha: ReviewPage.second,
                subject: 'fix: Keep the picked model once',
                author: 'app-implementer',
                at: DateTime(2026, 11, 6, 13, 30),
                files: const [ReviewPage.picker, ReviewPage.pickerTest],
                changes: const ['c1', 'c2', 'c3'],
                parents: const [ReviewPage.first],
                landed: const [
                  CodeLanded(unit: 'T209', round: 2, member: 'app-implementer'),
                ],
              ),
            ],
          ),
          commitDiffs: [ReviewPage.secondDiffWhole],
        ),
      );

      final facts = find.descendant(
        of: historyHead,
        matching: find.textContaining('T209, round 2', findRichText: true),
      );
      expect(
        tester.renderObject<RenderParagraph>(facts).didExceedMaxLines,
        isFalse,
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
            state: ReviewState(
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
            failed: inHistory(
              find.text("Couldn't read its files"),
            ).evaluate().length,
            why: inHistory(
              find.text("The server didn't answer in 20 s"),
            ).evaluate().length,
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

          await tester.tap(inHistory(find.text("Couldn't read its files")));
          await letPageSettle(tester);

          expect(
            (
              read: commitFactLines(
                tester,
              ).single.endsWith(' · 2 files · +6 −0'),
              failed: inHistory(
                find.text("Couldn't read its files"),
              ).evaluate().length,
            ),
            (read: true, failed: 0),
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

      expect(
        (
          files: commitFactLines(tester).single.endsWith(' · 2 files'),
          reading: inHistory(find.text('Reading its files…')).evaluate().length,
        ),
        (files: true, reading: 1),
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

      expect(historyHeadShown(tester), [
        'Not committed',
        'Nov 6, 13:41',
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
          'app-implementer · Nov 6, 13:30 · c2c2c2c',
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
        "then the line wraps onto more rows, each ending inside its box, within the commit's header's width.",
        (tester) async {
          await openHistoryExpanded(tester, backend);

          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          final box = tester.getRect(historyHead);
          final ends = _endsOf(tester, _wideLine);
          expect(
            (
              wraps: ends.length > 1,
              inside: ends.every((end) => end <= box.right),
            ),
            (wraps: true, inside: true),
          );
        },
      );

      testWidgets(
        "when the code's Wrap is clicked off, History opens, picker.dart is clicked in its files and its line is scrolled across as far as it goes, "
        "then the line stands on one row, its end come inside its box, within the commit's header's width.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(find.bySemanticsLabel(CodeWrapButton.label));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          final across = codeAcrossIn(tester, historyCode)!;
          across.jumpTo(across.position.maxScrollExtent);
          await letPageSettle(tester);

          final box = tester.getRect(historyHead);
          final ends = _endsOf(tester, _wideLine);
          expect(
            (
              rows: ends.length,
              inside: ends.single > box.left && ends.single <= box.right,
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

/// The picker's line 12 at the first commit, which the second takes out,
/// and the line after it, which the second keeps as its line 12.
const _dropped = '  dropLegacy();';
const _keptAfter = '  keepCurrent();';

/// A file of the long picker's lines in plain text, which the code reads
/// as it comes, its colours none; and its blobs at the first commit and at
/// the second, as History's file names its texts.
const _longNotes = 'docs/long_notes.txt';
const _longNotesAtFirst = 'first:long_notes';
const _longNotesAtSecond = 'second:long_notes';

/// The second commit adding lib/long_list.dart, 2,000 lines long, then
/// changing picker.dart.
final _longThenPicker = ReviewCommitDiff(
  key: ReviewPage.second,
  sha: ReviewPage.second,
  parent: ReviewPage.first,
  files: [LongReview.listFile, ReviewPage.secondDiff.files.first],
);

/// The picker as the second commit changed it: its line 12 taken out, the
/// line after it kept.
const _dropsLine12 = ReviewFile(
  path: ReviewPage.picker,
  changes: [
    ReviewChange(
      id: 'c1',
      oldStart: 12,
      oldCount: 2,
      newStart: 12,
      newCount: 1,
      removed: 1,
      lines: [
        ReviewLine(
          kind: ReviewLineKind.removed,
          oldLine: 12,
          text: _dropped,
          commit: ReviewPage.second,
        ),
        ReviewLine(
          kind: ReviewLineKind.context,
          oldLine: 13,
          newLine: 12,
          text: _keptAfter,
        ),
      ],
    ),
  ],
);

/// A line of the picker far wider than History stands.
const _wideLine =
    '    final note = "a model picked once keeps its name, '
    'its provider, its window and its effort, and the next chat '
    'starts on it, whichever chat it was picked in, and the one after '
    'that, until another model is picked in its place, kept for the next";';

/// Where each row of History's line reading [text] ends its words, on
/// the screen: one for a line on one row, more as it wraps.
List<double> _endsOf(WidgetTester tester, String text) {
  final ends = <double>[];
  void visit(RenderObject child) {
    if (child is RenderParagraph) {
      final words = child.text.toPlainText(includePlaceholders: false);
      final boxes = child.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: words.length),
      );
      if (boxes.isNotEmpty) {
        ends.add(child.localToGlobal(Offset(boxes.last.right, 0)).dx);
      }
    }
    child.visitChildren(visit);
  }

  for (final row in historyLine(text).evaluate()) {
    row.renderObject!.visitChildren(visit);
  }
  return ends;
}

/// The line in the middle of those History's code shows in its view now.
Finder _middleLine(WidgetTester tester) {
  final shown = tester
      .widgetList(
        find
            .descendant(
              of: historyCode,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is ReviewLineRow || widget is ReviewPhoneLine,
              ),
            )
            .hitTestable(),
      )
      .toList();
  return historyLine(switch (shown[shown.length ~/ 2]) {
    ReviewLineRow(:final row) || ReviewPhoneLine(:final row) => row.line.text,
    final other => throw StateError('Not a line: $other'),
  });
}

/// Where [line] stands down the window as this frame draws it; none once a
/// fold has cut it away.
double? _topDrawn(WidgetTester tester, Finder line) =>
    line.evaluate().isEmpty || drawnShareOf(tester, line) <= 0
    ? null
    : tester.getRect(line).top;

/// Where [found] stands down History's code view, in the view's own
/// pixels, as its scroll counts them: the phone's zoom scales them on the
/// screen.
double _topInView(WidgetTester tester, Finder found) => tester
    .renderObject<RenderBox>(
      find
          .descendant(
            of: historyCode,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first,
    )
    .globalToLocal(tester.getRect(found).topLeft)
    .dy;

/// Whether [top] stands where [stood] does, to a hundredth of a pixel.
bool _near(double? top, double stood) =>
    top != null && (top - stood).abs() < .01;

/// Scrolls History's code [views] of its view and [lines] of its lines
/// further down, and waits out what moves.
Future<void> _scrollDown(
  WidgetTester tester, {
  required double views,
  required double lines,
}) async {
  final scroll = codeScrollIn(tester, historyCode);
  scroll.jumpTo(
    scroll.pixels +
        views * scroll.viewportDimension +
        lines * codeLayoutIn(tester, historyCode).metrics.line,
  );
  await letPageSettle(tester);
}

/// The second commit adding helpers.dart, its first twelve lines, then
/// changing picker.dart.
final _twelveThenPicker = ReviewCommitDiff(
  key: ReviewPage.second,
  sha: ReviewPage.second,
  parent: ReviewPage.first,
  files: [
    ReviewFile(
      path: ReviewPage.helpersFile.path,
      status: ReviewFileStatus.added,
      changes: [
        ReviewChange(
          id: ReviewPage.helpersFile.changes.single.id,
          newStart: 1,
          newCount: 12,
          added: 12,
          lines: ReviewPage.helpersFile.changes.single.lines.take(12).toList(),
        ),
      ],
    ),
    ReviewPage.secondDiff.files.first,
  ],
);

/// The second commit adding sixteen files of no lines, then
/// lib/long_list.dart, 2,000 lines long, then changing picker.dart.
final _sixteenThenLong = ReviewCommitDiff(
  key: ReviewPage.second,
  sha: ReviewPage.second,
  parent: ReviewPage.first,
  files: [
    for (var n = 0; n < 16; n++)
      ReviewFile(path: 'lib/before_$n.dart', changes: const []),
    LongReview.listFile,
    ReviewPage.secondDiff.files.first,
  ],
);

/// The leaving rows of the second commit, folding away where they stood as
/// another commit opens.
final _secondLeaving = find.byKey(
  const ValueKey(('leaving', ReviewPage.second)),
);

/// Clicks the first commit's row in History, where it stands, and reads,
/// frame by frame through a motion, where it stands and where the second
/// commit's rows folding away over it stand and end, while they show; then
/// where it stands at rest, and where it stood as it was clicked.
Future<
  ({
    double clicked,
    List<({double row, ({double top, double foot})? leaving})> frames,
    double rest,
  })
>
_clickFirstCommit(WidgetTester tester) async {
  final row = _firstCommitRow.hitTestable();
  final clicked = tester.getRect(row).top;
  await tester.tap(row);
  final frames = await eachFrame(tester, motionLimit, () {
    final leaving = _secondLeaving.evaluate().isEmpty
        ? null
        : tester.getRect(_secondLeaving);
    return (
      row: tester.getRect(_firstCommitRow).top,
      leaving: leaving == null
          ? null
          : (
              top: leaving.top,
              foot:
                  leaving.top +
                  uncutOf(tester, _secondLeaving).intersect(leaving).height,
            ),
    );
  });
  await letPageSettle(tester);
  await tester.pump(motionLimit);
  return (
    clicked: clicked,
    frames: frames,
    rest: tester.getRect(_firstCommitRow).top,
  );
}

/// Clicks [row], the second commit's, where it stands, and reads where the
/// first commit's row stood, [first], and where [row] stood, [clicked];
/// then, in the click's frame and in each frame the motion takes after it,
/// the first commit's row's top and the second's; and the second's once at
/// rest.
Future<
  ({
    double first,
    double clicked,
    List<({double first, double second})> frames,
    double rest,
  })
>
_clickAgain(WidgetTester tester, Finder row) async {
  final first = tester.getRect(_firstCommitRow).top;
  final clicked = tester.getRect(row).top;
  await tester.tap(row);
  await tester.pump();
  final asClicked = (
    first: tester.getRect(_firstCommitRow).top,
    second: tester.getRect(_secondCommitRow.first).top,
  );
  final moving = await eachFrame(
    tester,
    motionLimit,
    () => (
      first: tester.getRect(_firstCommitRow).top,
      second: tester.getRect(_secondCommitRow.first).top,
    ),
  );
  await letPageSettle(tester);
  await tester.pump(motionLimit);
  return (
    first: first,
    clicked: clicked,
    frames: [asClicked, ...moving],
    rest: tester.getRect(_secondCommitRow.first).top,
  );
}

/// Where each of [rows], by its name, stands down the window.
Map<String, double> _topsOf(WidgetTester tester, Map<String, Finder> rows) => {
  for (final MapEntry(key: name, value: row) in rows.entries)
    name: tester.getRect(row).top,
};

/// Those of [rows], by their names, that stand anywhere but where [stood]
/// has them, with where: none for rows that stood still.
String _movedFrom(
  WidgetTester tester,
  Map<String, Finder> rows,
  Map<String, double> stood,
) => [
  for (final MapEntry(key: name, value: top) in stood.entries)
    if (tester.getRect(rows[name]!).top case final now when !_near(now, top))
      '$name: $top -> $now',
].join(', ');

/// [row], hit-testable, once it comes into the view, a frame at a time as
/// History moves, within motion.md's limit.
Future<Finder> _comesIntoView(WidgetTester tester, Finder row) async {
  const frame = Duration(milliseconds: 16);
  final shown = row.hitTestable();
  for (
    var passed = Duration.zero;
    shown.evaluate().isEmpty && passed < motionLimit;
    passed += frame
  ) {
    await tester.pump(frame);
  }
  return shown;
}

/// The frames, by their index, and "rest", that had the second commit's
/// row anywhere but [clicked]: none for a row that stood still.
String _offFrom(
  double clicked, {
  required List<({double first, double second})> frames,
  required double rest,
}) => [
  for (final (at, (first: _, :second)) in frames.indexed)
    if (!_near(second, clicked)) '$at: $second',
  if (!_near(rest, clicked)) 'rest: $rest',
].join(', ');

/// Whether the clicked row stood where it was clicked in the click's frame;
/// whether the rows over it folded; and the frames, by their index, and
/// "rest", that had it anywhere but as far under those rows' foot as the
/// first frame had it while they showed; once they'd gone, that moved it
/// down, or up by more than the frame before them moved it, as their
/// last step; or that moved it after that: none for a row that moved only
/// as they folded.
({bool asClicked, bool folded, String off}) _risesAsTheyFold({
  required double clicked,
  required List<({double row, ({double top, double foot})? leaving})> frames,
  required double rest,
}) {
  final first = frames.first;
  final under = switch (first.leaving) {
    (:final foot, top: _) => first.row - foot,
    null => null,
  };
  final feet = [for (final frame in frames) ?frame.leaving?.foot];
  final off = <String>[];
  final rows = [...frames, (row: rest, leaving: null)];
  for (final (at, frame) in rows.indexed) {
    final name = at == frames.length ? 'rest' : '$at';
    if (frame.leaving case (:final foot, top: _)) {
      if (under == null || !_near(frame.row, foot + under)) off.add(name);
      continue;
    }
    final before = at == 0 ? null : rows[at - 1];
    if (before == null) {
      off.add(name);
    } else if (before.leaving == null) {
      // Gone: it stands still.
      if (!_near(frame.row, before.row)) off.add(name);
    } else {
      // The frame they go: at most their last step up.
      final step = at < 2 ? 0.0 : rows[at - 2].row - before.row;
      final moved = before.row - frame.row;
      if (moved < -.01 || moved > step + .01) off.add(name);
    }
  }
  return (
    asClicked: _near(first.row, clicked),
    folded: feet.length > 1 && feet.last < feet.first,
    off: off.join(', '),
  );
}

/// The commit's row of the long branch in the middle of History's view
/// now, by its subject, and the one over it.
({Finder middle, Finder over}) _middleCommitRows(WidgetTester tester) {
  final view = tester.getRect(historyCode);
  Finder rowOf(String subject) => find.ancestor(
    of: inHistory(find.text(subject)),
    matching: find.byType(HistoryRow),
  );
  final shown =
      [
        for (final text in tester.widgetList<Text>(
          inHistory(find.textContaining('of the long branch')).hitTestable(),
        ))
          text.data!,
      ]..sort(
        (a, b) => tester
            .getRect(rowOf(a))
            .top
            .compareTo(tester.getRect(rowOf(b)).top),
      );
  final at = shown.indexWhere(
    (subject) => tester.getRect(rowOf(subject)).center.dy >= view.center.dy,
  );
  return (middle: rowOf(shown[at]), over: rowOf(shown[at - 1]));
}

/// The second commit's row in History, its header while it's open.
final _secondCommitRow = find.ancestor(
  of: inHistory(find.text('Keep the picked model once')),
  matching: find.byType(HistoryRow),
);

/// A branch of five commits, the newest first.
final _fiveCommits = LongBranch.of(5);

/// Each of [branch]'s commits as git reads it: changing picker.dart.
List<ReviewCommitDiff> _pickerIn(Review branch) => [
  for (final commit in branch.commits)
    ReviewCommitDiff(
      key: commit.key,
      sha: commit.sha,
      parent: commit.parents.single,
      files: [ReviewPage.secondDiff.files.first],
    ),
];

/// The row in History of the long branch's commit [n].
Finder _commitRow(int n) => find.ancestor(
  of: inHistory(find.text('Commit $n of the long branch')),
  matching: find.byType(HistoryRow),
);

/// A file whose first line wraps over many rows, then 79 short ones.
const _wrapped = 'lib/wrapped.dart';

/// The second commit as git reads it: sixteen files, then [_wrapped], then
/// eight more.
final _sixteenThenWrapped = ReviewCommitDiff(
  key: ReviewPage.second,
  sha: ReviewPage.second,
  parent: ReviewPage.first,
  files: [
    for (var n = 0; n < 16; n++)
      ReviewFile(path: 'lib/before_$n.dart', changes: const []),
    addedFile(_wrapped, 'wrapped', [
      '// ${List.filled(400, 'wrapped words').join(' ')}',
      for (var n = 1; n < 80; n++) '// line $n',
    ], by: ReviewPage.second),
    for (var n = 0; n < 8; n++)
      ReviewFile(path: 'lib/after_$n.dart', changes: const []),
  ],
);
