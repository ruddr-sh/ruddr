import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show YourMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadsFind;

import '../support/app.dart';
import '../support/code_read.dart' show bringToMiddle;
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'thread_queue_back_test.dart' show queuedIn;

// A reply that waits in a thread for its agent stands there however the thread
// opens (A739): as Ruddr starts, and as you come back from another chat. The
// chat's model keeps it, as it keeps what the chat itself has queued.

/// Your reply in Pause beside the name, queued at 15:46.
final queuedInPause = YourMessage(
  id: 'thread:2:q1',
  at: Threaded.at(15, 46),
  text: 'Keep it there.',
  queued: true,
);

/// Your reply in A context with no window as its agent took it, at 15:47.
final replyTaken = YourMessage(
  id: 'thread:1:taken',
  at: Threaded.at(15, 47),
  text: 'And the sheet on the phone?',
);

/// What [card] says of [reply]: how many times, and how many wait in it.
({int says, int waits}) saidIn(Finder card, String reply) => (
  says: find.descendant(of: card, matching: find.text(reply)).evaluate().length,
  waits: queuedIn(card).evaluate().length,
);

void main() {
  group(
    'Given your reply And the sheet on the phone? queued in A context with no window before Ruddr starts on Design pages,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = Threaded.backend()
              ..writeToThread(Threaded.context.id, [queuedReply]),
      );

      testWidgets("when the thread's card opens, "
          'then it holds your reply once, queued.', (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());

        await openContextCard(tester);

        expect(
          saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'),
          (says: 1, waits: 1),
        );
      });

      testWidgets("when the thread's card opens and you press Up in its box, "
          'then the box holds your reply.', (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());

        await openContextCard(tester);
        await pressUpIn(tester, contextBoxField);

        expect(textIn(tester, contextBoxField), 'And the sheet on the phone?');
      });

      testWidgets("when the chat's Threads open and Find looks for sheet on, "
          'then it finds the thread alone.', (tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());

        await openContextCard(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(ThreadsFind),
            matching: find.byType(EditableText),
          ),
          'sheet on',
        );
        await settle(tester);

        expect(
          (
            found: cardOf(Threaded.context).evaluate().length,
            other: cardOf(Threaded.pause).evaluate().length,
          ),
          (found: 1, other: 0),
        );
      });
    },
  );

  group(
    'Given Design pages open, your reply And the sheet on the phone? queued in A context with no window from your phone, '
    'and Sync v2 opened since,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      /// Starts on Design pages, where the reply comes, and goes to Sync v2.
      Future<void> leave(WidgetTester tester) async {
        await startThreaded(tester, backend, frame: FakeFrame());
        backend.writeToThread(Threaded.context.id, [queuedReply]);
        await deliver(tester);
        await showChat(tester, Threaded.syncV2Id);
      }

      testWidgets("when you come back and the thread's card opens, "
          'then it holds your reply once, queued.', (tester) async {
        await leave(tester);

        await showChat(tester, Threaded.chat.id);
        await openContextCard(tester);

        expect(
          saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'),
          (says: 1, waits: 1),
        );
      });

      testWidgets('when you come back and press Up in its box, '
          'then the box holds your reply, and nothing waits in the thread.', (
        tester,
      ) async {
        await leave(tester);

        await showChat(tester, Threaded.chat.id);
        await openContextCard(tester);
        await pressUpIn(tester, contextBoxField);
        await settle(tester);

        expect(
          (
            box: textIn(tester, contextBoxField),
            waits: queuedIn(cardOf(Threaded.context)).evaluate().length,
          ),
          (box: 'And the sheet on the phone?', waits: 0),
        );
      });

      testWidgets('when its agent takes it before you come back, '
          "then the thread's card holds it once, and nothing waits there.", (
        tester,
      ) async {
        await leave(tester);

        backend.writeToThread(
          Threaded.context.id,
          [replyTaken],
          gone: [queuedReply.id],
        );
        await deliver(tester);
        await showChat(tester, Threaded.chat.id);
        await openContextCard(tester);

        expect(
          saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'),
          (says: 1, waits: 0),
        );
      });
    },
  );

  testWidgets(
    "Given Design pages open, A context with no window's card open with your reply And the sheet on the phone? queued in it, "
    'when its agent takes it while you are in Sync v2, and you come back, '
    'then the card holds it once, and nothing waits there.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      backend.writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);

      await showChat(tester, Threaded.syncV2Id);
      backend.writeToThread(
        Threaded.context.id,
        [replyTaken],
        gone: [queuedReply.id],
      );
      await deliver(tester);
      await showChat(tester, Threaded.chat.id);
      await settle(tester);

      expect(saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'), (
        says: 1,
        waits: 0,
      ));
    },
  );

  group("Given Design pages open, A context with no window's card open with your reply And the sheet on the phone? queued in it, "
      'and the connection dropped,', () {
    /// Starts so; the server tells nothing of the chat until
    /// [FakeBackend.tailFollows].
    Future<FakeBackend> dropped(WidgetTester tester) async {
      final backend = Threaded.backend();
      await startThreaded(tester, backend, frame: FakeFrame());
      await openContextCard(tester);
      backend.writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);
      backend.modelsHeldBack.add(Threaded.chat.id);
      await backend.dropModels();
      await deliver(tester);
      return backend;
    }

    testWidgets(
      'when its agent takes the reply meanwhile, and the connection comes back, '
      'then the card holds it once, and nothing waits there.',
      (tester) async {
        final backend = await dropped(tester);

        backend
          ..writeToThread(
            Threaded.context.id,
            [replyTaken],
            gone: [queuedReply.id],
          )
          ..tailFollows(Threaded.chat.id);
        await deliver(tester);
        await settle(tester);

        expect(
          saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'),
          (says: 1, waits: 0),
        );
      },
    );

    testWidgets(
      'when its agent takes the reply meanwhile, the connection comes back and you press Up in its box, '
      'then the box stays empty.',
      (tester) async {
        final backend = await dropped(tester);

        backend
          ..writeToThread(
            Threaded.context.id,
            [replyTaken],
            gone: [queuedReply.id],
          )
          ..tailFollows(Threaded.chat.id);
        await deliver(tester);
        await settle(tester);
        await pressUpIn(tester, contextBoxField);

        expect(textIn(tester, contextBoxField), isEmpty);
      },
    );

    testWidgets('when the connection comes back, '
        'then the card holds the reply once, queued.', (tester) async {
      final backend = await dropped(tester);

      backend.tailFollows(Threaded.chat.id);
      await deliver(tester);
      await settle(tester);

      expect(saidIn(cardOf(Threaded.context), 'And the sheet on the phone?'), (
        says: 1,
        waits: 1,
      ));
    });
  });

  testWidgets(
    'Given your replies And the sheet on the phone? and Keep it there. queued in two threads of Design pages before Ruddr starts, '
    "when each thread's card opens, "
    'then each holds its own, queued.',
    (tester) async {
      final backend = Threaded.backend()
        ..writeToThread(Threaded.context.id, [queuedReply])
        ..writeToThread(Threaded.pause.id, [queuedInPause]);
      await startThreaded(tester, backend, frame: FakeFrame());

      await openContextCard(tester);
      await bringToMiddle(tester, headOfCard(Threaded.pause));
      await tester.tap(headOfCard(Threaded.pause));
      await settle(tester);

      expect(
        (
          context: saidIn(
            cardOf(Threaded.context),
            'And the sheet on the phone?',
          ),
          pause: saidIn(cardOf(Threaded.pause), 'Keep it there.'),
        ),
        (context: (says: 1, waits: 1), pause: (says: 1, waits: 1)),
      );
    },
  );
}
