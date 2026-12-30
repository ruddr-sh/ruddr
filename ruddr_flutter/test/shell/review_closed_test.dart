import 'package:flutter/services.dart' show TextSelection;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NoteCard, PageBar, PagePhoneBar, SheetThread;
import 'package:ruddr_flutter/src/shell/review_post.dart'
    show ReopenReviewButton;
import 'package:ruddr_flutter/src/shell/review_state.dart' show ReviewKey;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/code_cursor.dart' show clickWord;
import '../support/go_to.dart';
import '../support/links.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart' show gitHubCardIn;
import 'review_itself_test.dart' show itselfRow;
import 'review_outdated_test.dart' show quotedIn;
import 'review_waiting_file_test.dart' show replyOf, viewWith;

// A closed review (A218; review/p7 A: "A closed review keeps its threads,
// not its code"): opened, its list holds Threads alone, the thread chosen
// standing in the code's place, its lines as its note keeps them, as an
// outdated thread shows them (L294); its head says how it closed, Reopen
// in Post review's place, which reads its code again (S334); a PR's
// Conversation a link to the PR on GitHub; and nothing reads its code.

/// The keys the review's list has, by their words, of every key a list
/// can have: Units, Files, Threads and Commits.
List<String> keysIn(WidgetTester tester) => [
  for (final ReviewKey(:label) in ReviewKey.values)
    if (inReviewList(
      find.textContaining(RegExp('^$label')),
    ).evaluate().isNotEmpty)
      label,
];

/// Each note's card in the review.
Finder get noteCard => inReview(find.byType(NoteCard));

/// Reopen and Post review on the review's head.
Finder get reopenOnHead => find.descendant(
  of: inReview(find.byType(PageBar)),
  matching: find.widgetWithText(Button, ReopenReviewButton.label),
);

void main() {
  readsSemantics();

  group(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43 and none of its code, as the server reads a closed one,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PullReview.closeAs(ReviewClose.merged),
          ]),
        ),
      );

      testWidgets('when it opens given the window, '
          'then its list holds Threads alone.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(keysIn(tester), ['Threads']);
      });

      testWidgets(
        'when it opens given the window, '
        "then your note's card stands in the code's place, none in its list, the picker's lines 42 to 43 at its top as your note keeps them.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              inList: find
                  .descendant(of: reviewList, matching: find.byType(NoteCard))
                  .evaluate()
                  .length,
              quoted: quotedIn(tester, noteCard),
            ),
            (
              inList: 0,
              quoted:
                  '42     if (model == state) return;\n'
                  '43     state = model;',
            ),
          );
        },
      );

      testWidgets('when it opens given the window, '
          'then its head says merged, with Reopen and no Post review.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          (
            merged: inReview(
              find.descendant(
                of: find.byType(PageBar),
                matching: find.text('merged'),
              ),
            ).evaluate().length,
            reopen: reopenOnHead.evaluate().length,
            post: postOnHead.evaluate().length,
          ),
          (merged: 1, reopen: 1, post: 0),
        );
      });

      testWidgets('when it opens docked beside its chat, '
          'then its head says merged.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewDocked(tester);

        expect(
          inReview(
            find.descendant(
              of: find.byType(PageBar),
              matching: find.text('merged'),
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when it opens docked beside its chat and your note's row is clicked in Threads, "
        "then its card stands in the code's place, the list folded away.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);

          await tester.tap(
            inReviewList(find.textContaining('Return before keeping it?')),
          );
          await letPageSettle(tester);

          expect(
            (
              cards: noteCard.evaluate().length,
              list: reviewList.evaluate().length,
            ),
            (cards: 1, list: 0),
          );
        },
      );

      testWidgets(
        'when it opens given the window, Reopen is clicked on its head, and the server reads its code again, '
        'then its list holds Files, Threads and Commits again, the picker among its files.',
        (tester) async {
          backend.reopensAs[ReviewPage.id] = PullReview.reviewOf();
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(reopenOnHead);
          await letPageSettle(tester);

          expect(
            (
              reopened: backend.reviewsReopened.join(', '),
              keys: keysIn(tester).join(', '),
              picker: inReviewList(find.text('picker.dart')).evaluate().length,
            ),
            (
              reopened: '${ReviewPage.id}',
              keys: 'Files, Threads, Commits',
              picker: 1,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43, then your note on the review itself, and none of its code, "
    'when it opens given the window and your note on the review itself is clicked in Threads, '
    "then its card stands in the code's place, alone.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          ReviewPage.itselfNote,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(itselfRow);
      await letPageSettle(tester);

      expect(
        [
          for (final card in tester.widgetList<NoteCard>(noteCard))
            card.thread.note?.id,
        ],
        [ReviewPage.itselfNote.id],
      );
    },
  );

  testWidgets(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43, then your note on the review itself, and none of its code, while its branch took a third commit, "
    'when it opens given the window, your note on the review itself is clicked in Threads, Reopen is clicked on its head, and the server reads its code again at the third commit, '
    'then its list holds Files, Threads and Commits again, the picker among its files, no commit waiting.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          ReviewPage.itselfNote,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      )..reopensAs[ReviewPage.id] = PullReview.atThird();
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(itselfRow);
      await letPageSettle(tester);
      await tester.tap(reopenOnHead);
      await letPageSettle(tester);

      expect(
        (
          keys: keysIn(tester).join(', '),
          picker: inReviewList(find.text('picker.dart')).evaluate().length,
          waits: commitWaits.evaluate().length,
        ),
        (keys: 'Files, Threads, Commits', picker: 1, waits: 0),
      );
    },
  );

  testWidgets(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43 and your review's summary its agent drafted, and none of its code, "
    'when it opens given the window and Your review is clicked in Threads, '
    "then its card stands in the code's place with the summary its agent drafted.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.summaryAsked,
          PullReview.summaryDrafted,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(
        inReviewList(find.text('Your review', findRichText: true)),
      );
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: noteCard,
          matching: find.text(
            'The pick reads well; one early return explained on its lines.',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the review of PR #212, closed as the PR merged, keeping tvaldez's thread on the picker's lines 42 to 43, where its agent drafted your reply, and none of its code, "
    'when it opens given the window, '
    "then GitHub's card of the thread stands in the code's place with the reply its agent drafted.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime(2026, 11, 23, 11),
            id: 'n4',
            note: 'n4',
            words: '',
            path: '${ReviewPage.picker}:42-43',
            text: 'tvaldez: Why return when the model is picked already?',
            github: 501,
            asksDraft: true,
          ),
          PageEntry(
            kind: PageEntryKind.draft,
            at: DateTime(2026, 11, 23, 11, 2),
            id: 'n5',
            note: 'n4',
            words: 'It returns so that a second pick keeps nothing.',
          ),
          PullReview.closeAs(ReviewClose.merged),
        ]),
      );
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(
        find.descendant(
          of: gitHubCardIn(threadAlone),
          matching: find.text(
            'It returns so that a second pick keeps nothing.',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the review of PR #212 open given the window, your note on the picker's lines 42 to 43, and Go to open on its code, "
    "when its PR merges, the server reading it closed, and 'pick' is typed in Go to, "
    'then nothing is asked of its code: no symbol and no file found.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.reviewOf(),
        view: ReviewPage.viewOf([ReviewPage.note]),
        symbols: const [ReviewPage.pickSymbol],
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await clickWord(
        tester,
        reviewCode,
        '    final picked = ref.watch(pickedProvider);',
        'picked',
      );
      await pressCtrlK(tester);

      backend
        ..tellPage(
          ReviewPage.id,
          backend
              .pageViewOf(ReviewPage.id)!
              .gained(PullReview.closeAs(ReviewClose.merged)),
        )
        ..tellReview(PullReview.closedReview());
      await letPageSettle(tester);
      await typeInGoTo(tester, 'pick');

      expect([
        ...backend.reviewSymbolsAsked,
        ...backend.reviewFindsAsked,
      ], isEmpty);
    },
  );

  testWidgets(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43 and none of its code, "
    'when it opens given the window and Conversation is clicked in its list, '
    'then the PR opens on GitHub, in the browser.',
    (tester) async {
      final links = OpenedLinks();
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      );
      await startWithReview(tester, backend, overrides: [links.override]);
      await openReviewExpanded(tester);

      await tester.tap(conversationRow);
      await letPageSettle(tester);

      expect(links.opened, [
        (Uri.parse(PullReview.url), LaunchMode.externalApplication),
      ]);
    },
  );

  testWidgets(
    "Given the review of PR #212, its close as the PR merged the last entry of its thread, with your note on the picker's lines 42 to 43, while the server's last read of it still holds the picker's changes, as one read just before it closed, "
    'when it opens given the window, '
    'then no read of its code goes out: no file shown, no changes, lines, commits or hovers asked.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.reviewOf(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      );
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect([
        ...backend.reviewFilesShown,
        ...backend.reviewChangesRead,
        ...backend.reviewLinesRead,
        for (final commits in backend.reviewLensesRead) commits.join(' '),
        for (final at in backend.reviewHoversAsked) '$at',
      ], isEmpty);
    },
  );

  testWidgets(
    "Given the review of PR #212's card in its chat, the review waiting on you for its agent's answer to your note on the picker's lines 42 to 43, which you haven't read, its close as the PR merged the last entry of its thread, while the server's last read of it still holds the picker's changes, "
    "when the card's Open review is clicked, "
    "then your note's card stands in the code's place with its agent's answer.",
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(waitsOnYou: () => WorkWaits.answer),
        review: PullReview.reviewOf(),
        view: viewWith(
          [
            ReviewPage.note,
            replyOf('n1', 'n2', 'Yes: it returns first now.'),
            PullReview.closeAs(ReviewClose.merged),
          ],
          {'n1'},
        ),
      );
      await startWithReview(tester, backend);

      await tester.tap(find.text('Open review'));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        find.descendant(
          of: noteCard,
          matching: find.text('Yes: it returns first now.', findRichText: true),
        ),
        findsOneWidget,
      );
    },
  );

  group(
    "Given the review of PR #212 open given the window, your comment on lines 42 to 43 drafted, and the server refusing Post once its PR merged,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          sheet: PullReview.sheetOf(),
        );
        backend.reviewPostRefusals[ReviewPage.id] = [
          'the PR is merged, so its review closed and Post sends nothing: '
              'see it on GitHub at ${PullReview.url}',
        ];
      });

      testWidgets(
        'when its Post sheet is opened from its head, its PR merges, its close coming into its thread, and Post review is clicked on its sheet, '
        "then the sheet stays open, saying the server's refusal in its words.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openPostSheet(tester);
          backend.tellPage(
            ReviewPage.id,
            backend
                .pageViewOf(ReviewPage.id)!
                .gained(PullReview.closeAs(ReviewClose.merged)),
          );
          await letPageSettle(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            inPostSheet(
              find.text(
                'the PR is merged, so its review closed and Post sends '
                'nothing: see it on GitHub at ${PullReview.url}',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its Post sheet is opened from your review in its Conversation, its PR merges, its close coming into its thread, and Post review is clicked on its sheet, '
        "then the sheet stays open, saying the server's refusal in its words.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openConversation(tester);
          await tester.ensureVisible(postInConversation);
          await tester.tap(postInConversation);
          await letPageSettle(tester);
          backend.tellPage(
            ReviewPage.id,
            backend
                .pageViewOf(ReviewPage.id)!
                .gained(PullReview.closeAs(ReviewClose.merged)),
          );
          await letPageSettle(tester);

          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            inPostSheet(
              find.text(
                'the PR is merged, so its review closed and Post sends '
                'nothing: see it on GitHub at ${PullReview.url}',
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43 and none of its code, its project named accessibility_and_localisation_toolkit_for_phones, "
    'when Open review is tapped on the phone, '
    "then its head's line ends with merged, whole, its project's name cut short before it.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      );
      backend.projects = [
        for (final project in backend.projects)
          project.id == ReviewPage.row.project
              ? project.renamed(
                  name: 'accessibility_and_localisation_toolkit_for_phones',
                  renaming: null,
                )
              : project,
      ];

      await openReviewOnPhone(tester, backend);

      final status = find.textRange
          .ofSubstring(
            'merged',
            descendentOf: inReview(find.byType(PagePhoneBar)),
          )
          .evaluate()
          .single;
      final boxes = status.renderObject.getBoxesForSelection(
        TextSelection(
          baseOffset: status.textRange.start,
          extentOffset: status.textRange.end,
        ),
      );
      expect(
        (
          shown: boxes.isNotEmpty,
          inside: boxes.every(
            (box) => box.right <= status.renderObject.size.width,
          ),
          cut: status.renderObject.text.toPlainText().contains('…'),
        ),
        (shown: true, inside: true, cut: true),
      );
    },
  );

  group(
    "Given the review of PR #212, closed as the PR merged, keeping your note on the picker's lines 42 to 43 and none of its code, Design pages open on the phone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PullReview.closeAs(ReviewClose.merged),
          ]),
        ),
      );

      testWidgets(
        'when Open review is tapped, '
        'then its list holds Threads alone, Reopen at its foot in place of Post review.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(
            (
              keys: keysIn(tester).join(', '),
              reopen: inReview(
                find.widgetWithText(Button, ReopenReviewButton.label),
              ).evaluate().length,
              post: inReview(
                find.widgetWithText(Button, 'Post review'),
              ).evaluate().length,
            ),
            (keys: 'Threads', reopen: 1, post: 0),
          );
        },
      );

      testWidgets('when Open review is tapped, '
          'then its head says merged.', (tester) async {
        await openReviewOnPhone(tester, backend);

        expect(
          inReview(
            find.descendant(
              of: find.byType(PagePhoneBar),
              matching: find.textContaining('merged'),
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when Open review and your note's row in Threads are tapped, "
        'then the sheet comes up on your thread, quoting the picker\'s lines 42 to 43 as your note keeps them.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          expect(
            quotedIn(tester, inReviewSheet(find.byType(SheetThread))),
            '42     if (model == state) return;\n'
            '43     state = model;',
          );
        },
      );
    },
  );
}
