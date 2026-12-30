import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show Widget;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePhoneBar;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewList;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;

import '../support/builds.dart' show builtOf;
import '../support/code_cursor.dart' show linesStoodOnIn, numbersInInk;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_phone_test.dart' show line10, removed12;

// The review's list on the phone as page 4 drew it (A135): its progress,
// a commit on two lines, History and All changes under Commits; and each
// file's changes left, its lines added and removed never in their place,
// the phone having no pointer to rest on its row (A149; round 4's *Files*).

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, the picker's review in its chat, none of its 3 changes marked,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when its card's Open review is tapped, "
          'then its progress reads 3 changes to review over an empty bar.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        expect(progressShown(tester), (
          words: '3 changes to review',
          filled: 0,
        ));
      });

      testWidgets(
        "when Open review, the picker's row and its first change's box are tapped, and then Back, "
        'then its progress reads 2 changes to review, a third of its bar filled.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          await tester.tap(phoneBoxOn(removed12.trimLeft()));
          await letPageSettle(tester);

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(progressShown(tester), (
            words: '2 changes to review',
            filled: 33,
          ));
        },
      );

      testWidgets("when its card's Open review is tapped, "
          "then the picker's row reads its 2 changes left.", (tester) async {
        await openReviewOnPhone(tester, backend);

        expect(listRowOf(tester, 'picker.dart'), ['picker.dart', '2']);
      });

      testWidgets(
        'when Open review and Commits are tapped, '
        'then its second commit reads fix, Keep the picked model once over c2c2c2c and Nov 6, with its 3 changes left.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(listRowOf(tester, 'Keep the picked model once'), [
            'fix',
            'Keep the picked model once',
            'c2c2c2c',
            'Nov 6',
            '3',
          ]);
        },
      );

      testWidgets(
        'when Open review, Commits and History are tapped, '
        "then History lists the second commit open, its header saying who wrote it, when and its sha, then the first with its type and subject over its sha, who, when and its changes, and how many are left (round 5: a commit opens with its header).",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);

          expect(historyShown(tester), [
            [
              'left',
              'fix',
              'Keep the picked model once',
              'app-implementer · Nov 6, 13:30 · c2c2c2c',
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

      testWidgets('when Open review, Commits and All changes are tapped, '
          "then the code shows the picker's changes and its test's.", (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);

        await tester.tap(inReviewList(find.text('All changes')));
        await letPageSettle(tester);

        expect(
          (
            picker: phoneLine(line10.trimLeft()).evaluate().length,
            test: phoneLine('void main() {').evaluate().length,
          ),
          (picker: 1, test: 1),
        );
      });

      testWidgets(
        'when Open review and Commits are tapped, '
        'then the list builds, showing the commits, and neither the review nor its bar builds (A321).',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          final built = await builtOf<Widget>(() async {
            await tester.tap(inReviewList(find.text('Commits')));
            await letPageSettle(tester);
          });

          expect(
            (
              commits: inReviewList(find.text('History')).evaluate().length,
              list: built.whereType<ReviewList>().isNotEmpty,
              review: built.whereType<ReviewPane>().length,
              bar: built.whereType<PagePhoneBar>().length,
            ),
            (commits: 1, list: true, review: 0, bar: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, the picker's review in its chat, its second commit of five files, "
    'when Open review, Commits and History are tapped, '
    "then the second commit, open in History, reads each of its five files, none cut.",
    (tester) async {
      final review = withFiveFiles();
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          review: review,
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              files: [
                for (final path in review.commits.last.files)
                  ReviewFile(path: path, changes: const []),
              ],
            ),
          ],
        ),
      );
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);

      await tester.tap(inReviewList(find.text('History')));
      await letPageSettle(tester);

      bool cut(String name) => tester
          .renderObject<RenderParagraph>(inHistory(find.text(name)))
          .didExceedMaxLines;
      expect(
        {
          for (final name in [
            'picker.dart',
            'picker_test.dart',
            'model_names_cache.dart',
            'model_picker_state.dart',
            'model_picker_strings.dart',
          ])
            name: cut(name),
        },
        {
          'picker.dart': false,
          'picker_test.dart': false,
          'model_names_cache.dart': false,
          'model_picker_state.dart': false,
          'model_picker_strings.dart': false,
        },
      );
    },
  );

  // The phone's code has no cursor to read by: the line gone to takes the
  // cursor's line's two edges (L723).
  group(
    "Given picker.dart open in the review's History on the phone, on its second commit,",
    () {
      const wrote = '    return ModelList(models, picked: picked);';
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );

      testWidgets(
        'when Go to it in this review is tapped, '
        "then the code shows the line the commit wrote, edged alone as the cursor's line is (L723).",
        (tester) async {
          await openHistoryOnPhone(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.tap(
            inHistory(find.bySemanticsLabel('Go to it in this review')),
          );
          await letPageSettle(tester);

          expect(linesStoodOnIn(tester, phoneCode), [wrote]);
        },
      );

      testWidgets(
        'when Go to it in this review is tapped, '
        "then the number of the line the commit wrote, 13, alone is in ink (L723).",
        (tester) async {
          await openHistoryOnPhone(tester, backend);
          await tester.tap(historyFileRow(ReviewPage.picker));
          await letPageSettle(tester);

          await tester.tap(
            inHistory(find.bySemanticsLabel('Go to it in this review')),
          );
          await letPageSettle(tester);

          expect(numbersInInk(tester, phoneCode), ['13']);
        },
      );

      testWidgets('when Go to it in this review is tapped, then Next change, '
          'then no line is edged any more (L723).', (tester) async {
        await openHistoryOnPhone(tester, backend);
        await tester.tap(historyFileRow(ReviewPage.picker));
        await letPageSettle(tester);
        await tester.tap(
          inHistory(find.bySemanticsLabel('Go to it in this review')),
        );
        await letPageSettle(tester);

        await tester.tap(inReview(find.bySemanticsLabel('Next change')));
        await letPageSettle(tester);

        expect(linesStoodOnIn(tester, phoneCode), isEmpty);
      });
    },
  );
}

/// The picker's review whose second commit also adds a line to each of
/// three more files beside the picker and its test, five in all, each to
/// review.
Review withFiveFiles() {
  final review = ReviewPage.reviewOf();
  const more = [
    'lib/models/model_names_cache.dart',
    'lib/models/model_picker_state.dart',
    'lib/models/model_picker_strings.dart',
  ];
  return Review(
    page: review.page,
    branch: review.branch,
    baseBranch: review.baseBranch,
    base: review.base,
    head: review.head,
    files: [
      ...review.files,
      for (final (at, path) in more.indexed)
        ReviewFile(
          path: path,
          status: ReviewFileStatus.added,
          changes: [
            ReviewChange(
              id: 'f$at',
              newStart: 1,
              newCount: 1,
              commits: const [ReviewPage.second],
              lines: [
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: 1,
                  text: "// The model's names, part $at.",
                  commit: ReviewPage.second,
                ),
              ],
            ),
          ],
        ),
    ],
    commits: [
      ReviewPage.firstCommit,
      ReviewCommit(
        sha: ReviewPage.second,
        subject: ReviewPage.secondCommit.subject,
        author: ReviewPage.secondCommit.author,
        at: ReviewPage.secondCommit.at,
        files: [...ReviewPage.secondCommit.files, ...more],
        changes: [
          ...?ReviewPage.secondCommit.changes,
          for (var at = 0; at < more.length; at++) 'f$at',
        ],
      ),
    ],
    state: ReviewState(
      head: review.state.head,
      seenHead: review.state.seenHead,
      files: [
        ...review.state.files,
        for (final path in more)
          ReviewRow(key: path, group: ReviewGroup.toReview, changes: 1),
      ],
      commits: review.state.commits,
    ),
  );
}
