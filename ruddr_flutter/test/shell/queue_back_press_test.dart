import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart'
    show pullOfOneBox, queuedInChat, queuedReply, startThreaded;
import 'chat_acts_test.dart' show letAnswer;
import 'composer_test.dart' show written;
import 'queue_back_test.dart' show waiting;
import 'queue_test.dart' show asked, inThread, taken;

// Up takes back what you queued from the frame you press it (A519; shell.md,
// *Up takes the queue back*): your words leave the queue for the box at once,
// while the server pulls them out of the agent's. What the agent took first
// goes back to the thread, its words out of the box while they stand there as
// Up put them; refused, they all queue again, the box as it was; and what the
// window didn't hold comes into the box as the server answers.

const dark = 'And the same in dark theme.';
const phone = 'Then the phone width.';

/// A backend whose chat [ChatState.designPages] can start its stream over, as
/// after a dropped connection.
class StartsOver extends FakeBackend {
  StartsOver({super.chats, super.threads});

  final _over = StreamController<ThreadChange>.broadcast();

  @override
  Stream<ThreadChange> tailOf(ChatId chat) {
    final told = StreamController<ThreadChange>();
    final from = [
      super.tailOf(chat).listen(told.add),
      if (chat == ChatState.designPages.id) _over.stream.listen(told.add),
    ];
    told.onCancel = () async {
      for (final each in from) {
        await each.cancel();
      }
    };
    return told.stream;
  }

  /// Design pages' stream starts over, [queued] waiting in its agent's queue.
  void startsOver(List<YourMessage> queued) =>
      _over.add(ThreadChange(items: queued, resync: true, reread: true));
}

/// Presses Up in the open chat's composer, and draws the frame after.
Future<void> pressUp(WidgetTester tester) async {
  await tester.showKeyboard(composerField);
  await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
  await tester.pump();
}

/// What the open chat's composer holds, and which of [dark] and [phone] its
/// thread shows.
({String box, List<String> thread}) reads(WidgetTester tester) => (
  box: written(tester),
  thread: [
    for (final words in [dark, phone])
      if (inThread(words).evaluate().isNotEmpty) words,
  ],
);

void main() {
  group(
    "Given Design pages open in a desktop's window, two messages of yours queued while its agent works, the server holding what you do to a chat, with reduced motion,",
    () {
      late StartsOver backend;
      late Completer<void> held;
      final both = [waiting('live:q:1', dark), waiting('live:q:2', phone)];

      setUp(
        () => backend = StartsOver(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              ...both,
            ],
          },
        ),
      );

      Future<void> open(WidgetTester tester) async {
        setReducedMotion(tester);
        held = holdChatActs(backend);
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);
      }

      testWidgets(
        'when you press Up in the empty composer, '
        'then in the frame after, it holds both, the oldest first, the caret at their end.',
        (tester) async {
          await open(tester);

          await pressUp(tester);

          expect(
            tester.widget<EditableText>(composerField).controller.value,
            const TextEditingValue(
              text: '$dark\n$phone',
              selection: TextSelection.collapsed(
                offset: dark.length + 1 + phone.length,
              ),
            ),
          );
        },
      );

      testWidgets(
        'when you press Up in the empty composer, '
        'then before the server answers, neither is in the thread, nor its Queued line.',
        (tester) async {
          await open(tester);

          await pressUp(tester);
          await tester.pump();

          expect(reads(tester).thread, isEmpty);
          expect(find.textContaining('Queued'), findsNothing);
        },
      );

      testWidgets(
        'when you press Up in the empty composer and the server pulls both back, '
        'then the composer holds both, once.',
        (tester) async {
          await open(tester);
          await pressUp(tester);

          await letAnswer(tester, held);

          expect(reads(tester).box, '$dark\n$phone');
          expect(reads(tester).thread, isEmpty);
        },
      );

      testWidgets(
        'when you press Up in the empty composer, and the agent took the first before the server pulled, '
        'then the composer holds the second alone, and the first is in the thread, sent.',
        (tester) async {
          await open(tester);
          await pressUp(tester);

          backend.write(
            ChatState.designPages.id,
            [taken('m:1', dark)],
            gone: ['live:q:1'],
          );
          await letAnswer(tester, held);

          expect(reads(tester).box, phone);
          expect(reads(tester).thread, [dark]);
          expect(find.textContaining('Queued'), findsNothing);
        },
      );

      testWidgets(
        'when you press Up in the empty composer and write over what came, and the agent took the first before the server pulled, '
        'then the composer holds what you wrote.',
        (tester) async {
          await open(tester);
          await pressUp(tester);
          await writeInComposer(tester, 'Both, on the phone too.');

          backend.write(
            ChatState.designPages.id,
            [taken('m:1', dark)],
            gone: ['live:q:1'],
          );
          await letAnswer(tester, held);

          expect(reads(tester).box, 'Both, on the phone too.');
          expect(reads(tester).thread, [dark]);
        },
      );

      testWidgets(
        'when you press Up in the empty composer and the server refuses it, '
        "then both queue again, the composer empty, and the chat's toast says why, in the server's words.",
        (tester) async {
          backend.chatActRefusal = const Refused('A dialog is open.');
          await open(tester);
          final lines = queuedLineWords.evaluate().length;
          await pressUp(tester);

          await letAnswer(tester, held);

          expect(reads(tester).box, '');
          expect(reads(tester).thread, [dark, phone]);
          expect(queuedLineWords, findsNWidgets(lines));
          expect(inMenuToast(find.text('A dialog is open.')), findsOneWidget);
        },
      );

      testWidgets('when you press Up twice before the server answers, '
          'then their queue is pulled back once.', (tester) async {
        await open(tester);

        await pressUp(tester);
        await pressUp(tester);

        expect(backend.pulledFrom, [ChatState.designPages.id]);
      });

      testWidgets(
        'when you press Up in the empty composer, the connection drops before the server answers, and the server, back, lists the second queued still, '
        'then the composer holds the first alone, and the second queues again, nothing pulled twice.',
        (tester) async {
          await open(tester);
          await pressUp(tester);
          held.completeError(StateError('Connection closed'));
          await deliver(tester);
          final lost = (
            tester.takeException() is StateError,
            reads(tester).box,
          );

          backend.startsOver([both.last]);
          await deliver(tester);
          await settle(tester);

          expect(lost, (true, '$dark\n$phone'));
          expect(reads(tester).box, dark);
          expect(reads(tester).thread, [phone]);
          expect(backend.pulledFrom, [ChatState.designPages.id]);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, your message queued in it at 15:43, and your reply queued at 15:44 in a thread that isn't open, the server holding what you do to a chat, "
    'when you press Up in its empty composer, and then the server answers, '
    'then it holds your message alone from the press on (A703).',
    (tester) async {
      final backend = Threaded.backend();
      final held = holdChatActs(backend);
      await startThreaded(tester, backend, frame: FakeFrame());
      backend
        ..write(Threaded.chat.id, [queuedInChat])
        ..writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);

      await pressUp(tester);
      final atOnce = written(tester);
      await letAnswer(tester, held);

      expect(
        [atOnce, written(tester)],
        ['Then the decisions page.', 'Then the decisions page.'],
      );
    },
  );

  testWidgets(
    "Given a server from before S934, Design pages open on the desktop, your message queued in it at 15:43, and your reply queued at 15:44 in a thread that isn't open, the server holding what you do to a chat, "
    'when you press Up in its empty composer, and then the server answers, '
    'then it holds your message from the press, and both once the server answers, your message first.',
    (tester) async {
      final backend = Threaded.backend()..lacks.add(pullOfOneBox);
      final held = holdChatActs(backend);
      await startThreaded(tester, backend, frame: FakeFrame());
      backend
        ..write(Threaded.chat.id, [queuedInChat])
        ..writeToThread(Threaded.context.id, [queuedReply]);
      await deliver(tester);

      await pressUp(tester);
      final atOnce = written(tester);
      await letAnswer(tester, held);

      expect(
        [atOnce, written(tester)],
        [
          'Then the decisions page.',
          'Then the decisions page.\nAnd the sheet on the phone?',
        ],
      );
    },
  );

  testWidgets(
    "Given the tester's chat open in a desktop's window, its Codex agent at work, whose queue the server can't pull, your message queued, and the agents' list still on its way, "
    'when you press Up in the empty composer, and then the server refuses it, '
    "then your message comes into the composer at the press, and queues again as the server refuses, the chat's toast saying why.",
    (tester) async {
      const words = 'And the integration tests on the phone.';
      final backend = FakeBackend(
        chats: TeamState.chats,
        threads: {
          TeamState.tester.id: [waiting('live:q:1', words)],
        },
      )..agentsAfter = Completer<void>().future;
      final held = holdChatActs(backend);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, TeamState.tester.id);

      await pressUp(tester);
      final atPress = written(tester);
      await letAnswer(tester, held);

      expect(atPress, words);
      expect((written(tester), inThread(words).evaluate().length), ('', 1));
      expect(
        inMenuToast(find.textContaining('Up takes nothing back yet')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the tester's chat open in a desktop's window, its Codex agent at work, with your message queued, whose queue the server can't pull, "
    'when you press Up in the empty composer, '
    "then the composer stays empty, your message queued, and the chat's toast says why, in the server's words.",
    (tester) async {
      const words = 'And the integration tests on the phone.';
      final backend = FakeBackend(
        chats: TeamState.chats,
        threads: {
          TeamState.tester.id: [waiting('live:q:1', words)],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, TeamState.tester.id);

      await pressUp(tester);
      final atOnce = (written(tester), inThread(words).evaluate().length);
      await deliver(tester);
      await settle(tester);

      expect(atOnce, ('', 1));
      expect((written(tester), inThread(words).evaluate().length), ('', 1));
      expect(
        inMenuToast(find.textContaining('Up takes nothing back yet')),
        findsOneWidget,
      );
    },
  );
}
