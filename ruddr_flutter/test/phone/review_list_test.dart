import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import 'review_phone_test.dart' show line10, phoneBoxOn, removed12;

// The review's list on the phone as page 4 drew it (A135): its progress,
// a commit on two lines, History and All changes under Commits; and each
// file's changes left, its lines added and removed never in their place,
// the phone having no pointer to rest on its row (A149; round 4's *Files,
// as the first design draws them*).

void main() {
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
        'then its second commit reads Keep the picked model once over c2c2c2c · fix · Nov 6, with its 3 changes left.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(listRowOf(tester, 'Keep the picked model once'), [
            'Keep the picked model once',
            'c2c2c2c · fix · Nov 6',
            '3',
          ]);
        },
      );

      testWidgets(
        'when Open review, Commits and History are tapped, '
        "then the list's place lists the second commit, then the first, each with its sha, type, date and author over its files.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);

          expect(historyListed(tester), [
            'Keep the picked model once',
            'c2c2c2c · fix · Nov 6 · app-implementer',
            '2 files · picker.dart, picker_test.dart',
            '3',
            'Pick a model by its name',
            'a1a1a1a · feat · Nov 6 · app-implementer',
            '1 file · picker.dart',
            '1',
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
    },
  );

  testWidgets(
    "Given Design pages open on the phone, the picker's review in its chat, its second commit of five files, "
    'when Open review, Commits and History are tapped, '
    "then the second commit's files read each of the five, none cut.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(review: withFiveFiles()),
      );
      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);

      await tester.tap(inReviewList(find.text('History')));
      await letPageSettle(tester);

      const files =
          '5 files · picker.dart, picker_test.dart, model_names_cache.dart, '
          'model_picker_state.dart, model_picker_strings.dart';
      expect(
        tester.renderObject<RenderParagraph>(inHistory(find.text(files))),
        isA<RenderParagraph>().having(
          (files) => files.didExceedMaxLines,
          'cut',
          false,
        ),
      );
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
          ...ReviewPage.secondCommit.changes,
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
