import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageMargin;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/state_panel.dart' show StatePanel;

import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/files_fixtures.dart';
import '../support/issue_threads.dart';
import '../support/large_team.dart' show tellChat;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_review_fixtures.dart';
import '../support/quiet_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/thread_news.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showKestrelFiles, socketPathRows;
import 'issue_threads_captures_test.dart' show talkOnWords;
import 'message_boxes_test.dart' show showS25;
import 'page_threads_one_view_test.dart' show two;
import 'review_github_threads_test.dart' show gitHubCard;
import 'state_questions_test.dart' show round2Alone;

// A thread open beside its chat builds nothing for the chat's news it doesn't
// draw (A547), whatever it's on: the chat itself, a page, a decision, a file,
// an issue, a review or a state. Its messages read their agent's face and
// name, and its view its agent's turn in it, and nothing else of the chat.

/// Opens the thread of [Same.words] [words] in the open page's margin.
Future<void> openInPageMargin(WidgetTester tester, String words) async {
  await openThreads(tester);
  await tester.tap(find.descendant(of: theMargin, matching: find.text(words)));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given a side thread of a chat open in the panel, '
    "when a line of its chat's agent comes, "
    'then nothing in the panel builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = Threaded.backend();
      await showThreads(tester, backend);
      await tester.tap(headOfCard(Threaded.context));
      await settle(tester);

      final work = await workAtLine(
        tester,
        find.byType(SidePanelView),
        backend,
        Threaded.chat.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    'Given a thread open in the margin of a page, its agent having answered, '
    "when a line of the page's chat's agent comes, "
    'then nothing of the page or its margin builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = pageWith(two);
      await startWithPage(tester, backend, pageWebWith(two));
      await openPageExpanded(tester);
      await openInPageMargin(tester, 'Which chats wait on you?');

      final work = await workAtLine(
        tester,
        find.byType(SidePanelView),
        backend,
        PagesPage.chat.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a decision open on its thread, your notes and its agent's replies, "
    "when a line of the decision's chat's agent comes, "
    'then nothing of the decision builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
      );
      await showDecision(tester, backend, DecisionsPage.p8.id);

      final work = await workAtLine(
        tester,
        find.byType(DecisionPane),
        backend,
        DecisionsPage.designPages.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a file open with two threads in its margin, one its agent answered, "
    'when a line of the agent they go to comes, '
    'then nothing of the margin builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = fileWith(two);
      await showKestrelFiles(tester, backend);
      await openInTree(tester, socketPathRows);
      await letPageSettle(tester);

      final work = await workAtLine(
        tester,
        filesMargin,
        backend,
        CodeWork.designPages.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given an issue open with a thread on its words, the agent on it having answered, "
    'when a line of that agent comes, '
    "then nothing of the issue's margin builds, lays out or paints but a face that moves.",
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id);
      await talkOnWords(tester, backend);

      final work = await workAtLine(
        tester,
        find.byType(PageMargin),
        backend,
        HarborAsk.releaseNotes.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    'Given a review open on a file with two threads on its lines, one its agent answered, '
    "when a line of the review's chat's agent comes, "
    'then nothing of the review builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = reviewWith(two);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      final work = await workAtLine(
        tester,
        find.byType(SidePanelView),
        backend,
        ReviewPage.chat.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a pull request's review open on a file with a thread of GitHub's whole on its lines, "
    "when a line of the review's chat's agent comes, "
    'then nothing of the review builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = PullReview.backend();
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);

      final work = await workAtLine(
        tester,
        find.byType(SidePanelView),
        backend,
        ReviewPage.chat.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a chat's state open on a block you asked about and its agent answered, "
    'when a line of that agent comes, '
    'then nothing of the state builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = round2Alone();
      await showS25(tester, backend);

      final work = await workAtLine(
        tester,
        find.byType(StatePanel),
        backend,
        QuietPage.round2.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    'Given a thread open in the margin of a page, its agent having answered, '
    "when the page's chat takes another name, "
    'then the answer stands under that name.',
    (tester) async {
      final backend = pageWith(two);
      await startWithPage(tester, backend, pageWebWith(two));
      await openPageExpanded(tester);
      await openInPageMargin(tester, 'Which chats wait on you?');

      await tellChat(
        tester,
        backend,
        PagesPage.chat.id,
        (chat) => chat.copyWith(name: 'Page threads'),
      );

      expect(
        find.descendant(
          of: theMargin,
          matching: find.textContaining('Page threads', findRichText: true),
        ),
        findsOneWidget,
      );
    },
  );
}
