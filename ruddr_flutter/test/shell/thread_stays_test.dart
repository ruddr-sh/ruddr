import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;

import '../support/app.dart';
import '../support/decision_read.dart' show allAt, paragraphs, readAt, topsOf;
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'icon_tips_test.dart' show openContextWhole;
import 'page_margin_test.dart' show n4Card, webWith;
import 'review_github_threads_test.dart' show inGitHubCard, openGitHubThread;
import 'thread_foot_test.dart' show n4Talk;

// What you read of a page's thread, a review's or a chat's given the whole
// panel, scrolled up from its foot, stays under your eyes as what's above it
// in the thread changes (A567).

/// Your note n4 on the page, [long] paragraphs long, and all your talk with
/// its agent after it, longer than its card holds.
AgentPageView n4TalkedView({required int long}) => AgentPageView(
  page: PagesPage.id,
  version: 1,
  file: PagesPage.file,
  thread: [
    for (final entry in PagesPage.v1TwoNotes.thread)
      if (entry.id != 'n4') entry,
    PageEntry(
      kind: PageEntryKind.note,
      at: PagesPage.n4.at,
      id: 'n4',
      note: 'n4',
      words: paragraphs('Your note', long),
      version: 1,
      path: PagesPage.n4.path,
      text: PagesPage.n4.text,
      address: PagesPage.n4.address,
    ),
    ...n4Talk,
  ],
);

/// The page's server with your two notes, n4 [long] paragraphs long, its
/// talk after it.
FakeBackend n4LongBackend({required int long}) => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: n4TalkedView(long: long),
  questions: [PagesPage.p9],
);

/// Its agent's reply read in the thread, after your note and three more
/// messages.
final readReply = n4Talk[4].words!;

/// tvaldez's thread on GitHub in the review: nine comments, the first
/// [first] paragraphs long and each after it two, longer than its card or
/// the phone's sheet holds. The second is yours, which the rest answer, so
/// that each stands whole.
ReviewGitHub longGitHubTalk({required int first}) => PullReview.githubOf(
  login: 'you-there',
  threads: [
    ReviewGitHubThread(
      id: PullReview.thread.id,
      path: PullReview.thread.path,
      line: PullReview.thread.line,
      startLine: PullReview.thread.startLine,
      side: PullReview.thread.side,
      commit: PullReview.thread.commit,
      comments: [
        for (var number = 1; number <= 9; number++)
          ReviewGitHubComment(
            id: PullReview.thread.id + number - 1,
            who: number == 2 ? 'you-there' : 'tvaldez',
            at: DateTime.utc(2026, 11, 22, 16, number),
            body: paragraphs('Comment $number', number == 1 ? first : 2),
          ),
      ],
    ),
  ],
);

/// The first words of the comment read in that thread.
final readComment = find.textContaining('Comment 4, 1:', findRichText: true);

/// Design pages' agent's reply [number] in its thread A context with no
/// window, [long] paragraphs long.
AgentMessage reply(int number, {required int long}) => AgentMessage(
  id: 'reply-$number',
  at: Threaded.at(15, 24).add(Duration(seconds: number)),
  text: paragraphs('Reply $number', long),
);

/// The first words of its eighth.
final eighthReply = find.textContaining('Reply 8, 1:', findRichText: true);

void main() {
  readsSemantics();

  testWidgets(
    "Given v1 given the window, n4's thread whole in its card and scrolled to a reply under your note, "
    'when your note over it grows from one paragraph to six, edited on your other device, '
    'then the reply stays where it stands, frame by frame.',
    (tester) async {
      final backend = n4LongBackend(long: 1);
      await startWithPage(tester, backend, webWith());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      final reply = find.descendant(
        of: n4Card,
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
    "Given a pull request's review given the window, tvaldez's thread on GitHub whole in its card and scrolled to its fourth comment, "
    'when its first comment grows from one paragraph to six, edited on GitHub, '
    'then the fourth stays where it stands, frame by frame.',
    (tester) async {
      final backend = PullReview.backend(github: longGitHubTalk(first: 1));
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);
      final comment = inGitHubCard(readComment);
      await readAt(tester, comment, under: 40);
      final stood = tester.getTopLeft(comment).dy;

      backend.tellReview(PullReview.reviewOf(github: longGitHubTalk(first: 6)));
      await deliver(tester);
      final tops = await topsOf(tester, comment);

      expect(tops, allAt(stood));
    },
  );

  testWidgets(
    "Given a chat's thread given the whole panel, scrolled to its agent's eighth reply, "
    'when the second reply over it grows from one paragraph to six, '
    'then the eighth stays where it stands, frame by frame.',
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [
          for (var number = 1; number <= 20; number++) reply(number, long: 1),
        ]);
      await startThreaded(tester, backend);
      await openContextWhole(tester);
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

  testWidgets(
    "Given a chat's thread whole in the panel it's given, the last of its four replies come as you read, the pointer at rest on the third, "
    'when the first reply grows from one paragraph to twelve, longer than the panel holds, '
    'then the third stays under the pointer, frame by frame.',
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [
          for (var number = 1; number <= 3; number++) reply(number, long: 1),
        ]);
      await startThreaded(tester, backend);
      await openContextWhole(tester);
      backend.writeToThread(Threaded.context.id, [reply(4, long: 1)]);
      await deliver(tester);
      await settle(tester);
      final read = find.descendant(
        of: find.byType(ThreadWhole),
        matching: find.textContaining('Reply 3, 1:', findRichText: true),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(read));
      await settle(tester);
      final stood = tester.getTopLeft(read).dy;

      backend.writeToThread(Threaded.context.id, [reply(1, long: 12)]);
      await deliver(tester);
      final tops = await topsOf(tester, read);

      expect(tops, allAt(stood));
    },
  );
}
