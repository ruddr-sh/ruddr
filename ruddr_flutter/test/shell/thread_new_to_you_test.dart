import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// What's new to you in a chat's thread (threads.md, *The panel is a page's
// margin*; L606): what its agent wrote after your last message in it, or
// after you last saw it, whichever is later, and never the message it
// started from.

/// Your question in Pause beside the name, at 14:20.
final yourQuestion = YourMessage(
  id: 'thread:2:y1',
  at: Threaded.at(14, 20),
  text: 'Can they sit by the name?',
);

/// Its agent's reply to it, at 14:25.
final itsReply = AgentMessage(
  id: 'thread:2:m1',
  at: Threaded.at(14, 25),
  text: 'Yes: right after the name.',
);

/// Your next question there, at 14:31.
final yourNext = YourMessage(
  id: 'thread:2:y2',
  at: Threaded.at(14, 31),
  text: 'And on the phone?',
);

/// Its agent's reply to that one, at 14:35.
final itsNext = AgentMessage(
  id: 'thread:2:m2',
  at: Threaded.at(14, 35),
  text: 'In its app bar.',
);

/// Pause beside the name, a thread you never read, started from [from], or
/// by its agent from nothing, holding [messages] after it: its row as the
/// server tells it, [unread] or not.
({ChatThread row, List<ThreadItem> items}) neverRead({
  required ThreadItem? from,
  required List<ThreadItem> messages,
  required bool unread,
}) {
  final last = messages.last;
  final yours = messages.any((message) => message is YourMessage);
  return (
    row: ChatThread(
      id: Threaded.pause.id,
      chat: Threaded.chat.id,
      number: 2,
      topic: Threaded.pause.topic,
      openedAt: Threaded.at(14, 6),
      fromItem: from?.id,
      fromAt: from?.at,
      byAgent: !yours,
      replies: messages.length,
      lastAt: last.at,
      lastByAgent: last is AgentMessage,
      yoursIn: yours,
      agentAt: messages.whereType<AgentMessage>().lastOrNull?.at,
      waitsOnYou: unread && yours,
      unread: unread,
    ),
    items: [?from, ...messages],
  );
}

/// Design pages with [thread] alone.
FakeBackend holding(({ChatThread row, List<ThreadItem> items}) thread) =>
    FakeBackend(
      chats: [Threaded.chat],
      projects: Projects.all,
      threads: {
        Threaded.chat.id: [
          Threaded.askContext,
          Threaded.answerContext,
          Threaded.lineOf(thread.row),
        ],
      },
      chatThreads: {
        Threaded.chat.id: [thread.row],
      },
      threadItems: {thread.row.id: thread.items},
    );

/// The messages in Pause beside the name's card, by their ids, that a dot
/// marks as new to you.
List<String> markedNew(WidgetTester tester) => [
  for (final note
      in find
          .ancestor(
            of: find.descendant(
              of: cardOf(Threaded.pause),
              matching: find.byType(UnreadDot),
            ),
            matching: find.byType(ThreadNote),
          )
          .evaluate())
    for (final block in (note.widget as ThreadNote).bubble.blocks) block.id,
];

/// Writes "And on the phone?" in the box of Pause beside the name's card
/// and sends it.
Future<void> writeInCard(WidgetTester tester) async {
  await tester.enterText(
    find
        .descendant(
          of: cardOf(Threaded.pause),
          matching: find.byType(EditableText),
        )
        .last,
    'And on the phone?',
  );
  await ctrlEnter(tester);
  await deliver(tester);
}

void main() {
  testWidgets(
    'Given a thread you started from a message of its agent\'s, not answered yet, '
    'when its line is clicked, '
    'then no message in it is marked new.',
    (tester) async {
      await startThreaded(
        tester,
        holding(
          neverRead(
            from: Threaded.answerContext,
            messages: [yourQuestion],
            unread: false,
          ),
        ),
      );

      await tapThenSettle(tester, lineOf(Threaded.pause));

      expect(find.text(yourQuestion.text), findsWidgets);
      expect(markedNew(tester), isEmpty);
    },
  );

  testWidgets(
    'Given a thread you started from a message of its agent\'s, answered since and never read, '
    'when its line is clicked, '
    'then the answer alone is marked new, never the message it started from.',
    (tester) async {
      await startThreaded(
        tester,
        holding(
          neverRead(
            from: Threaded.answerContext,
            messages: [yourQuestion, itsReply],
            unread: true,
          ),
        ),
      );

      await tapThenSettle(tester, lineOf(Threaded.pause));

      expect(markedNew(tester), [itsReply.id]);
    },
  );

  testWidgets(
    'Given a thread you started from a message of yours, answered since and never read, '
    'when its line is clicked, '
    'then the answer is marked new.',
    (tester) async {
      await startThreaded(
        tester,
        holding(
          neverRead(
            from: Threaded.askContext,
            messages: [yourQuestion, itsReply],
            unread: true,
          ),
        ),
      );

      await tapThenSettle(tester, lineOf(Threaded.pause));

      expect(markedNew(tester), [itsReply.id]);
    },
  );

  testWidgets('Given a thread its agent started, never read, '
      'when its line is clicked, '
      'then its first message is marked new.', (tester) async {
    await startThreaded(
      tester,
      holding(neverRead(from: null, messages: [itsReply], unread: true)),
    );

    await tapThenSettle(tester, lineOf(Threaded.pause));

    expect(markedNew(tester), [itsReply.id]);
  });

  testWidgets(
    'Given a thread never read with two replies, the second after your last message in it, '
    'when its line is clicked, '
    'then the second reply alone is marked new.',
    (tester) async {
      await startThreaded(
        tester,
        holding(
          neverRead(
            from: Threaded.answerContext,
            messages: [yourQuestion, itsReply, yourNext, itsNext],
            unread: true,
          ),
        ),
      );

      await tapThenSettle(tester, lineOf(Threaded.pause));

      expect(markedNew(tester), [itsNext.id]);
    },
  );

  group('Given a thread open in its card, its agent\'s reply marked new,', () {
    late FakeBackend backend;

    setUp(() {
      backend = holding(
        neverRead(
          from: Threaded.answerContext,
          messages: [yourQuestion, itsReply],
          unread: true,
        ),
      );
    });

    testWidgets('when you write in its box and its agent replies again, '
        'then its new reply alone is marked new.', (tester) async {
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.pause));

      await writeInCard(tester);
      await settle(tester);
      backend
        ..tellThread(
          neverRead(
            from: Threaded.answerContext,
            messages: [yourQuestion, itsReply, yourNext, itsNext],
            unread: true,
          ).row,
        )
        ..writeToThread(Threaded.pause.id, [itsNext]);
      await deliver(tester);
      await settle(tester);

      expect(markedNew(tester), [itsNext.id]);
    });

    testWidgets(
      'when you write in its box, '
      "then the reply's dot fades out, on its way midway and gone by motion.md's limit, and its words start and end where they did (A798).",
      (tester) async {
        await startThreaded(tester, backend);
        await tapThenSettle(tester, lineOf(Threaded.pause));
        final words = find.descendant(
          of: cardOf(Threaded.pause),
          matching: find.text(itsReply.text, findRichText: true),
        );
        final dot = find.descendant(
          of: cardOf(Threaded.pause),
          matching: find.byType(UnreadDot),
        );
        ({double from, double to}) across() {
          final rect = tester.getRect(words);
          return (from: rect.left, to: rect.right);
        }

        final led = across();

        await writeInCard(tester);
        await tester.pump(midMotion);
        final midway = (words: across(), dot: opacityOf(tester, dot));
        await tester.pump(motionLimit - midMotion);
        final atLimit = (words: across(), marked: markedNew(tester).length);

        expect(midway.words, led);
        expect(midway.dot, inExclusiveRange(0, 1));
        expect(atLimit, (words: led, marked: 0));
      },
    );

    testWidgets('when you write in its box under reduced motion, '
        "then the reply's dot is gone in one frame.", (tester) async {
      setReducedMotion(tester);
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.pause));

      await writeInCard(tester);

      expect(markedNew(tester), isEmpty);
    });
  });
}
