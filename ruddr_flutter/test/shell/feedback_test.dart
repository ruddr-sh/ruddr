import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/feedback.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/feedback.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/links.dart' show OpenedLinks;
import '../support/motion.dart';
import '../support/sign_in.dart';
import '../support/system.dart' show setReducedMotion;
import 'opens_where_left_test.dart' show inThreadOf, scrollUpTo;
import 'sign_in_test.dart' show halfPastTwo;
import 'warm_chat_test.dart' show threadInSight;

// Send feedback on the desktop (A403; feedback.md, *Where it starts* and
// *An agent's answer*; stores/p1 A; design page 77 v4, *answer-form*,
// *answer-cut*, *answer-sent*, *send-menu* and *send-out*): Send feedback
// in the R's menu, in Keys' group, in each of its faces, opens one form on
// the app's own sheet over the window. It quotes the last answer you had on
// screen, with its agent, its model and its time, yours to cut; what it
// shows is all that goes, with no account, and a toast says nobody can
// write back. Past the day's 10, or out of reach, it stays with your words
// and says which.

/// Send feedback's form, while it shows.
final answerSheet = find.byType(AnswerSheet);

/// What [finder] finds on Send feedback's form.
Finder inAnswerSheet(Finder finder) =>
    find.descendant(of: answerSheet, matching: finder);

/// The words of the form's fields: the quote's, and "What's wrong with
/// it?"'s.
({String quote, String words}) formFields(WidgetTester tester) {
  String words(Finder field) =>
      tester.widget<EditableText>(field).controller.text;
  return (quote: words(quoteField), words: words(wordsField));
}

/// The quote's field, and "What's wrong with it?"'s.
Finder get quoteField => inAnswerSheet(find.byType(EditableText)).first;
Finder get wordsField => inAnswerSheet(find.byType(EditableText)).last;

/// Send it, at the form's foot.
Finder get sendIt => inAnswerSheet(
  find.ancestor(of: find.text('Send it'), matching: find.byType(Button)),
);

/// Whether Send it is faded, taking no click.
bool sendItFaded(WidgetTester tester) =>
    tester.widget<Button>(sendIt).onPressed == null;

/// Clicks the R, then Send feedback in its menu, and lets the form come to
/// rest.
Future<void> openSendFeedback(WidgetTester tester) async {
  await clickAndSettle(tester, theR);
  await clickAndSettle(tester, inAccountMenu(find.text(AnswerSheet.title)));
}

/// Starts the window on [backend] in a desktop drawing's size, and opens
/// [chat] at its foot.
Future<void> openChatOn(
  WidgetTester tester,
  FakeBackend backend,
  Chat chat,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await showChat(tester, chat.id);
  await settle(tester);
}

/// Search, its agent on Opus 5.5.
final searchOnOpus = ChatState.search.copyWith(
  runsOn: const RunsOn('Opus 5.5', 'high', id: 'claude-opus-5-5'),
);

/// The answer Search's agent gave in the morning.
const morningAnswer =
    'The results list is in. The filters and the empty state are next.';

/// Search's thread with the morning's answer, then a message of yours
/// taller than the window, then the reply that ends it: scrolled up to the
/// morning's answer, the reply is out of sight under your message.
final tallBetween = <ThreadItem>[
  YourMessage(
    id: 'morning-ask',
    at: DateTime(2026, 11, 6, 9, 0),
    text: 'Where does Search stand?',
  ),
  AgentMessage(
    id: 'morning-answer',
    at: DateTime(2026, 11, 6, 9, 4),
    messageId: 'morning',
    text: morningAnswer,
  ),
  YourMessage(
    id: 'tall-ask',
    at: DateTime(2026, 11, 6, 14, 10),
    text: [
      for (var line = 1; line <= 60; line++) 'Line $line of what I asked.',
    ].join('\n'),
  ),
  AgentMessage(
    id: 'reply',
    at: DateTime(2026, 11, 6, 14, 29),
    messageId: 'reply',
    text: ChatState.searchReply,
  ),
];

void main() {
  group(
    "Given Search open at its foot, its agent on Opus 5.5, its reply the thread's last,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      testWidgets(
        "when Send feedback is clicked in the R's menu, "
        "then the form quotes Search's reply, under \"Claude · Opus 5.5 · 14:29\", and What's wrong with it? is empty (feedback.md#6, #7).",
        (tester) async {
          await openChatOn(tester, backend, searchOnOpus);

          await openSendFeedback(tester);

          expect(
            (
              fields: formFields(tester),
              head: inAnswerSheet(
                find.text('Claude · Opus 5.5 · 14:29'),
              ).evaluate().length,
            ),
            (fields: (quote: ChatState.searchReply, words: ''), head: 1),
          );
        },
      );

      testWidgets("when Send feedback is clicked in the R's menu, "
          "then the R's menu is gone, and Send it is lit.", (tester) async {
        await openChatOn(tester, backend, searchOnOpus);

        await openSendFeedback(tester);

        expect(
          (menu: accountMenu.evaluate().length, faded: sendItFaded(tester)),
          (menu: 0, faded: false),
        );
      });

      testWidgets(
        "when Send feedback is clicked in the R's menu, the server's build in Ruddr 0.319.2, "
        "then the form's foot reads \"To Ruddr's makers, privately, with no account. Ruddr 0.319.2 goes with it.\" (feedback.md#11).",
        (tester) async {
          backend.serverRuns = ServerChanges(
            build: 'b0319',
            changes: [
              Change(
                file: '20261220-A390.md',
                kind: ChangeKind.added,
                text: 'The demo',
                version: '0.319.2',
              ),
            ],
          );
          await openChatOn(tester, backend, searchOnOpus);

          await openSendFeedback(tester);

          expect(
            inAnswerSheet(
              find.text(
                "To Ruddr's makers, privately, with no account. "
                'Ruddr 0.319.2 goes with it.',
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Search open at its foot, the morning's answer above a message of yours taller than the window, then its reply,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: tallBetween},
        ),
      );

      testWidgets(
        "when the thread is scrolled up to the morning's answer, and Send feedback clicked in the R's menu, "
        "then the form quotes the morning's answer, under \"Claude · Opus 5.5 · 09:04\" (feedback.md#6).",
        (tester) async {
          await openChatOn(tester, backend, searchOnOpus);

          await scrollUpTo(tester, searchOnOpus, morningAnswer);
          await openSendFeedback(tester);

          expect(
            (
              quote: formFields(tester).quote,
              head: inAnswerSheet(
                find.textContaining('Claude · Opus 5.5 · '),
              ).evaluate().length,
            ),
            (quote: morningAnswer, head: 1),
          );
        },
      );

      testWidgets(
        "when the thread is scrolled up to the morning's answer, then back down to its reply, and Send feedback clicked in the R's menu, "
        'then the form quotes the reply, the lowest answer in view.',
        (tester) async {
          await openChatOn(tester, backend, searchOnOpus);

          await scrollUpTo(tester, searchOnOpus, morningAnswer);
          await tester.dragUntilVisible(
            inThreadOf(searchOnOpus, ChatState.searchReply),
            threadInSight(searchOnOpus.id),
            const Offset(0, -200),
          );
          await settle(tester);
          await openSendFeedback(tester);

          expect(formFields(tester).quote, ChatState.searchReply);
        },
      );
    },
  );

  testWidgets(
    "Given Search open at its foot, its reply over the agent's calls that came after it, "
    "when Send feedback is clicked in the R's menu, "
    'then the form quotes the reply above the calls.',
    (tester) async {
      final backend = FakeBackend(
        chats: [searchOnOpus],
        threads: {
          ChatState.search.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 10),
              text: 'Run the tests, then tell me.',
            ),
            AgentMessage(
              id: 'reply',
              at: DateTime(2026, 11, 6, 14, 11),
              messageId: 'reply',
              text: 'On it: the suite runs now.',
            ),
            ToolCall(
              id: 'tests',
              at: DateTime(2026, 11, 6, 14, 12),
              name: 'Bash',
              summary: 'Run the tests',
            ),
            ToolCall(
              id: 'lint',
              at: DateTime(2026, 11, 6, 14, 13),
              name: 'Bash',
              summary: 'Run the linter',
            ),
          ],
        },
      );
      await openChatOn(tester, backend, searchOnOpus);

      await openSendFeedback(tester);

      expect(formFields(tester).quote, 'On it: the suite runs now.');
    },
  );

  testWidgets(
    'Given Search open at its foot, a message of yours under its reply, '
    "when Send feedback is clicked in the R's menu, "
    'then the form quotes the reply above your message.',
    (tester) async {
      final backend = FakeBackend(
        chats: [searchOnOpus],
        threads: {
          ChatState.search.id: [
            ...ChatState.searchThread,
            YourMessage(
              id: 'after',
              at: DateTime(2026, 11, 6, 14, 30),
              text: 'B, then.',
            ),
          ],
        },
      );
      await openChatOn(tester, backend, searchOnOpus);

      await openSendFeedback(tester);

      expect(formFields(tester).quote, ChatState.searchReply);
    },
  );

  testWidgets(
    "Given Search's reply read at its foot, then Retry fix opened, its own reply at its foot, "
    "when Send feedback is clicked in the R's menu, "
    "then the form quotes Retry fix's reply.",
    (tester) async {
      final backend = FakeBackend(
        chats: [searchOnOpus, ChatState.retryFix],
        threads: {
          ChatState.search.id: ChatState.searchThread,
          ChatState.retryFix.id: [
            YourMessage(
              id: 'retry-ask',
              at: DateTime(2026, 11, 6, 14, 20),
              text: 'Why does the sync retry twice?',
            ),
            AgentMessage(
              id: 'retry-reply',
              at: DateTime(2026, 11, 6, 14, 24),
              messageId: 'retry-reply',
              text: 'The backoff counts its first try as a retry.',
            ),
          ],
        },
      );
      await openChatOn(tester, backend, searchOnOpus);

      await showChat(tester, ChatState.retryFix.id);
      await settle(tester);
      await openSendFeedback(tester);

      expect(
        formFields(tester).quote,
        'The backoff counts its first try as a retry.',
      );
    },
  );

  testWidgets(
    "Given Search's reply read at its foot, then Retry fix's at its own, "
    "when Search is opened again, and Send feedback clicked in the R's menu, "
    "then the form quotes Search's reply (A741).",
    (tester) async {
      final backend = FakeBackend(
        chats: [searchOnOpus, ChatState.retryFix],
        threads: {
          ChatState.search.id: ChatState.searchThread,
          ChatState.retryFix.id: [
            AgentMessage(
              id: 'retry-reply',
              at: DateTime(2026, 11, 6, 14, 24),
              messageId: 'retry-reply',
              text: 'The backoff counts its first try as a retry.',
            ),
          ],
        },
      );
      await openChatOn(tester, backend, searchOnOpus);
      await showChat(tester, ChatState.retryFix.id);
      await settle(tester);

      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await openSendFeedback(tester);

      expect(formFields(tester).quote, ChatState.searchReply);
    },
  );

  testWidgets(
    'Given the window open on Search\'s chats with no chat opened since Ruddr started, '
    "when Send feedback is clicked in the R's menu, "
    'then the quote\'s place says "Open the chat it\'s in first", and Send it is faded (feedback.md#8).',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        frame: FakeFrame(),
      );
      await settle(tester);

      await openSendFeedback(tester);

      expect(
        (
          says: inAnswerSheet(
            find.text("Open the chat it's in first"),
          ).evaluate().length,
          faded: sendItFaded(tester),
        ),
        (says: 1, faded: true),
      );
    },
  );

  group(
    "Given Search open at its foot, its agent picked onto Sonnet after its reply on Opus, each pick's line naming its tab alone, as the server writes it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            ChatState.search.copyWith(
              runsOn: const RunsOn(
                'Sonnet 5.6',
                'high',
                id: 'claude-sonnet-5-6',
              ),
            ),
          ],
          threads: {
            ChatState.search.id: [
              RunsOnChange(
                id: 'on-opus',
                at: DateTime(2026, 11, 6, 14, 0),
                runsOn: const RunsOn('Opus', 'high'),
              ),
              ...ChatState.searchThread,
              RunsOnChange(
                id: 'on-sonnet',
                at: DateTime(2026, 11, 6, 14, 30),
                runsOn: const RunsOn('Sonnet', 'high'),
              ),
            ],
          },
        ),
      );

      testWidgets(
        "when Send feedback is clicked in the R's menu, "
        'then the quote\'s head reads "Claude · 14:29", with no model (the coordinator on A403, 4).',
        (tester) async {
          await openChatOn(tester, backend, ChatState.search);

          await openSendFeedback(tester);

          expect(inAnswerSheet(find.text('Claude · 14:29')), findsOneWidget);
        },
      );

      testWidgets(
        "when Send feedback is clicked in the R's menu, and Send it clicked, "
        'then the report goes with no model (the coordinator on A403, 4).',
        (tester) async {
          await openChatOn(tester, backend, ChatState.search);

          await openSendFeedback(tester);
          await clickAndSettle(tester, sendIt);

          expect(backend.answersReported.single.model, isNull);
        },
      );
    },
  );

  testWidgets(
    "Given Search open at its foot, its agent on Opus's tab, claude-opus-5-5, picked onto Opus before its reply and again after it, each pick's line naming its tab alone, as the server writes it, "
    "when Send feedback is clicked in the R's menu, and Send it clicked, "
    "then the report goes with no model, as Opus's tab may name another version since (L428; the coordinator on A403, 4).",
    (tester) async {
      final onOpusTab = ChatState.search.copyWith(
        runsOn: const RunsOn('Opus', 'high', id: 'claude-opus-5-5'),
      );
      final backend = FakeBackend(
        chats: [onOpusTab],
        threads: {
          ChatState.search.id: [
            RunsOnChange(
              id: 'on-opus',
              at: DateTime(2026, 11, 6, 14, 0),
              runsOn: const RunsOn('Opus', 'high'),
            ),
            ...ChatState.searchThread,
            RunsOnChange(
              id: 'on-opus-again',
              at: DateTime(2026, 11, 6, 14, 30),
              runsOn: const RunsOn('Opus', 'high'),
            ),
          ],
        },
      );
      await openChatOn(tester, backend, onOpusTab);

      await openSendFeedback(tester);
      await clickAndSettle(tester, sendIt);

      expect(backend.answersReported.single.model, isNull);
    },
  );

  group("Given Ruddr signed in, Search open at its foot,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: [searchOnOpus],
        threads: {ChatState.search.id: ChatState.searchThread},
        account: const SignedIn(email: 'you@example.com'),
      ),
    );

    testWidgets("when Send feedback is clicked in the R's menu, "
        "then the form opens on Search's reply (feedback.md#1).", (
      tester,
    ) async {
      await openChatOn(tester, backend, searchOnOpus);

      await openSendFeedback(tester);

      expect(formFields(tester).quote, ChatState.searchReply);
    });
  });

  group("Given Ruddr signed out, Search open at its foot,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: [searchOnOpus],
        threads: {ChatState.search.id: ChatState.searchThread},
        account: const SignedOut(),
      ),
    );

    testWidgets("when Send feedback is clicked in the R's menu, "
        "then the form opens on Search's reply (feedback.md#1).", (
      tester,
    ) async {
      await openChatOn(tester, backend, searchOnOpus);

      await openSendFeedback(tester);

      expect(formFields(tester).quote, ChatState.searchReply);
    });
  });

  group(
    "Given Ruddr signed out at 14:30, Search open at its foot, and Sign in clicked in the R's menu,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
          account: const SignedOut(),
          clock: halfPastTwo(),
        ),
      );

      /// Opens Search on [backend], clicks the R, then Sign in, and lets the
      /// menu turn to its wait.
      Future<void> signInClicked(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          clock: halfPastTwo(),
          overrides: [OpenedLinks().override],
        );
        await showChat(tester, searchOnOpus.id);
        await settle(tester);
        await clickAndSettle(tester, theR);
        await tester.tap(inAccountMenu(find.text('Sign in')));
        await tester.pump();
        await tester.pump(motionLimit);
      }

      testWidgets('when Send feedback is clicked in the menu as it waits, '
          "then the form opens on Search's reply (feedback.md#1).", (
        tester,
      ) async {
        await signInClicked(tester);

        await tester.tap(inAccountMenu(find.text(AnswerSheet.title)));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(formFields(tester).quote, ChatState.searchReply);
      });

      testWidgets(
        'when its link runs out unfinished, and Send feedback is clicked in the menu, '
        "then the form opens on Search's reply (feedback.md#1).",
        (tester) async {
          await signInClicked(tester);

          await tester.pump(const Duration(minutes: 15));
          backend.account = const SignedOut();
          await settle(tester);
          await tester.tap(inAccountMenu(find.text(AnswerSheet.title)));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(formFields(tester).quote, ChatState.searchReply);
        },
      );
    },
  );

  group(
    "Given Send feedback open on Search's reply, \"Codex was never asked.\" written in What's wrong with it?,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      /// Opens Search, then Send feedback on its reply, and writes in What's
      /// wrong with it?.
      Future<void> writtenIn(WidgetTester tester) async {
        await openChatOn(tester, backend, searchOnOpus);
        await openSendFeedback(tester);
        await tester.enterText(wordsField, 'Codex was never asked.');
        await tester.pump();
      }

      testWidgets(
        'when Send it is clicked, '
        'then the server gets the reply, your words, Claude and Opus 5.5, and nothing else (feedback.md#27, #39).',
        (tester) async {
          await writtenIn(tester);

          await clickAndSettle(tester, sendIt);

          expect(backend.answersReported, [
            const AnswerReport(
              quote: ChatState.searchReply,
              words: 'Codex was never asked.',
              agent: AgentKind.claude,
              model: 'claude-opus-5-5',
            ),
          ]);
        },
      );

      testWidgets(
        'when the quote is cut to "Codex\'s second opinion prefers B for one-handed use", and Send it clicked, '
        'then the server gets the quote as cut (feedback.md#9, #27).',
        (tester) async {
          await writtenIn(tester);

          await tester.enterText(
            quoteField,
            "Codex's second opinion prefers B for one-handed use",
          );
          await tester.pump();
          await clickAndSettle(tester, sendIt);

          expect(
            backend.answersReported.single.quote,
            "Codex's second opinion prefers B for one-handed use",
          );
        },
      );

      testWidgets('when the quote is cut to nothing, '
          'then Send it is faded.', (tester) async {
        await writtenIn(tester);

        await tester.enterText(quoteField, '');
        await tester.pump();

        expect(sendItFaded(tester), isTrue);
      });

      testWidgets(
        'when Send it is clicked, and the server says it went, '
        'then the form is gone, and the toast says "Sent to Ruddr\'s makers", "It went with no account, so no reply comes back." (feedback.md#28).',
        (tester) async {
          await writtenIn(tester);

          await clickAndSettle(tester, sendIt);

          expect(
            (
              form: answerSheet.evaluate().length,
              head: find.text("Sent to Ruddr's makers").evaluate().length,
              line: find
                  .text('It went with no account, so no reply comes back.')
                  .evaluate()
                  .length,
            ),
            (form: 0, head: 1, line: 1),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, and the server says ruddr.sh took 10 from this address today, '
        'then the form stays with your words, saying "That\'s 10 today. Send it tomorrow." (feedback.md#31).',
        (tester) async {
          backend.answerOutcomes.add(AnswerReported.tooMany);
          await writtenIn(tester);

          await clickAndSettle(tester, sendIt);

          expect(
            (
              fields: formFields(tester),
              says: inAnswerSheet(
                find.text("That's 10 today. Send it tomorrow."),
              ).evaluate().length,
            ),
            (
              fields: (
                quote: ChatState.searchReply,
                words: 'Codex was never asked.',
              ),
              says: 1,
            ),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, and the server says ruddr.sh is out of reach, '
        'then the form stays with your words, saying "Can\'t reach ruddr.sh. Send it tries again." (feedback.md#30; the coordinator on A403, 3).',
        (tester) async {
          backend.answerOutcomes.add(AnswerReported.unreachable);
          await writtenIn(tester);

          await clickAndSettle(tester, sendIt);

          expect(
            (
              fields: formFields(tester),
              says: inAnswerSheet(
                find.text("Can't reach ruddr.sh. Send it tries again."),
              ).evaluate().length,
            ),
            (
              fields: (
                quote: ChatState.searchReply,
                words: 'Codex was never asked.',
              ),
              says: 1,
            ),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, and your server can\'t be reached, '
        'then the form stays with your words, saying "Can\'t reach your server. Send it tries again." (the coordinator on A403, 3).',
        (tester) async {
          backend.answerFailure = Exception('no connection');
          await writtenIn(tester);

          await clickAndSettle(tester, sendIt);

          expect(
            (
              fields: formFields(tester),
              says: inAnswerSheet(
                find.text("Can't reach your server. Send it tries again."),
              ).evaluate().length,
            ),
            (
              fields: (
                quote: ChatState.searchReply,
                words: 'Codex was never asked.',
              ),
              says: 1,
            ),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, and the server refuses it in its words, '
        'then the form stays, saying its words.',
        (tester) async {
          backend.answerFailure = const Refused(
            "that's more than a report takes",
          );
          await writtenIn(tester);

          await clickAndSettle(tester, sendIt);

          expect(
            inAnswerSheet(find.text("that's more than a report takes")),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Send it is clicked with ruddr.sh out of reach, then clicked again once it can be reached, '
        'then the report goes, and the toast says it went (feedback.md#30).',
        (tester) async {
          backend.answerOutcomes.addAll([
            AnswerReported.unreachable,
            AnswerReported.sent,
          ]);
          await writtenIn(tester);

          await clickAndSettle(tester, sendIt);
          await clickAndSettle(tester, sendIt);

          expect(
            (
              reported: backend.answersReported.length,
              toast: find.text("Sent to Ruddr's makers").evaluate().length,
            ),
            (reported: 2, toast: 1),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, the server holding it, and the form closed with Cancel before the server answers, '
        'then once it answers, the report has gone, and the toast says so (feedback.md#42).',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.answerWaits.add(held.future);
          await writtenIn(tester);

          await tester.tap(sendIt);
          await tester.pump();
          await clickAndSettle(tester, inAnswerSheet(find.text('Cancel')));
          held.complete();
          await settle(tester);

          expect(
            (
              reported: backend.answersReported.length,
              toast: find.text(answerSentHead).evaluate().length,
            ),
            (reported: 1, toast: 1),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, the server holding it, and the form closed with Escape before the server answers, '
        'then once it answers, the report has gone, and the toast says so (feedback.md#42).',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.answerWaits.add(held.future);
          await writtenIn(tester);

          await tester.tap(sendIt);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);
          held.complete();
          await settle(tester);

          expect(
            (
              reported: backend.answersReported.length,
              toast: find.text(answerSentHead).evaluate().length,
            ),
            (reported: 1, toast: 1),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, and the server holds it a while, '
        'then Send it reads "Sending…", faded (the coordinator on A403, 2).',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.answerWaits.add(held.future);
          await writtenIn(tester);

          await tester.tap(sendIt);
          await tester.pump();
          await tester.pump(onItsWayAfter);
          final sending = inAnswerSheet(
            find.ancestor(
              of: find.text('Sending…'),
              matching: find.byType(Button),
            ),
          );
          final faded = tester.widget<Button>(sending).onPressed == null;

          expect(faded, isTrue);
        },
      );
    },
  );

  testWidgets(
    'Given Search open at its foot, its reply 20,000 characters long, '
    "when Send feedback is clicked in the R's menu, and Send it clicked, "
    'then the quote, and what goes, are its first 16,000 characters.',
    (tester) async {
      final long = 'word ' * 4000;
      final backend = FakeBackend(
        chats: [searchOnOpus],
        threads: {
          ChatState.search.id: [
            ...ChatState.searchThread.take(6),
            AgentMessage(
              id: 'long',
              at: DateTime(2026, 11, 6, 14, 29),
              messageId: 'long',
              text: long,
            ),
          ],
        },
      );
      await openChatOn(tester, backend, searchOnOpus);

      await openSendFeedback(tester);
      final quote = formFields(tester).quote;
      await clickAndSettle(tester, sendIt);

      expect(
        (quote: quote, sent: backend.answersReported.single.quote),
        (quote: long.substring(0, 16000), sent: long.substring(0, 16000)),
      );
    },
  );

  group('Given Search open at its foot,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: [searchOnOpus],
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
    );

    testWidgets(
      "when Send feedback is clicked in the R's menu, "
      'then from its first frame the form stands at its full size, above where it rests.',
      (tester) async {
        await openChatOn(tester, backend, searchOnOpus);
        await clickAndSettle(tester, theR);

        await tester.tap(inAccountMenu(find.text(AnswerSheet.title)));
        await tester.pump();
        await tester.pump();
        final first = tester.getRect(answerSheet);
        await settle(tester);
        final rest = tester.getRect(answerSheet);

        expect(
          (size: first.size, above: first.top < rest.top),
          (size: rest.size, above: true),
        );
      },
    );

    testWidgets(
      "when Send feedback is clicked in the R's menu, "
      "then the form comes down a step at each frame, and rests within motion.md's limit.",
      (tester) async {
        await openChatOn(tester, backend, searchOnOpus);
        await clickAndSettle(tester, theR);

        await tester.tap(inAccountMenu(find.text(AnswerSheet.title)));
        await tester.pump();
        await tester.pump();
        final tops = [
          tester.getRect(answerSheet).top,
          ...await eachFrame(
            tester,
            motionLimit,
            () => tester.getRect(answerSheet).top,
          ),
        ];
        final still = !moving(tester);
        final rest = tester.getRect(answerSheet).top;

        expect(tops, stepsEachFrameTo(rest));
        expect(still, isTrue);
      },
    );
  });

  testWidgets(
    'Given Search open at its foot, the system turning animations off, '
    "when Send feedback is clicked in the R's menu, "
    'then in one frame the form stands where it rests.',
    (tester) async {
      setReducedMotion(tester);
      await openChatOn(
        tester,
        FakeBackend(
          chats: [searchOnOpus],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
        searchOnOpus,
      );
      await clickAndSettle(tester, theR);

      await tester.tap(inAccountMenu(find.text(AnswerSheet.title)));
      await tester.pump();
      await tester.pump();
      final first = tester.getRect(answerSheet);
      await tester.pump(motionLimit);

      expect(first, tester.getRect(answerSheet));
    },
  );
}
