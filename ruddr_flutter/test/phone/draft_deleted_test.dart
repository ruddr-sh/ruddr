import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart' show IssueReply;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueReplyCard;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PendingReply;

import '../shell/draft_deleted_test.dart' show replyDrafted, toastSays;
import '../shell/review_github_comment_test.dart' show inPending, pendingIn;
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/unposted.dart';
import 'project_unposted_test.dart' show pressUnpostedLong;
import 'review_github_comment_test.dart' show openSheetOn;
import 'review_github_threads_test.dart' show sheetGitHubThread;

// What you delete before you post it, on the phone: the same act as the
// desktop's, its toast and its Undo (A670).

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, and the comment its agent drafted on the picker's lines 42 to 43, in its thread's sheet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
        ),
      );

      Finder draft() => inReviewSheet(find.byType(PendingReply));

      Future<void> open(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend);
        await tester.tap(threadsKey);
        await letPageSettle(tester);
        await tester.tap(
          inReviewList(
            find.textContaining(
              'Return before keeping it?',
              findRichText: true,
            ),
          ),
        );
        await letPageSettle(tester);
      }

      Future<void> delete(WidgetTester tester) async {
        await tester.tap(
          find.descendant(
            of: draft(),
            matching: find.bySemanticsLabel('Delete'),
          ),
        );
        await letPageSettle(tester);
      }

      testWidgets('when its Delete is tapped, '
          'then it goes, the toast saying so over its first line (A670).', (
        tester,
      ) async {
        await open(tester);

        await delete(tester);

        expect(
          (waiting: draft().evaluate().length, toast: toastSays(tester)),
          (
            waiting: 0,
            toast: 'Comment deleted: ${PullReview.lineDrafted.words}',
          ),
        );
      });

      testWidgets("when its Delete is tapped, then the toast's Undo, "
          'then it waits there again (A670).', (tester) async {
        await open(tester);
        await delete(tester);

        await tester.tap(find.text('Undo'));
        await letPageSettle(tester);

        expect(
          (waiting: draft().evaluate().length, toast: toastSays(tester)),
          (waiting: 1, toast: null),
        );
      });
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, and your reply \"It keeps nothing.\" waiting in tvaldez's thread on GitHub, "
    "when its Delete is tapped in the thread's sheet, then the toast's Undo, "
    'then the toast said Reply deleted over its words, and it waits there again (A670).',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(thread: replyDrafted('It keeps nothing.')),
      );
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await tester.tap(
        inPending(sheetGitHubThread, find.bySemanticsLabel('Delete')),
      );
      await letPageSettle(tester);
      final said = toastSays(tester);
      final left = pendingIn(sheetGitHubThread).evaluate().length;

      await tester.tap(find.text('Undo'));
      await letPageSettle(tester);

      expect(
        (
          said: said,
          left: left,
          back: pendingIn(sheetGitHubThread).evaluate().length,
        ),
        (said: 'Reply deleted: It keeps nothing.', left: 0, back: 1),
      );
    },
  );

  testWidgets(
    "Given a comment of yours on #5602's lines under Unposted, on the phone, "
    "when Delete is tapped in its long press, then the toast's Undo, "
    'then Unposted went with its row, and is back with it (A670).',
    (tester) async {
      final backend = HarborUnposted.backend();
      await backend.commentOnLines(
        HarborAsk.page,
        ReviewPage.note.path!,
        ReviewPage.second,
        'Return before keeping it.',
      );
      await startOnHarborPhone(tester, backend);
      await chooseTab(tester, 'Unposted');
      await pressUnpostedLong(tester, 5602);
      await tapInRowMenu(tester, 'Delete');
      final left = viewTabsRead(tester).last;

      await tester.tap(find.text('Undo'));
      await waitOutMotion(tester);
      await chooseTab(tester, 'Unposted');

      expect(
        (left: left, back: unpostedRow(5602).evaluate().length),
        (left: 'Community 48', back: 1),
      );
    },
  );

  testWidgets(
    "Given harbor's issue open on the phone, your reply to it waiting for Post, "
    "when its Delete is tapped, then the toast's Undo, "
    'then it waits there again (A670).',
    (tester) async {
      final backend = HarborIssues.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.replied(
            IssueReply(
              words: 'A shorter berth path is on its way.',
              at: HarborIssues.drawnAt,
            ),
          ),
        );
      await openLocalDatabaseOnPhone(tester, backend);
      final card = inIssue(find.byType(IssueReplyCard));
      await tester.tap(buttonIn(card, 'Delete'));
      await waitOutMotion(tester);
      final gone = card.evaluate().isEmpty;

      await tester.tap(find.text('Undo'));
      await waitOutMotion(tester);

      expect((gone: gone, back: card.evaluate().length), (gone: true, back: 1));
    },
  );
}
