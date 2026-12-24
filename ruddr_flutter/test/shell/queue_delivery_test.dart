import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'queue_pairing_test.dart' as pairing;
import 'queue_test.dart' as queue;
import 'thread_view_test.dart' as thread;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

void main() {
  testWidgets(
    'Given two identical queued messages, '
    'when a change takes both and repeats the first message before bringing the second, '
    'then each distinct message takes only its own queued place.',
    (tester) async {
      const words = 'And the same in dark theme.';
      final backend = pairing.QueueStream();
      final container = await pairing.openQueue(tester, backend, [
        queue.queued('live:q:1', words),
        queue.queued('live:q:2', words),
      ]);
      final first = queue.taken('m:1', words);

      backend.changes.add(
        ThreadChange(
          items: [first, first, queue.taken('m:2', words)],
          gone: const ['live:q:1', 'live:q:2'],
        ),
      );
      await tester.pump();
      final result = container.read(threadProvider(pairing.chat));

      expect(result.items.map((item) => item.id), ['m:1', 'm:2']);
      expect(result.fromQueue, {'m:1': 'live:q:1', 'm:2': 'live:q:2'});
      expect(result.arrived.intersection({'m:1', 'm:2'}), isEmpty);
    },
  );

  testWidgets(
    'Given two identical dequeued messages with only the first transcript line received, '
    'when that line repeats before the second arrives, '
    'then the second queued place waits under it (A514) for its own line, which takes that place.',
    (tester) async {
      const words = 'And the same in dark theme.';
      final backend = pairing.QueueStream();
      final container = await pairing.openQueue(tester, backend, [
        queue.queued('live:q:1', words),
        queue.queued('live:q:2', words),
      ]);
      final first = queue.taken('m:1', words);
      backend.changes.add(
        ThreadChange(items: [first], gone: const ['live:q:1', 'live:q:2']),
      );
      await tester.pump();

      backend.changes.add(ThreadChange(items: [first]));
      await tester.pump();
      final repeated = container.read(threadProvider(pairing.chat));
      backend.changes.add(ThreadChange(items: [queue.taken('m:2', words)]));
      await tester.pump();
      final result = container.read(threadProvider(pairing.chat));

      expect(repeated.items.map((item) => item.id), ['m:1', 'live:q:2']);
      expect(repeated.taken, {'live:q:2': words});
      expect(result.fromQueue, {'m:1': 'live:q:1', 'm:2': 'live:q:2'});
      expect(result.taken, isEmpty);
    },
  );

  testWidgets(
    'Given a long thread scrolled up with a newly queued message not yet shown, '
    'when the agent takes that message while you keep reading, '
    'then what is in view stays where it is.',
    (tester) async {
      const words = 'And the same in dark theme.';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: thread.messages(40)},
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      await tester.drag(find.byType(ThreadView), const Offset(0, 1300));
      await settle(tester);
      backend.write(ChatState.search.id, [queue.queued('live:q:1', words)]);
      await deliver(tester);
      await settle(tester);
      final before = thread.bubbleRect(tester, 'Message 20');

      backend.write(
        ChatState.search.id,
        [queue.taken('m:1', words)],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await settle(tester);

      expect(thread.bubbleRect(tester, 'Message 20'), before);
    },
  );

  testWidgets(
    'Given an unseen queued message taken while you read further up the thread, '
    'when you return to the end, '
    'then its message opens in and settles there once.',
    (tester) async {
      const words = 'And the same in dark theme.';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: thread.messages(40)},
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      await tester.drag(find.byType(ThreadView), const Offset(0, 900));
      await settle(tester);
      backend.write(ChatState.search.id, [queue.queued('live:q:1', words)]);
      await deliver(tester);
      backend.write(
        ChatState.search.id,
        [queue.taken('m:1', words)],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await settle(tester);

      thread.jumpToEnd(tester);
      await tester.pump();
      await tester.pump(midMotion);
      final opening = queue.shownOf(tester, words);
      await settle(tester);
      final full = queue.shownOf(tester, words);

      expect(opening, inExclusiveRange(0, full));
      expect(queue.inThread(words), findsOneWidget);
      expect(find.textContaining('Queued'), findsNothing);
    },
  );
}
