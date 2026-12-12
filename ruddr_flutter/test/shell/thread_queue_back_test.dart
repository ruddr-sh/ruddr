import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show BubbleView;

import '../support/app.dart';
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A reply you queued in one of a chat's threads comes back into the
// thread's box, as a message queued in the chat comes back into its
// composer (chat.md, *A queued message comes back into the box*; A282): ↑ in
// its empty box on the desktop. Claude's Up takes back its whole queue as
// one text, so what you queued in the chat comes with it, and lands in the
// box you pressed in.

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
    "Given Design pages open on the desktop, A context with no window's card open, your reply And the sheet on the phone? queued in it at 15:44, "
    'and after it your message Then the decisions page. queued in the chat at 15:44 too, '
    "when you press Up in the thread's empty box, "
    'then it holds both as one text, your reply first, in the order you sent them.',
    (tester) async {
      final backend = Threaded.backend();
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
