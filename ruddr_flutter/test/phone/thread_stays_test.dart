import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/thread_stays_test.dart'
    show
        eighthReply,
        longGitHubTalk,
        n4LongBackend,
        n4TalkedView,
        readComment,
        readReply,
        reply;
import '../support/app.dart';
import '../support/decision_read.dart' show allAt, readAt, topsOf;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone;
import 'review_github_threads_test.dart' show inSheetThread;
import 'thread_queue_back_test.dart' show openContextWholeOnPhone;

// What you read of a page's thread or a review's in the phone's sheet, or of
// a chat's on its own screen, stays under your eyes as what's above it in the
// thread changes (A567).

void main() {
  readsSemantics();

  testWidgets(
    "Given the decisions page full screen on the phone, n4's thread whole in the sheet and scrolled to a reply under your note, "
    'when your note over it grows from one paragraph to six, edited on your other device, '
    'then the reply stays where it stands, frame by frame.',
    (tester) async {
      final backend = n4LongBackend(long: 1);
      await startPhoneWithPage(
        tester,
        backend,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      await backToTheList(tester);
      await tester.tap(n4Row);
      await letPageSettle(tester);
      final reply = find.descendant(
        of: theSheet,
        matching: find.text(readReply, findRichText: true),
      );
      await readAt(tester, reply, under: 40);
      final stood = tester.getTopLeft(reply).dy;

      backend.tellPage(PagesPage.id, n4TalkedView(long: 6));
      await deliver(tester);
      final tops = await topsOf(tester, reply);

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given a pull request's review open on the phone, tvaldez's thread on GitHub whole in the sheet and scrolled to its fourth comment, "
    'when its first comment grows from one paragraph to six, edited on GitHub, '
    'then the fourth stays where it stands, frame by frame.',
    (tester) async {
      final backend = PullReview.backend(github: longGitHubTalk(first: 1));
      await openReviewOnPhone(tester, backend);
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);
      final comment = inSheetThread(readComment);
      await readAt(tester, comment, under: 40);
      final stood = tester.getTopLeft(comment).dy;

      backend.tellReview(PullReview.reviewOf(github: longGitHubTalk(first: 6)));
      await deliver(tester);
      final tops = await topsOf(tester, comment);

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given a chat's thread open whole on its own screen on the phone, scrolled to its agent's eighth reply, "
    'when the second reply over it grows from one paragraph to six, '
    'then the eighth stays where it stands, frame by frame.',
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [
          for (var number = 1; number <= 20; number++) reply(number, long: 1),
        ]);
      await openContextWholeOnPhone(tester, backend);
      final read = find.descendant(
        of: find.byType(ThreadWhole),
        matching: eighthReply,
      );
      await readAt(tester, read, under: 40);
      final stood = tester.getTopLeft(read).dy;

      backend.writeToThread(Threaded.context.id, [reply(2, long: 6)]);
      await deliver(tester);
      final tops = await topsOf(tester, read);

      expect(tops, allAt(stood));
    },
  );
}
