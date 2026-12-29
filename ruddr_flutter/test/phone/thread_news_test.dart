import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart'
    show DecisionScreen;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/state_panel.dart' show StatePanel;

import '../shell/page_threads_one_view_test.dart'
    show openOverFile, openOverPage, openOverReview, two;
import '../shell/state_questions_test.dart' show round2Alone, showS25OnPhone;
import '../support/decision_fixtures.dart';
import '../support/issue_threads.dart';
import '../support/page_fixtures.dart';
import '../support/phone_decision.dart';
import '../support/phone_issues.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/quiet_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/thread_news.dart';
import '../support/work_fixtures.dart';
import 'thread_queue_back_test.dart' show openContextWholeOnPhone;

// A thread open on the phone builds nothing for its chat's news it doesn't
// draw, as beside its chat on the desktop (A547; shell/thread_news_test.dart):
// on its own screen, in the sheet over what it's on, or in the state open
// over the chat.

void main() {
  readsSemantics();

  testWidgets(
    'Given a side thread of a chat whole on its own screen, '
    "when a line of its chat's agent comes, "
    'then nothing of the thread builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = Threaded.backend();
      await openContextWholeOnPhone(tester, backend);

      final work = await workAtLine(
        tester,
        find.byType(ThreadWhole),
        backend,
        Threaded.chat.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a page's thread whole in the sheet over it, its agent having answered, "
    "when a line of the page's chat's agent comes, "
    'then nothing in the sheet builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = await openOverPage(
        tester,
        two,
        'Which chats wait on you?',
      );

      final work = await workAtLine(
        tester,
        anySheet,
        backend,
        PagesPage.chat.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a decision open on its own screen, your notes and its agent's replies in it, "
    "when a line of the decision's chat's agent comes, "
    'then nothing of the decision builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
      );
      await showPhoneDecision(tester, backend, DecisionsPage.p8.id);

      final work = await workAtLine(
        tester,
        find.byType(DecisionScreen),
        backend,
        DecisionsPage.designPages.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a file's thread whole in the sheet over it, its agent having answered, "
    'when a line of the agent it goes to comes, '
    'then nothing in the sheet builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = await openOverFile(
        tester,
        two,
        'Which chats wait on you?',
      );

      final work = await workAtLine(
        tester,
        anySheet,
        backend,
        CodeWork.designPages.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given an issue's thread whole in the sheet over it, a chat on the issue, "
    "when a line of that chat's agent comes, "
    'then nothing in the sheet builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = backendOn(chat: HarborAsk.releaseNotes.id);
      await openLocalDatabaseOnPhone(tester, backend);
      await noteOnPhone(tester, 'socket path is too long');
      await sendInSheet(tester, 'Which berth hits it?');

      final work = await workAtLine(
        tester,
        anySheet,
        backend,
        HarborAsk.releaseNotes.id,
        'Runs the tests',
      );

      expect(work, noWork);
    },
  );

  testWidgets(
    "Given a review's thread whole in the sheet over its code, its agent having answered, "
    "when a line of the review's chat's agent comes, "
    'then nothing in the sheet builds, lays out or paints but a face that moves.',
    (tester) async {
      final backend = await openOverReview(
        tester,
        two,
        'Which chats wait on you?',
      );

      final work = await workAtLine(
        tester,
        anySheet,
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
      await showS25OnPhone(tester, backend);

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
}
