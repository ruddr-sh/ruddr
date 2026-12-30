import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThreadId;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/thread_view.dart'
    show BubbleView, ThreadView;

import '../support/app.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'queue_test.dart' show inThread, shownOf;

// A reply you queued in one of a chat's threads comes back into the
// thread's box, as a message queued in the chat comes back into its
// composer (chat.md, *A queued message comes back into the box*; A282): ↑ in
// its empty box on the desktop. A box takes back what was queued from it
// alone, and the rest stays queued, still (A703). A server from before S934
// gives Claude's whole queue as one text, which lands in the box you pressed
// in.

/// Design pages and its threads, on a server whose answer to a pull is
/// [cameBack], ahead of what its stream tells of it.
class AnswersAhead extends FakeBackend {
  AnswersAhead()
    : super(
        chats: [Threaded.chat],
        threads: {Threaded.chat.id: Threaded.items},
        chatThreads: {Threaded.chat.id: Threaded.threads},
        threadItems: Threaded.threadItems,
      );

  final cameBack = Completer<List<PulledMessage>>();

  @override
  Future<List<PulledMessage>> pullQueueOf(
    ChatId chat, {
    ChatThreadId? thread,
  }) => cameBack.future;
}

/// The line under what waits in [place].
Finder queuedIn(Finder place) =>
    find.descendant(of: place, matching: queuedLineWords);

/// [message], back in its agent's queue under the new id [id], as the server
/// says it.
YourMessage putBackAs(String id, YourMessage message) => YourMessage(
  id: id,
  at: message.at,
  text: message.text,
  queued: true,
  was: message.id,
);

/// The messages drawn in [card], its box aside.
Finder notesIn(Finder card) =>
    find.descendant(of: card, matching: find.byType(BubbleView));

void main() {
  group(
    "Given Design pages open on the desktop, A context with no window's card open, "
    'and your reply And the sheet on the phone? queued in it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets('when you press Up in its empty box, '
          'then the box holds your reply, the caret at its end.', (
        tester,
      ) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        await openContextCard(tester);
        backend.writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);

        await pressUpIn(tester, contextBoxField);

        expect(
          (
            text: textIn(tester, contextBoxField),
            caret: tester
                .widget<EditableText>(contextBoxField)
                .controller
                .selection,
          ),
          (
            text: 'And the sheet on the phone?',
            caret: TextSelection.collapsed(
              offset: 'And the sheet on the phone?'.length,
            ),
          ),
        );
      });

      testWidgets('when you press Up in its empty box, '
          "then Design pages' queue is pulled back.", (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        await openContextCard(tester);
        backend.writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);

        await pressUpIn(tester, contextBoxField);

        expect(backend.pulledFrom, [Threaded.chat.id]);
      });

      testWidgets(
        'when you press Up in its empty box, '
        'then your reply and its Queued line are gone from the card, which stays.',
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend.writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);

          await pressUpIn(tester, contextBoxField);
          await settle(tester);

          expect(
            (
              card: cardOf(Threaded.context).evaluate().length,
              reply: find
                  .descendant(
                    of: notesIn(cardOf(Threaded.context)),
                    matching: find.text('And the sheet on the phone?'),
                  )
                  .evaluate()
                  .length,
              queued: queuedLineWords.evaluate().length,
            ),
            (card: 1, reply: 0, queued: 0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open on the desktop, A context with no window's card open, your message Then the decisions page. queued in the chat at 15:43, "
    'and your reply And the sheet on the phone? queued in the thread at 15:44,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        "when you press Up in the thread's empty box, "
        "then it holds your reply alone, and the chat's composer stays empty (A703).",
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);

          await pressUpIn(tester, contextBoxField);

          expect(
            (
              box: textIn(tester, contextBoxField),
              composer: textIn(tester, composerField),
            ),
            (box: 'And the sheet on the phone?', composer: ''),
          );
        },
      );

      testWidgets(
        "when you press Up in the thread's empty box, "
        'then in every frame your message stands in the chat as it stood, with its Queued line (A703).',
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);
          await settle(tester);
          ({double tall, int lines}) stands() => (
            tall: shownOf(tester, 'Then the decisions page.'),
            lines: queuedIn(find.byType(ThreadView)).evaluate().length,
          );
          final before = stands();

          await pressUpIn(tester, contextBoxField);
          final after = await eachFrame(tester, motionLimit, stands);

          expect(before.lines, 1);
          expect(after, everyElement(before));
        },
      );

      testWidgets(
        "when you press Up in the chat's empty composer, "
        "then it holds your message alone, and the thread's box stays empty (A703).",
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);

          await pressUpIn(tester, composerField);

          expect(
            (
              composer: textIn(tester, composerField),
              box: textIn(tester, contextBoxField),
            ),
            (composer: 'Then the decisions page.', box: ''),
          );
        },
      );

      testWidgets(
        "when you press Up in the chat's empty composer, "
        'then in every frame your reply stands in the thread as it stood, with its Queued line (A703).',
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);
          await settle(tester);
          final card = cardOf(Threaded.context);
          ({double tall, int lines}) stands() => (
            tall: tester
                .getSize(
                  foldAround(
                    find.descendant(
                      of: notesIn(card),
                      matching: find.text('And the sheet on the phone?'),
                    ),
                  ),
                )
                .height,
            lines: queuedIn(card).evaluate().length,
          );
          final before = stands();

          await pressUpIn(tester, composerField);
          final after = await eachFrame(tester, motionLimit, stands);

          expect(before.lines, 1);
          expect(after, everyElement(before));
        },
      );

      testWidgets(
        "when you press Up in the thread's empty box, and then in the chat's empty composer, "
        'then each holds its own.',
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);

          await pressUpIn(tester, contextBoxField);
          await pressUpIn(tester, composerField);

          expect(
            (
              box: textIn(tester, contextBoxField),
              composer: textIn(tester, composerField),
            ),
            (
              box: 'And the sheet on the phone?',
              composer: 'Then the decisions page.',
            ),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open on the desktop, and the ask you sent from a review's sheet, Look at the tests first., queued in it,",
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets('when you press Up in the empty composer, '
          'then the composer stays empty, and nothing is pulled back (S934).', (
        tester,
      ) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        backend.write(Threaded.chat.id, [queuedAsk]);
        await deliver(tester);

        await pressUpIn(tester, composerField);

        expect(textIn(tester, composerField), '');
        expect(backend.pulledFrom, isEmpty);
      });

      testWidgets('when it shows, '
          'then its Queued line names no key to edit it.', (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());

        backend.write(Threaded.chat.id, [queuedAsk]);
        await deliver(tester);
        await settle(tester);

        expect(queuedIn(find.byType(ThreadView)), findsOneWidget);
        expect(find.textContaining('to edit'), findsNothing);
      });

      testWidgets(
        'when you queue Then the decisions page. after it and press Up in the empty composer, '
        'then the composer holds your message alone, and the ask stays queued.',
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          backend.write(Threaded.chat.id, [queuedAsk, queuedInChat]);
          await deliver(tester);

          await pressUpIn(tester, composerField);
          await settle(tester);

          expect(textIn(tester, composerField), 'Then the decisions page.');
          expect(inThread('Look at the tests first.'), findsOneWidget);
          expect(queuedIn(find.byType(ThreadView)), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, A context with no window's card open with nothing queued in it, and your message Then the decisions page. queued in the chat, "
    "when you press Up in the thread's empty box, "
    'then the box stays empty, and nothing is pulled back.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      backend.write(Threaded.chat.id, [queuedInChat]);
      await deliver(tester);

      await pressUpIn(tester, contextBoxField);

      expect(textIn(tester, contextBoxField), '');
      expect(backend.pulledFrom, isEmpty);
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, A context with no window's card open, and your reply And the sheet on the phone? queued in it, the server holding what you do to a chat, "
    'when you press Up in its empty box and write on, your reply goes back in the queue under a new id as another box is emptied, and then the server answers, '
    'then the box holds your reply once, with what you wrote, and the thread no longer does.',
    (tester) async {
      final backend = Threaded.backend();
      final held = holdChatActs(backend);
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      backend.writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);
      await pressUpIn(tester, contextBoxField);
      await tester.enterText(
        contextBoxField,
        'And the sheet on the phone? In dark too.',
      );

      backend.writeToThread(
        Threaded.context.id,
        [putBackAs('live:q:9', queuedReply)],
        gone: [queuedReply.id],
        pulled: [queuedReply.id],
      );
      await deliver(tester);
      held.complete();
      await deliver(tester);
      await settle(tester);

      expect(
        textIn(tester, contextBoxField),
        'And the sheet on the phone? In dark too.',
      );
      expect(
        find.descendant(
          of: notesIn(cardOf(Threaded.context)),
          matching: find.text('And the sheet on the phone?'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, A context with no window's card open, and your reply And the sheet on the phone? queued in it, the server answering a pull ahead of its stream, "
    'when you press Up in its empty box and write on, the server answers with your reply under a new id, as it went back in the queue meanwhile, and then its stream says so, '
    'then the box holds your reply once, with what you wrote, and the thread no longer does.',
    (tester) async {
      final backend = AnswersAhead();
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      backend.writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);
      await tester.showKeyboard(contextBoxField);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.enterText(
        contextBoxField,
        'And the sheet on the phone? In dark too.',
      );

      backend.cameBack.complete([
        PulledMessage(
          id: 'live:q:9',
          was: [queuedReply.id],
          text: queuedReply.text,
        ),
      ]);
      await deliver(tester);
      final answered = textIn(tester, contextBoxField);
      backend
        ..writeToThread(
          Threaded.context.id,
          [putBackAs('live:q:9', queuedReply)],
          gone: [queuedReply.id],
          pulled: [queuedReply.id],
        )
        ..writeToThread(
          Threaded.context.id,
          const [],
          gone: ['live:q:9'],
          pulled: ['live:q:9'],
        );
      await deliver(tester);
      await settle(tester);

      expect([
        answered,
        textIn(tester, contextBoxField),
      ], everyElement('And the sheet on the phone? In dark too.'));
      expect(
        find.descendant(
          of: notesIn(cardOf(Threaded.context)),
          matching: find.text('And the sheet on the phone?'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, its agents' list still on its way, your message Then the decisions page. queued in the chat, and your reply And the sheet on the phone? in A context with no window, "
    "when you press Up in the thread's empty box, and then the server answers, "
    'then it holds your reply alone from the press on, and your message stays queued in the chat (A703).',
    (tester) async {
      final backend = Threaded.backend()
        ..agentsAfter = Completer<void>().future;
      final held = holdChatActs(backend);
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      backend
        ..write(Threaded.chat.id, [queuedInChat])
        ..writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);
      ({String box, int replyQueued, int inChat}) reads() => (
        box: textIn(tester, contextBoxField),
        replyQueued: queuedIn(cardOf(Threaded.context)).evaluate().length,
        inChat: queuedIn(find.byType(ThreadView)).evaluate().length,
      );

      await pressUpIn(tester, contextBoxField);
      await settle(tester);
      final atPress = reads();
      held.complete();
      await deliver(tester);
      await settle(tester);

      expect(atPress, (
        box: 'And the sheet on the phone?',
        replyQueued: 0,
        inChat: 1,
      ));
      expect(reads(), atPress);
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, and your message Then the decisions page. queued in the chat, '
    "when it couldn't go back in the queue, its agent ended, "
    'then it stands in the chat once, its line saying Not sent.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend, frame: FakeFrame());
      backend.write(Threaded.chat.id, [queuedInChat]);
      await deliver(tester);

      backend.write(
        Threaded.chat.id,
        [
          YourMessage(
            id: 'live:held:1',
            at: queuedInChat.at,
            text: queuedInChat.text,
            queued: true,
            held: true,
            notSent: 'its agent ended',
            was: queuedInChat.id,
          ),
        ],
        gone: [queuedInChat.id],
        pulled: [queuedInChat.id],
      );
      await deliver(tester);
      await settle(tester);

      expect(inThread('Then the decisions page.'), findsOneWidget);
      expect(queuedIn(find.byType(ThreadView)), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.textContaining('Not sent'),
        ),
        findsOneWidget,
      );
    },
  );

  group(
    "Given a server from before S934, Design pages open on the desktop, A context with no window's card open, your message Then the decisions page. queued in the chat at 15:43, "
    'and your reply And the sheet on the phone? queued in the thread at 15:44,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend()..lacks.add(pullOfOneBox));

      testWidgets(
        "when you press Up in the thread's empty box, "
        "then it holds both as one text, the chat's message first, and the chat's composer stays empty.",
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);

          await pressUpIn(tester, contextBoxField);

          expect(
            (
              box: textIn(tester, contextBoxField),
              composer: textIn(tester, composerField),
            ),
            (
              box: 'Then the decisions page.\nAnd the sheet on the phone?',
              composer: '',
            ),
          );
        },
      );

      testWidgets(
        "when you press Up in the chat's empty composer, "
        "then it holds both as one text, the chat's message first, and the thread's box stays empty.",
        (tester) async {
          await startThreaded(tester, backend, frame: FakeFrame());
          await openContextCard(tester);
          backend
            ..write(Threaded.chat.id, [queuedInChat])
            ..writeToThread(Threaded.context.id, [queuedReply]);
          await deliver(tester);

          await pressUpIn(tester, composerField);

          expect(
            (
              composer: textIn(tester, composerField),
              box: textIn(tester, contextBoxField),
            ),
            (
              composer: 'Then the decisions page.\nAnd the sheet on the phone?',
              box: '',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, A context with no window open whole in the side panel, and your reply And the sheet on the phone? queued in it, "
    'when you press Up in its empty box, '
    'then the box holds your reply.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      await tapThenSettle(tester, iconNamed('Open in the panel'));
      backend.writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);
      await settle(tester);
      final field = boxFieldIn(find.byType(ThreadWhole));

      await pressUpIn(tester, field);

      expect(textIn(tester, field), 'And the sheet on the phone?');
    },
  );

  testWidgets(
    "Given a server from before S934, Design pages open on the desktop, A context with no window's card open, your reply And the sheet on the phone? queued in it at 15:44, "
    'and after it your message Then the decisions page. queued in the chat at 15:44 too, '
    "when you press Up in the thread's empty box, "
    'then it holds both as one text, your reply first, in the order you sent them.',
    (tester) async {
      final backend = Threaded.backend()..lacks.add(pullOfOneBox);
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      backend
        ..writeToThread(Threaded.context.id, [queuedReply])
        ..write(Threaded.chat.id, [
          YourMessage(
            id: 'live:q:1',
            at: Threaded.at(15, 44),
            text: 'Then the decisions page.',
            queued: true,
          ),
        ]);
      await deliver(tester);

      await pressUpIn(tester, contextBoxField);

      expect(
        textIn(tester, contextBoxField),
        'And the sheet on the phone?\nThen the decisions page.',
      );
    },
  );
}
