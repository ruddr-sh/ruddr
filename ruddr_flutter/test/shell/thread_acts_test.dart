import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/composer.dart'
    show composerDraftsProvider;
import 'package:ruddr_flutter/src/shell/thread_state.dart'
    show chatThreadItemsProvider;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'answer_lost_test.dart' show builds, holdNextAnswer, loseNextAnswer;

// What you do in a chat's threads is an act of yours (A425; motion.md:
// "Motion never delays an action"): a thread you start stands in the panel
// with your words in it, and one you resolve stands resolved, from the frame
// you do it, the server held a while; the server's thread takes the place
// of what stood for it, and a refusal takes it back. A thread you opened
// opens from memory again, as a chat does.

/// The title and the first message [writeNewThread] writes.
const title = 'Release notes for round 4';
const firstWords = "What goes in round 4's notes, and what waits for round 5?";

/// How many of the panel's cards stand on [topic], and hold [words].
({int cards, int words}) cardsOn(String topic, String words) => (
  cards: find
      .descendant(of: find.byType(ThreadCard), matching: find.text(topic))
      .evaluate()
      .length,
  words: find
      .descendant(of: find.byType(ThreadCard), matching: find.text(words))
      .evaluate()
      .length,
);

/// The threads of Design pages the window holds on [topic].
List<ChatThread> threadsOn(WidgetTester tester, String topic) => [
  for (final thread in containerOf(
    tester,
  ).read(chatThreadsProvider(Threaded.chat.id)))
    if (thread.topic == topic) thread,
];

/// How many lines in Design pages' chat stand on [topic].
int linesOn(String topic) => find
    .descendant(
      of: find.byType(ChatThreadLine),
      matching: find.textContaining(topic, findRichText: true),
    )
    .evaluate()
    .length;

/// Why hc refuses a thread's words, once the server showed the thread.
const refusedByTerminal = "hc couldn't type into the agent's terminal";

/// What the server says of hc out of its reach.
const hcUnreached = "hc isn't answering";

/// A context with no window's line once resolved.
Finder get resolvedLine =>
    find.text('Resolved · ${Threaded.context.topic}', findRichText: true);

/// Writes [writeNewThread]'s title and message in the panel's box from
/// New thread in the chat's ⋯, sends them, and draws the frame after.
Future<void> startTheThread(WidgetTester tester) async {
  await chooseInChatMenu(tester, 'New thread');
  await writeNewThread(tester);
  await ctrlEnter(tester);
  await tester.pump();
}

/// Opens A context with no window's card from its line, clicks its
/// Resolve, and draws the frame after.
Future<void> resolveTheContext(WidgetTester tester) async {
  await tapThenSettle(tester, lineOf(Threaded.context));
  await tester.tap(iconNamed('Resolve'));
  await tester.pump();
}

void main() {
  readsSemantics();

  group(
    'Given Design pages with its threads, the server holding what you do in them,',
    () {
      late ThreadedBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        "when New thread is chosen in its header's ⋯, and a title and a message sent from the panel's box, "
        'then in the frame you send them the panel holds its card, your message in it.',
        (tester) async {
          holdThreadActs(backend);
          await startThreaded(tester, backend);

          await startTheThread(tester);

          expect(cardsOn(title, firstWords), (cards: 1, words: 1));
        },
      );

      testWidgets(
        "when New thread is chosen in its header's ⋯, a title and a message sent from the panel's box, and the server takes them, "
        'then the panel holds one card on them, your message in it once.',
        (tester) async {
          final held = holdThreadActs(backend);
          await startThreaded(tester, backend);
          await startTheThread(tester);

          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(cardsOn(title, firstWords), (cards: 1, words: 1));
        },
      );

      testWidgets(
        "when New thread is chosen in its header's ⋯, a title and a message sent from the panel's box, and the server refuses them, "
        'then no card stands on them, the refusal reported.',
        (tester) async {
          final held = holdThreadActs(backend);
          backend.threadRefusal = 'the chat is archived';
          await startThreaded(tester, backend);
          await startTheThread(tester);

          held.complete();
          await deliver(tester);
          final failed = tester.takeException();
          await settle(tester);

          expect(
            (
              cards: cardsOn(title, firstWords).cards,
              refused: failed is Refused ? failed.reason : failed,
            ),
            (cards: 0, refused: 'the chat is archived'),
          );
        },
      );

      testWidgets(
        'when two threads are started on the same title and words within a second, the server holding the first and telling the second, '
        'then the window holds both, the first on its way beside the second (A445).',
        (tester) async {
          holdThreadActs(backend);
          await startThreaded(tester, backend);
          final container = containerOf(tester);

          unawaited(
            startThreadIn(
              container,
              Threaded.chat.id,
              firstWords,
              title: title,
            ),
          );
          backend.threadsAfter = null;
          unawaited(
            startThreadIn(
              container,
              Threaded.chat.id,
              firstWords,
              title: title,
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(threadsOn(tester, title).length, 2);
        },
      );

      testWidgets(
        'when a thread is started, and the server tells it before its answer, '
        'then the window holds it once, as the server tells it (A445).',
        (tester) async {
          final answer = holdNextAnswer(backend);
          await startThreaded(tester, backend);
          await startTheThread(tester);

          await deliver(tester);
          await settle(tester);
          final held = threadsOn(tester, title);
          answer.complete();
          await deliver(tester);

          expect(
            [for (final thread in held) thread.id],
            [
              for (final thread in backend.threadsOf(Threaded.chat.id))
                if (thread.topic == title) thread.id,
            ],
          );
        },
      );

      testWidgets(
        'when a thread is started from a server before S629, its threads carrying no id, and the server tells it before its answer, '
        'then the window holds it once, as the server tells it, found by its words (A445).',
        (tester) async {
          backend.sendIdsBack = false;
          final answer = holdNextAnswer(backend);
          await startThreaded(tester, backend);
          await startTheThread(tester);

          await deliver(tester);
          await settle(tester);
          final held = threadsOn(tester, title);
          answer.complete();
          await deliver(tester);

          expect(
            [for (final thread in held) thread.id],
            [
              for (final thread in backend.threadsOf(Threaded.chat.id))
                if (thread.topic == title) thread.id,
            ],
          );
        },
      );

      testWidgets(
        "when a thread is started to a server at the app's build, its answer lost on the way, and the server takes it after, "
        'then it went again under the same id, and the server started one thread on it (A445).',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await startThreaded(
            tester,
            backend,
            overrides: builds(backend, app: 7, server: 7),
          );
          final container = containerOf(tester);

          unawaited(
            startThreadIn(
              container,
              Threaded.chat.id,
              firstWords,
              title: title,
            ),
          );
          await deliver(tester);
          takes.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            [
              backend.noteSendIds.length,
              backend.noteSendIds.toSet().length,
              backend.threadsStarted.length,
              threadsOn(tester, title).length,
            ],
            [2, 1, 1, 1],
          );
        },
      );

      testWidgets(
        "when New thread is chosen in its header's ⋯, a title and a message sent from the panel's box, and the server shows the thread, then takes it back as hc refuses your words, "
        'then neither it nor its line stands, your words back in the box, the refusal reported (A445).',
        (tester) async {
          final takenBack = Completer<void>();
          backend.threadTakenBack = (
            why: refusedByTerminal,
            after: takenBack.future,
          );
          await startThreaded(tester, backend);
          await startTheThread(tester);
          await deliver(tester);
          await settle(tester);
          final shown = (
            threads: threadsOn(tester, title).length,
            lines: linesOn(title),
          );

          takenBack.complete();
          await deliver(tester);
          final failed = tester.takeException();
          await settle(tester);

          expect(
            [
              shown,
              (threads: threadsOn(tester, title).length, lines: linesOn(title)),
              containerOf(tester).read(composerDraftsProvider)[newThreadDraft(
                Threaded.chat.id,
              )],
              failed is Refused ? failed.reason : failed,
            ],
            [
              (threads: 1, lines: 1),
              (threads: 0, lines: 0),
              firstWords,
              refusedByTerminal,
            ],
          );
        },
      );

      testWidgets(
        "when a title and a message are sent from the panel's box to a server at the app's build that can't reach hc, before it tells their thread, "
        "then no card stands on them, your words back in the box, hc's words reported, the start sent once again under its one id (A445; round 1).",
        (tester) async {
          backend.threadStartUnreached = (why: hcUnreached, shownUntil: null);
          await startThreaded(
            tester,
            backend,
            overrides: builds(backend, app: 7, server: 7),
          );

          await startTheThread(tester);
          await deliver(tester);
          final failed = tester.takeException();
          await settle(tester);

          expect(
            [
              cardsOn(title, firstWords).cards,
              containerOf(tester).read(composerDraftsProvider)[newThreadDraft(
                Threaded.chat.id,
              )],
              failed is Refused ? failed.reason : failed,
              (
                sent: backend.noteSendIds.length,
                ids: backend.noteSendIds.toSet().length,
              ),
            ],
            [0, firstWords, hcUnreached, (sent: 2, ids: 1)],
          );
        },
      );

      testWidgets(
        "when a title and a message are sent from the panel's box to a server at the app's build that can't reach hc, and the server shows their thread, then takes it back, "
        "then neither it nor its line stands, your words back in the box, hc's words reported (A445; round 1).",
        (tester) async {
          final takenBack = Completer<void>();
          backend.threadStartUnreached = (
            why: hcUnreached,
            shownUntil: takenBack.future,
          );
          await startThreaded(
            tester,
            backend,
            overrides: builds(backend, app: 7, server: 7),
          );
          await startTheThread(tester);
          await deliver(tester);
          await settle(tester);
          final shown = (
            threads: threadsOn(tester, title).length,
            lines: linesOn(title),
          );

          takenBack.complete();
          await deliver(tester);
          final failed = tester.takeException();
          await settle(tester);

          expect(
            [
              shown,
              (threads: threadsOn(tester, title).length, lines: linesOn(title)),
              containerOf(tester).read(composerDraftsProvider)[newThreadDraft(
                Threaded.chat.id,
              )],
              failed is Refused ? failed.reason : failed,
            ],
            [
              (threads: 1, lines: 1),
              (threads: 0, lines: 0),
              firstWords,
              hcUnreached,
            ],
          );
        },
      );

      testWidgets(
        "when a title and a message are sent from the panel's box to a server older than the app that can't reach hc, before it tells their thread, "
        "then no card stands on them, your words back in the box, hc's words reported, the start sent once (A445; round 1).",
        (tester) async {
          backend.threadStartUnreached = (why: hcUnreached, shownUntil: null);
          await startThreaded(
            tester,
            backend,
            overrides: builds(backend, app: 7, server: 6),
          );

          await startTheThread(tester);
          await deliver(tester);
          final failed = tester.takeException();
          await settle(tester);

          expect(
            [
              cardsOn(title, firstWords).cards,
              containerOf(tester).read(composerDraftsProvider)[newThreadDraft(
                Threaded.chat.id,
              )],
              failed is Refused ? failed.reason : failed,
              backend.noteSendIds.length,
            ],
            [0, firstWords, hcUnreached, 1],
          );
        },
      );

      testWidgets(
        "when a title and a message are sent from the panel's box to a server older than the app that can't reach hc, and the server shows their thread, then takes it back, "
        "then neither it nor its line stands, your words back in the box, hc's words reported (A445; round 1).",
        (tester) async {
          final takenBack = Completer<void>();
          backend.threadStartUnreached = (
            why: hcUnreached,
            shownUntil: takenBack.future,
          );
          await startThreaded(
            tester,
            backend,
            overrides: builds(backend, app: 7, server: 6),
          );
          await startTheThread(tester);
          await deliver(tester);
          await settle(tester);
          final shown = (
            threads: threadsOn(tester, title).length,
            lines: linesOn(title),
          );

          takenBack.complete();
          await deliver(tester);
          final failed = tester.takeException();
          await settle(tester);

          expect(
            [
              shown,
              (threads: threadsOn(tester, title).length, lines: linesOn(title)),
              containerOf(tester).read(composerDraftsProvider)[newThreadDraft(
                Threaded.chat.id,
              )],
              failed is Refused ? failed.reason : failed,
            ],
            [
              (threads: 1, lines: 1),
              (threads: 0, lines: 0),
              firstWords,
              hcUnreached,
            ],
          );
        },
      );

      testWidgets(
        'when another device starts a thread on it, and the server shows the thread, then takes it back as hc refuses its words, '
        'then the thread and its line showed, and then neither stands (A445).',
        (tester) async {
          final takenBack = Completer<void>();
          backend.threadTakenBack = (
            why: refusedByTerminal,
            after: takenBack.future,
          );
          await startThreaded(tester, backend);
          final elsewhere = backend
              .startThread(
                Threaded.chat.id,
                firstWords,
                topic: title,
                sendId: 'w2-1',
              )
              .then<Object?>((_) => null, onError: (Object error) => error);
          await deliver(tester);
          await settle(tester);
          final shown = (
            threads: threadsOn(tester, title).length,
            lines: linesOn(title),
          );

          takenBack.complete();
          await deliver(tester);
          await settle(tester);
          final refused = await elsewhere;

          expect(
            [
              shown,
              (threads: threadsOn(tester, title).length, lines: linesOn(title)),
              refused is Refused,
            ],
            [(threads: 1, lines: 1), (threads: 0, lines: 0), true],
          );
        },
      );

      testWidgets(
        "when A context with no window's line is clicked and its card's Resolve clicked, "
        'then in the frame you click it its line reads Resolved and its topic.',
        (tester) async {
          holdThreadActs(backend);
          await startThreaded(tester, backend);

          await resolveTheContext(tester);

          expect(resolvedLine, findsOneWidget);
        },
      );

      testWidgets(
        "when A context with no window's line is clicked, its card's Resolve clicked, and the server refuses it, "
        'then its line reads its topic alone again.',
        (tester) async {
          final held = holdThreadActs(backend);
          backend.threadRefusal = 'the chat is archived';
          await startThreaded(tester, backend);
          await resolveTheContext(tester);

          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(resolvedLine, findsNothing);
        },
      );

      testWidgets(
        "when A context with no window's line is clicked, its card's Resolve clicked, and the server answers nothing in 10 s, "
        "then its card says On its way in its time's place.",
        (tester) async {
          holdThreadActs(backend);
          await startThreaded(tester, backend);
          await resolveTheContext(tester);

          await tester.pump(Acts.wait);
          await tester.pump();

          expect(
            find.descendant(
              of: cardOf(Threaded.context),
              matching: find.textContaining('On its way'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages with its threads, A context with no window's card opened once and Sync v2 opened after, "
    "when Design pages is opened again and A context with no window's line clicked, its pages held, "
    'then its card holds its messages in the frame you click it.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.context));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await showChat(tester, Threaded.syncV2Id);
      await settle(tester);

      await showChat(tester, Threaded.chat.id);
      await settle(tester);
      backend.holdPages();
      await tester.tap(lineOf(Threaded.context));
      await tester.pump();

      expect(
        find.descendant(
          of: cardOf(Threaded.context),
          matching: find.text('Good. And the phone?'),
        ),
        findsOneWidget,
      );
    },
  );

  group(
    'Given Design pages with its threads, the server holding what you do in them, A context with no window\'s card open,',
    () {
      late ThreadedBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when two replies are sent in it before the server takes either, '
        'then its row counts both (A425).',
        (tester) async {
          holdThreadActs(backend);
          await startThreaded(tester, backend);
          await openContextCard(tester);
          final container = containerOf(tester);
          final key = (Threaded.chat.id, Threaded.context.id);
          final send = container.read(chatThreadItemsProvider(key).notifier);

          unawaited(send.send('I will cover the desktop.'));
          unawaited(send.send('I will cover the phone too.'));
          await tester.pump();

          expect(
            container
                .read(chatThreadsProvider(Threaded.chat.id))
                .singleWhere((thread) => thread.id == Threaded.context.id)
                .replies,
            Threaded.context.replies + 2,
          );
        },
      );

      testWidgets(
        'when two replies are sent in it, the server refusing the first, then taking the second, '
        'then its row counts the second alone (A425).',
        (tester) async {
          final first = Completer<void>();
          final second = Completer<void>();
          await startThreaded(tester, backend);
          await openContextCard(tester);
          final container = containerOf(tester);
          final key = (Threaded.chat.id, Threaded.context.id);
          final send = container.read(chatThreadItemsProvider(key).notifier);

          backend.threadsAfter = first.future;
          final refused = send
              .send('I will cover the desktop.')
              .then<Object?>((_) => null, onError: (Object error) => error);
          backend.threadsAfter = second.future;
          final taken = send.send('I will cover the phone too.');
          await tester.pump();
          first.completeError(const Refused('the thread is gone'));
          await deliver(tester);
          second.complete();
          await deliver(tester);
          await Future.wait([refused, taken]);
          await settle(tester);

          expect(
            container
                .read(chatThreadsProvider(Threaded.chat.id))
                .singleWhere((thread) => thread.id == Threaded.context.id)
                .replies,
            Threaded.context.replies + 1,
          );
        },
      );

      testWidgets(
        'when its Resolve is clicked, the connection drops before the server answers, and 10 s pass, '
        'then its line still reads Resolved, its card saying On its way (A425\'s answer 2).',
        (tester) async {
          final held = holdThreadActs(backend);
          await startThreaded(tester, backend);
          await openContextCard(tester);
          await tester.tap(iconNamed('Resolve'));
          await tester.pump();

          held.completeError(StateError('Connection closed'));
          await deliver(tester);
          await tester.pump(Acts.wait);
          await tester.pump();

          expect(
            (
              line: resolvedLine.evaluate().length,
              late: find
                  .descendant(
                    of: cardOf(Threaded.context),
                    matching: find.textContaining('On its way'),
                  )
                  .evaluate()
                  .length,
            ),
            (line: 1, late: 1),
          );
        },
      );

      testWidgets(
        "when its Resolve is clicked to a server at the app's build, its answer lost on the way, and the server takes it after, "
        'then it went again under the same id, the server resolving it once, and its line reads Resolved (A445).',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await startThreaded(
            tester,
            backend,
            overrides: builds(backend, app: 7, server: 7),
          );
          await openContextCard(tester);

          await tester.tap(iconNamed('Resolve'));
          await deliver(tester);
          takes.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            [
              backend.noteSendIds.length,
              backend.noteSendIds.toSet().length,
              backend.threadsResolved,
              resolvedLine.evaluate().length,
            ],
            [
              2,
              1,
              [Threaded.context.id],
              1,
            ],
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages with its threads, the server holding what you do in them, '
    "when New thread is chosen in its header's ⋯, a title and a message sent from the panel's box, Sync v2 opened and the server takes the thread, "
    "then it stands among Design pages' threads, with no error (A425).",
    (tester) async {
      final backend = Threaded.backend();
      final held = holdThreadActs(backend);
      await startThreaded(tester, backend);
      await startTheThread(tester);

      await showChat(tester, Threaded.syncV2Id);
      await settle(tester);
      held.complete();
      await deliver(tester);
      await settle(tester);
      final error = tester.takeException();

      expect(
        (
          error: error,
          started: containerOf(tester)
              .read(chatThreadsProvider(Threaded.chat.id))
              .where((thread) => thread.topic == title)
              .length,
        ),
        (error: null, started: 1),
      );
    },
  );
}
