import 'package:command_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'queue_test.dart' as queue;
import 'thread_leave_test.dart' as leave;

/// Search's agent's four calls, one run until a reread splits it.
final calls = [for (var n = 1; n <= 4; n++) queue.bash('call-$n', 'Call $n')];

/// The agent's reply between its second call and its third, which only the
/// reread brings.
final between = AgentMessage(
  id: 'between',
  at: DateTime(2026, 11, 6, 14, 12),
  messageId: 'between',
  text: 'The first two calls are in.',
);

/// The agent's reply in two blocks, one bubble until a reread splits it.
final blocks = [
  AgentMessage(
    id: 'block-1',
    at: DateTime(2026, 11, 6, 14, 29),
    messageId: 'reply',
    text: 'Two layouts are ready.',
  ),
  AgentMessage(
    id: 'block-2',
    at: DateTime(2026, 11, 6, 14, 29),
    messageId: 'reply',
    text: 'Codex prefers B.',
  ),
];

/// The call the agent made between the two blocks, which only the reread
/// brings.
final call = queue.bash('between', 'cmdr agent capture prototyper');

void main() {
  testWidgets('Given you opened Search\'s run of four calls, '
      'when a reread splits it around a reply, '
      'then its later half stays open.', (tester) async {
    final backend = leave.Restarting(
      chats: ChatState.atRest,
      threads: {
        ChatState.search.id: [leave.ask, ...calls],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.tap(queue.inThread('Call 4'));
    await tester.pump();
    await tester.pump(motionLimit);

    backend.write(
      ChatState.search.id,
      [between, calls[2], calls[3]],
      gone: [calls[2].id, calls[3].id],
    );
    backend.tell(ChatState.search.id, const ThreadChange(reread: true));
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(queue.inThread('Call 3'), findsOneWidget);
  });

  testWidgets(
    'Given a reread split Search\'s run of four calls around a reply and you opened its earlier half, '
    'when the live tail takes that half away, '
    'then the later half still rests on its last call.',
    (tester) async {
      final backend = leave.Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [leave.ask, ...calls],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      backend.write(
        ChatState.search.id,
        [between, calls[2], calls[3]],
        gone: [calls[2].id, calls[3].id],
      );
      backend.tell(ChatState.search.id, const ThreadChange(reread: true));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(queue.inThread('Call 2'));
      await tester.pump();
      await tester.pump(motionLimit);
      final opened = queue.inThread('Call 1').evaluate().length;

      backend.tell(
        ChatState.search.id,
        ThreadChange(gone: [calls[0].id, calls[1].id]),
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(opened, 1);
      expect(queue.inThread('Call 3'), findsNothing);
      expect(queue.inThread('Call 4'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a reread split Search\'s run of four calls around a reply and you opened its later half, '
    'when the live tail takes that half away, '
    'then the earlier half still rests on its last call.',
    (tester) async {
      final backend = leave.Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [leave.ask, ...calls],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      backend.write(
        ChatState.search.id,
        [between, calls[2], calls[3]],
        gone: [calls[2].id, calls[3].id],
      );
      backend.tell(ChatState.search.id, const ThreadChange(reread: true));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(queue.inThread('Call 4'));
      await tester.pump();
      await tester.pump(motionLimit);
      final opened = queue.inThread('Call 3').evaluate().length;

      backend.tell(
        ChatState.search.id,
        ThreadChange(gone: [calls[2].id, calls[3].id]),
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(opened, 1);
      expect(queue.inThread('Call 1'), findsNothing);
      expect(queue.inThread('Call 2'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a reread split Search\'s run of four calls around a reply, '
    'when the live tail takes the earlier half away, '
    'then that half folds away where it was.',
    (tester) async {
      final backend = leave.Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [leave.ask, ...calls],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      backend.write(
        ChatState.search.id,
        [between, calls[2], calls[3]],
        gone: [calls[2].id, calls[3].id],
      );
      backend.tell(ChatState.search.id, const ThreadChange(reread: true));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      final full = leave.pieceShown(tester, 'Call 2');
      final before = leave.topOf(tester, 'Call 2');

      backend.tell(
        ChatState.search.id,
        ThreadChange(gone: [calls[0].id, calls[1].id]),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      final folding = leave.pieceShown(tester, 'Call 2');
      final during = leave.topOf(tester, 'Call 2');
      await tester.pump(motionLimit);
      await tester.pump();

      expect(folding, inExclusiveRange(0, full));
      expect(during, moreOrLessEquals(before));
      expect(queue.inThread('Call 2'), findsNothing);
    },
  );

  testWidgets(
    'Given a reread split Search\'s run of four calls around a reply, '
    'when the live tail takes the later half away, '
    'then that half folds away where it was.',
    (tester) async {
      final backend = leave.Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [leave.ask, ...calls],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      backend.write(
        ChatState.search.id,
        [between, calls[2], calls[3]],
        gone: [calls[2].id, calls[3].id],
      );
      backend.tell(ChatState.search.id, const ThreadChange(reread: true));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      final full = leave.pieceShown(tester, 'Call 4');
      final before = leave.topOf(tester, 'Call 4');

      backend.tell(
        ChatState.search.id,
        ThreadChange(gone: [calls[2].id, calls[3].id]),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      final folding = leave.pieceShown(tester, 'Call 4');
      final during = leave.topOf(tester, 'Call 4');
      await tester.pump(motionLimit);
      await tester.pump();

      expect(folding, inExclusiveRange(0, full));
      expect(during, moreOrLessEquals(before));
      expect(queue.inThread('Call 4'), findsNothing);
    },
  );

  testWidgets(
    'Given a reread split the agent\'s reply of two blocks around a call, '
    'when the live tail takes the earlier block away, '
    'then that block folds away where it was.',
    (tester) async {
      final backend = leave.Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [leave.ask, ...blocks],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      backend.write(
        ChatState.search.id,
        [call, blocks[1]],
        gone: [blocks[1].id],
      );
      backend.tell(ChatState.search.id, const ThreadChange(reread: true));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      final full = leave.pieceShown(tester, blocks[0].text);
      final before = leave.topOf(tester, blocks[0].text);

      backend.tell(ChatState.search.id, ThreadChange(gone: [blocks[0].id]));
      await deliver(tester);
      await tester.pump(midMotion);

      final folding = leave.pieceShown(tester, blocks[0].text);
      final during = leave.topOf(tester, blocks[0].text);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(folding, inExclusiveRange(0, full));
      expect(during, moreOrLessEquals(before));
      expect(queue.inThread(blocks[0].text), findsNothing);
    },
  );

  testWidgets(
    'Given a reread split six calls after the fourth and you opened the later run, '
    'when the tail removes that run as another reread splits the earlier one, '
    'then both surviving halves remain collapsed.',
    (tester) async {
      final calls = [
        for (var n = 1; n <= 6; n++) queue.bash('call-$n', 'Call $n'),
      ];
      final firstReply = AgentMessage(
        id: 'reply-4',
        at: calls[3].at,
        text: 'Four calls done.',
      );
      final secondReply = AgentMessage(
        id: 'reply-2',
        at: calls[1].at,
        text: 'Two calls done.',
      );
      final backend = leave.Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [leave.ask, ...calls],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      backend.write(
        ChatState.search.id,
        [firstReply, ...calls.skip(4)],
        gone: [for (final call in calls.skip(4)) call.id],
      );
      backend.tell(ChatState.search.id, const ThreadChange(reread: true));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(queue.inThread('Call 6'));
      await tester.pump();
      await tester.pump(motionLimit);
      final opened = queue.inThread('Call 5').evaluate().length;

      backend.write(
        ChatState.search.id,
        [
          leave.ask,
          ...calls.take(2),
          secondReply,
          ...calls.skip(2).take(2),
          firstReply,
        ],
        gone: [leave.ask.id, ...calls.map((call) => call.id), firstReply.id],
      );
      backend.tell(
        ChatState.search.id,
        ThreadChange(reread: true, gone: [calls[4].id, calls[5].id]),
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(opened, 1);
      expect(queue.inThread('Call 1'), findsNothing);
      expect(queue.inThread('Call 2'), findsOneWidget);
      expect(queue.inThread('Call 3'), findsNothing);
      expect(queue.inThread('Call 4'), findsOneWidget);
      expect(queue.inThread('Call 5'), findsNothing);
      expect(queue.inThread('Call 6'), findsNothing);
    },
  );

  testWidgets('Given two earlier closed runs and a later run you opened, '
      'when the earlier runs merge and a reread splits them again, '
      'then the later run stays open and the earlier runs stay closed.', (
    tester,
  ) async {
    final calls = [
      for (var n = 1; n <= 6; n++) queue.bash('call-$n', 'Call $n'),
    ];
    final firstReply = AgentMessage(
      id: 'reply-2',
      at: calls[1].at,
      text: 'Two calls done.',
    );
    final secondReply = AgentMessage(
      id: 'reply-4',
      at: calls[3].at,
      text: 'Four calls done.',
    );
    final page = [
      leave.ask,
      ...calls.take(2),
      firstReply,
      ...calls.skip(2).take(2),
      secondReply,
      ...calls.skip(4),
    ];
    final backend = leave.Restarting(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: page},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.tap(queue.inThread('Call 6'));
    await tester.pump();
    await tester.pump(motionLimit);
    final opened = queue.inThread('Call 5').evaluate().length;

    backend.write(ChatState.search.id, [], gone: [firstReply.id]);
    backend.tell(ChatState.search.id, ThreadChange(gone: [firstReply.id]));
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();
    final openAfterMerge = queue.inThread('Call 5').evaluate().length;
    backend.write(
      ChatState.search.id,
      page,
      gone: [for (final item in page) item.id],
    );
    backend.tell(ChatState.search.id, const ThreadChange(reread: true));
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(opened, 1);
    expect(openAfterMerge, 1);
    expect(queue.inThread('Call 1'), findsNothing);
    expect(queue.inThread('Call 2'), findsOneWidget);
    expect(queue.inThread('Call 3'), findsNothing);
    expect(queue.inThread('Call 4'), findsOneWidget);
    expect(queue.inThread('Call 5'), findsOneWidget);
    expect(queue.inThread('Call 6'), findsOneWidget);
  });
}
