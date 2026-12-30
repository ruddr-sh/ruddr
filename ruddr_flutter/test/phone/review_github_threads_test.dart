import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, ReviewGitHub, ReviewGitHubThread;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show DraftCommentChip, OpensCard, PendingReply, SheetThread;
import 'package:ruddr_flutter/src/widgets/avatar.dart' show Avatar;
import 'package:ruddr_flutter/src/widgets/github_face.dart' show GitHubFace;

import '../shell/review_notes_test.dart' show line42;
import '../shell/review_outdated_test.dart' show quotedIn;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/keys.dart' show findTip;
import '../support/semantics.dart';
import 'review_github_comment_test.dart' show openSheetOn;

// A PR's threads on GitHub on the phone (A197; review.md, *The phone*: "a
// tap on ringed lines opens their thread as the phone's sheet, with reply,
// Resolve and Draft comment"): the same thread as on the desktop, in the
// page's sheet, an outdated one quoting its lines as they were (A223).

/// The GitHub thread the sheet shows, and what [finder] finds in it.
Finder get sheetGitHubThread => inReviewSheet(
  find.byWidgetPredicate(
    (widget) => widget is SheetThread && widget.github != null,
  ),
);
Finder inSheetThread(Finder finder) =>
    find.descendant(of: sheetGitHubThread, matching: finder);

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review open on the phone, your GitHub login not known, and your reply waiting in tvaldez's thread on the picker's lines 42 to 43, "
    "when its lines are tapped, "
    'then your reply says You on its sheet, with no face (L742).',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: '',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
            PageEntry(
              kind: PageEntryKind.draft,
              at: DateTime(2026, 11, 23, 11, 2),
              id: 'n5',
              note: 'n4',
              words: 'It returns so that a second pick keeps nothing.',
              byYou: true,
            ),
          ],
        ),
      );
      await openOnPhone(tester, 'picker.dart');

      await tester.tap(phoneLine(line42.trimLeft()));
      await letPageSettle(tester);

      Finder inReply(Finder finder) =>
          find.descendant(of: find.byType(PendingReply), matching: finder);
      expect(
        (
          you: inReply(find.textContaining('You · ')).evaluate().length,
          faces:
              inReply(find.byType(Avatar)).evaluate().length +
              inReply(find.byType(GitHubFace)).evaluate().length,
        ),
        (you: 1, faces: 0),
      );
    },
  );

  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        "then the sheet comes up on GitHub's card alone, tvaldez's comment and its box at rest, with Ask Design pages on its head, and no Draft comment (thread-apart/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, PullReview.backend());

          await tester.tap(threadsKey);
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          expect(
            (
              comment: inSheetThread(
                find.textContaining(
                  'Why return when the model is picked already?',
                  findRichText: true,
                ),
              ).evaluate().length,
              ask: inSheetThread(
                find.text(OpensCard.askLabel('Design pages')),
              ).evaluate().length,
              box: inSheetThread(find.byType(EditableText)).evaluate().length,
              draft: inReviewSheet(
                find.text(DraftCommentChip.label),
              ).evaluate().length,
            ),
            (comment: 1, ask: 1, box: 1, draft: 0),
          );
        },
      );

      testWidgets('when the picker and its lines 42 to 43 are tapped, '
          "then the sheet comes up on tvaldez's thread.", (tester) async {
        await openReviewOnPhone(tester, PullReview.backend());
        await openOnPhone(tester, 'picker.dart');

        await tester.tap(phoneLine(line42.trimLeft()));
        await letPageSettle(tester);

        expect(sheetGitHubThread, findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, your note on the picker's lines 42 to 43 and the comment its agent drafted on them, "
    "when its list's Threads, the note's row and its sheet's box are tapped, "
    "then the sheet shows the draft in GitHub's card, drafted by its agent, and Draft again in the box's foot (L735).",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(thread: [ReviewPage.note, PullReview.lineDrafted]),
      );

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(
          find.textContaining('Return before keeping it?', findRichText: true),
        ),
      );
      await letPageSettle(tester);
      await tester.tap(inReviewSheet(find.byType(EditableText)));
      await letFootOpen(tester);

      expect(
        (
          draft: find
              .descendant(
                of: inReviewSheet(find.byType(PendingReply)),
                matching: find.textContaining('drafted by Design pages · '),
              )
              .evaluate()
              .length,
          again: inReviewSheet(
            find.text(DraftCommentChip.againLabel),
          ).evaluate().length,
        ),
        (draft: 1, again: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, your note on the picker's lines 42 to 43 open on its sheet, and \"Say why, too.\" written in its box, "
    "when Design pages' draft of your comment comes, "
    "then the box keeps your words, and its Draft comment reads Draft again (L735).",
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note],
        github: PullReview.githubOf(threads: const []),
      );
      await openReviewOnPhone(tester, backend);
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      final box = inReviewSheet(find.byType(EditableText));
      await tester.enterText(box, 'Say why, too.');
      await letFootOpen(tester);

      backend.draftInPageNote(ReviewPage.id, 'n1', 'It returns early.');
      await letPageSettle(tester);

      expect(
        (
          words: tester.widget<EditableText>(box).controller.text,
          first: inReviewSheet(
            find.text(DraftCommentChip.label),
          ).evaluate().length,
          again: inReviewSheet(
            find.text(DraftCommentChip.againLabel),
          ).evaluate().length,
        ),
        (words: 'Say why, too.', first: 0, again: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub waiting on you, and your note on the picker's lines 12 to 13, answered, "
    "when its list's Threads, your note's row and the thread after on its sheet are tapped, "
    "then the sheet shows tvaldez's thread.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n1',
              note: 'n1',
              words: 'Why watch the pick here?',
              path: '${ReviewPage.picker}:12-13',
              address: ReviewPage.second,
            ),
          ],
        ),
      );

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 12–13  picker.dart')));
      await letPageSettle(tester);
      await tester.tap(inReviewSheet(findTip('The thread after')));
      await letPageSettle(tester);

      expect(sheetGitHubThread, findsOneWidget);
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, and tvaldez's thread on GitHub outdated, written on the picker's lines 12 to 13 at the first commit, which the second changed since, "
    "when its list's Threads and the thread's row are tapped, "
    'then the sheet comes up on the thread, quoting lines 12 and 13 as the first commit wrote them.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          github: ReviewGitHub(
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.picker,
                originalLine: 13,
                originalStartLine: 12,
                side: CodeSide.head,
                commit: ReviewPage.first,
                text:
                    '    final chosen = ref.watch(chosenProvider);\n'
                    '    return ModelList(models, chosen: chosen);',
                outdated: true,
                comments: PullReview.thread.comments,
              ),
            ],
          ),
        ),
      );

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 12–13  picker.dart')));
      await letPageSettle(tester);

      expect(
        quotedIn(tester, sheetGitHubThread),
        '12     final chosen = ref.watch(chosenProvider);\n'
        '13     return ModelList(models, chosen: chosen);',
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, and tvaldez's thread on GitHub on the model list's lines 5 to 6, a file the first commit added and the second took out of the review, "
    "when its list's Threads and the thread's row are tapped, "
    'then the sheet comes up on the thread, quoting lines 5 and 6 as the first commit wrote them.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          github: ReviewGitHub(
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.modelList,
                originalLine: 6,
                originalStartLine: 5,
                side: CodeSide.head,
                commit: ReviewPage.first,
                text: '  final List<Model> models;\n  final Model? picked;',
                outdated: true,
                comments: PullReview.thread.comments,
              ),
            ],
          ),
        ),
      );

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 5–6  model_list.dart')));
      await letPageSettle(tester);

      expect(
        quotedIn(tester, sheetGitHubThread),
        '5   final List<Model> models;\n'
        '6   final Model? picked;',
      );
    },
  );
}
