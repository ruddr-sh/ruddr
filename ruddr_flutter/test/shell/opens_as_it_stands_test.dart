import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'decision_card_test.dart' show cardWords;
import 'from_agents_test.dart' show tapLine;
import 'opens_from_memory_test.dart' show switchThrough;
import 'thread_leave_test.dart' show threadScroll;

// A131 (chat/p10 A, the owner, 2026-11-21: "elements still mutate after
// they loaded"): a chat opens as its model stands, every frame from the
// first as it stands a second later, and nothing is read for it.

/// Starts the window as a desktop drawing on [backend], on Search, every
/// chat's model in.
Future<void> startOnSearch(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// The line of your note or answer [line] as a line of its run in the open
/// chat's thread, never a card of its own (A139).
Finder answerLineOf(DecisionLine line) => find.descendant(
  of: find.byType(InfoRun),
  matching: find.byWidgetPredicate(
    (widget) => widget is DecisionLineView && widget.line.id == line.id,
  ),
);

/// Holds the server's read of [chat]'s model until the test completes
/// what it gives back, or ends; made in the test's own zone, where its
/// frames run.
Completer<void> holdModelRead(FakeBackend backend, ChatId chat) {
  final read = Completer<void>();
  addTearDown(() => read.isCompleted ? null : read.complete());
  backend.modelReadsWait[chat] = read.future;
  return read;
}

/// What [chat]'s composer holds, the one its draft is kept by.
String writtenIn(WidgetTester tester, ChatId chat) {
  final kept = chat as Object;
  return tester
      .widget<EditableText>(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => widget is Composer && widget.draft == kept,
          ),
          matching: find.byType(EditableText),
        ),
      )
      .controller
      .text;
}

/// Design pages with [thread] once P8 settled on your answer of A, its row
/// naming A as chosen.
FakeBackend settledP8(List<ThreadItem> thread) => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(
    DecisionsPage.p8.copyWith(
      state: DecisionState.settled,
      chosen: const [TitledOption('A', 'Docked, with Expand')],
    ),
  ),
  views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
  threads: {DecisionsPage.designPages.id: thread},
);

void main() {
  testWidgets(
    "Given Design pages' thread with P8's card, P8 waiting at v2, its agent's reply to your note in its thread, and the window on Search, "
    'when Design pages opens from its row, '
    "then every frame from the first draws P8's card whole: its kind, topic and time, its question and its options with their captures, over Waits on you · Design pages replied and Open decision.",
    (tester) async {
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      );
      await startOnSearch(tester, backend);

      final frames = await switchThrough(tester, [
        DecisionsPage.designPages.id,
      ], (_) => cardWords(tester));

      expect(
        frames,
        everyElement([
          'DECISION',
          'topic: Shell · P8',
          '14:31',
          "Where does the live app's window go?",
          'A',
          'Docked, with Expand',
          '8 captures',
          'B',
          'Always its own window',
          '8 captures',
          'Waits on you · Design pages replied',
          'Open decision',
        ]),
      );
    },
  );

  group(
    "Given Design pages' thread once P8 settled on your answer of A, its row naming A as chosen, and the window on Search,",
    () {
      late FakeBackend backend;

      setUp(() => backend = settledP8(DecisionsPage.designPagesSettledThread));

      testWidgets(
        'when Design pages opens from its row, '
        "then every frame from the first draws P8's card as its question and Settled · A · Docked, with Expand.",
        (tester) async {
          await startOnSearch(tester, backend);

          final frames = await switchThrough(tester, [
            DecisionsPage.designPages.id,
          ], (_) => cardWords(tester));

          expect(
            frames,
            everyElement([
              "Where does the live app's window go?",
              'Settled · A · Docked, with Expand',
            ]),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' thread once P8 settled on your answer of A, your answer's line its last, its row naming A as chosen, and the window on Search, "
    'when Design pages opens from its row, '
    "then every frame from the first draws the run under P8's card resting on your answer's line: You answered Shell P8, with A's title.",
    (tester) async {
      final backend = settledP8([
        ...DecisionsPage.designPagesThread,
        DecisionsPage.p8AnswerLine,
      ]);
      await startOnSearch(tester, backend);

      final frames = await switchThrough(tester, [
        DecisionsPage.designPages.id,
      ], (_) => wordsIn(tester, answerLineOf(DecisionsPage.p8AnswerLine)));

      expect(
        frames,
        everyElement(['You answered Shell P8', 'A · Docked, with Expand']),
      );
    },
  );

  testWidgets(
    'Given "Keep these notes." written in Search and saved, and Retry fix open since, '
    'when Search opens from its row, '
    'then every frame from the first holds "Keep these notes." in its box.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await startOnSearch(tester, backend);
      await writeInComposer(tester, 'Keep these notes.');
      await tester.pump(draftPause);
      await deliver(tester);
      await showChat(tester, ChatState.retryFix.id);
      await settle(tester);

      final frames = await switchThrough(tester, [
        ChatState.search.id,
      ], (_) => writtenIn(tester, ChatState.search.id));

      expect(frames, everyElement('Keep these notes.'));
    },
  );

  group(
    "Given design page 17's chats, Retry backoff archived 10 minutes ago, the server holding its model's read, and the window on Search,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      testWidgets(
        'when Retry backoff opens, '
        'then its first frame draws Reopen at its foot, and none of its thread.',
        (tester) async {
          holdModelRead(backend, AgentsPage.retryBackoff.id);
          await showAgentsPage(tester, backend, chat: ChatState.search.id);

          openChat(tester, AgentsPage.retryBackoff.id);
          await tester.pump();

          expect(
            (
              reopen: find
                  .descendant(of: archivedBar, matching: find.text('Reopen'))
                  .evaluate()
                  .length,
              reply: find
                  .descendant(
                    of: find.byType(ThreadView),
                    matching: find.text(
                      'Nothing else is open here.',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (reopen: 1, reply: 0),
          );
        },
      );

      testWidgets('when Retry backoff opens and its model comes, '
          'then its thread draws its last reply.', (tester) async {
        final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
        await showAgentsPage(tester, backend, chat: ChatState.search.id);

        openChat(tester, AgentsPage.retryBackoff.id);
        await tester.pump();
        read.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          find.descendant(
            of: find.byType(ThreadView),
            matching: find.text(
              'Nothing else is open here.',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Retry backoff opens and its model comes, '
          'then the server is asked for its model once.', (tester) async {
        final read = holdModelRead(backend, AgentsPage.retryBackoff.id);
        await showAgentsPage(tester, backend, chat: ChatState.search.id);

        openChat(tester, AgentsPage.retryBackoff.id);
        await tester.pump();
        read.complete();
        await deliver(tester);
        await settle(tester);

        expect(backend.modelsRead, [AgentsPage.retryBackoff.id]);
      });
    },
  );

  testWidgets(
    "Given Design pages' turn of yours after P8's card, which lies on the page before it, P8 waiting at v2, its agent's reply to your note in its thread, "
    'when you scroll up to its top, '
    "then P8's card, as that page holds it, reads whole: its kind, topic and time, its question and its options with their captures, over Waits on you · Design pages replied and Open decision.",
    (tester) async {
      final backend = FakeBackend(
        chats: DecisionsPage.chats,
        projects: Projects.all,
        threads: {
          DecisionsPage.designPages.id: [
            ...DecisionsPage.designPagesCardThread,
            YourMessage(
              id: 'presets-ask',
              at: DateTime(2026, 11, 6, 14, 35),
              text: 'Now both presets, please.',
            ),
            AgentMessage(
              id: 'presets-done',
              at: DateTime(2026, 11, 6, 14, 36),
              text: "Both presets are in P8's captures.",
            ),
          ],
        },
        decisions: DecisionsPage.decisions,
        decisionViews: {
          ...DecisionsPage.views,
          DecisionsPage.p8.id: DecisionsPage.p8Thread,
        },
        captures: DecisionsPage.capturesOf(
          DecisionsPage.p8.id,
          DecisionsPage.p8View,
        ),
        pageSize: 2,
      );
      await startOnSearch(tester, backend);
      await showChat(tester, DecisionsPage.designPages.id);
      await settle(tester);

      final position = threadScroll(tester);
      position.jumpTo(position.maxScrollExtent);
      await settle(tester);

      expect(cardWords(tester), [
        'DECISION',
        'topic: Shell · P8',
        '14:31',
        "Where does the live app's window go?",
        'A',
        'Docked, with Expand',
        '8 captures',
        'B',
        'Always its own window',
        '8 captures',
        'Waits on you · Design pages replied',
        'Open decision',
      ]);
    },
  );

  testWidgets(
    "Given Search's thread with the reviewer's report, which its model holds cut to its first line, the server holding it whole, "
    'when you open its run and then the report, '
    'then the report reads whole, both its lines.',
    (tester) async {
      final cut = FromAgent(
        id: ChatState.reviewerReport.id,
        at: ChatState.reviewerReport.at,
        text: 'B: recent searches sit under the thumb.',
        terminal: ChatState.reviewerReport.terminal,
        name: ChatState.reviewerReport.name,
        wholeAt: 'search-6-report-whole',
      );
      final backend =
          FakeBackend(
              chats: ChatState.atRest,
              threads: {
                ChatState.search.id: [
                  for (final item in ChatState.searchThreadWithReports)
                    item.id == cut.id ? cut : item,
                ],
              },
            )
            ..wholeItems[(ChatState.search.id, 'search-6-report-whole')] =
                ChatState.reviewerReport;
      await startOnSearch(tester, backend);

      await tapLine(tester, 'From reviewer');
      await tapLine(tester, 'From reviewer');
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.textContaining(
            'On a phone, A takes two taps to search and B one.',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
