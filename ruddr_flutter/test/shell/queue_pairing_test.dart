import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'queue_test.dart' as queue;

/// A transcript stream independent of its history pages, of a chat the
/// server lists with no history yet.
class QueueStream extends FakeBackend {
  QueueStream() : super(threads: const {chat: []});

  final changes = StreamController<ThreadChange>.broadcast();

  @override
  Stream<ThreadChange> watchThread(ChatId chat) => changes.stream;
}

const chat = ChatId(2);
const words = 'And the same in dark theme.';

/// Opens the thread and delivers [queued] from its live tail.
Future<ProviderContainer> openQueue(
  WidgetTester tester,
  QueueStream backend,
  List<YourMessage> queued,
) async {
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  addTearDown(backend.changes.close);
  container.listen(threadProvider(chat), (_, _) {});
  await tester.pump();
  backend.changes.add(ThreadChange(items: queued));
  await tester.pump();
  return container;
}

List<String> idsIn(ProviderContainer container) => [
  for (final item in container.read(threadProvider(chat)).items) item.id,
];

void main() {
  testWidgets('Given a dequeued message whose transcript line has not arrived, '
      'when the wait reaches just before and then exactly two seconds, '
      'then the queue entry stays until the deadline and leaves at it.', (
    tester,
  ) async {
    final backend = QueueStream();
    final container = await openQueue(tester, backend, [
      queue.queued('live:q:1', words),
    ]);
    backend.changes.add(const ThreadChange(gone: ['live:q:1']));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 1999));
    final before = idsIn(container);
    await tester.pump(const Duration(milliseconds: 1));
    final atDeadline = idsIn(container);

    expect(before, ['live:q:1']);
    expect(atDeadline, isEmpty);
  });

  testWidgets('Given two identical queued messages dequeued together, '
      'when their transcript lines arrive separately before two seconds, '
      'then each line takes one queue entry in order without opening anew.', (
    tester,
  ) async {
    final backend = QueueStream();
    final container = await openQueue(tester, backend, [
      queue.queued('live:q:1', words),
      queue.queued('live:q:2', words),
    ]);
    backend.changes.add(const ThreadChange(gone: ['live:q:1', 'live:q:2']));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 1900));
    backend.changes.add(ThreadChange(items: [queue.taken('m1', words)]));
    await tester.pump();
    backend.changes.add(ThreadChange(items: [queue.taken('m2', words)]));
    await tester.pump();
    final result = container.read(threadProvider(chat));

    expect(result.items.map((item) => item.id), ['m1', 'm2']);
    expect(result.fromQueue, {'m1': 'live:q:1', 'm2': 'live:q:2'});
    expect(result.taken, isEmpty);
    expect(result.arrived.intersection({'m1', 'm2'}), isEmpty);
  });

  testWidgets('Given a dequeued message still waiting for its transcript line, '
      'when its removal is repeated one second later, '
      'then it still leaves two seconds after the original dequeue.', (
    tester,
  ) async {
    final backend = QueueStream();
    final container = await openQueue(tester, backend, [
      queue.queued('live:q:1', words),
    ]);
    backend.changes.add(const ThreadChange(gone: ['live:q:1']));
    await tester.pump();

    await tester.pump(const Duration(seconds: 1));
    backend.changes.add(const ThreadChange(gone: ['live:q:1']));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(idsIn(container), isEmpty);
  });

  testWidgets(
    'Given two messages dequeued one second apart without transcript lines, '
    'when each reaches its two-second deadline, '
    'then each leaves at its own deadline.',
    (tester) async {
      final backend = QueueStream();
      final container = await openQueue(tester, backend, [
        queue.queued('live:q:1', words),
        queue.queued('live:q:2', 'Then the phone width.'),
      ]);
      backend.changes.add(const ThreadChange(gone: ['live:q:1']));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      backend.changes.add(const ThreadChange(gone: ['live:q:2']));
      await tester.pump();

      await tester.pump(const Duration(seconds: 1));
      final afterFirst = idsIn(container);
      await tester.pump(const Duration(seconds: 1));
      final afterSecond = idsIn(container);

      expect(afterFirst, ['live:q:2']);
      expect(afterSecond, isEmpty);
    },
  );

  testWidgets('Given a dequeued message waiting for its transcript line, '
      'when a resync restores it to the queue before the old deadline passes, '
      'then that old wait cannot remove the restored message.', (tester) async {
    final backend = QueueStream();
    final message = queue.queued('live:q:1', words);
    final container = await openQueue(tester, backend, [message]);
    backend.changes.add(const ThreadChange(gone: ['live:q:1']));
    await tester.pump();

    await tester.pump(const Duration(seconds: 1));
    backend.changes.add(ThreadChange(resync: true, items: [message]));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(idsIn(container), ['live:q:1']);
    expect(container.read(threadProvider(chat)).taken, isEmpty);
  });

  testWidgets(
    'Given a resync that restores a dequeued message to the queue, '
    'when it is dequeued again, '
    'then its new wait lasts two seconds independently of the cancelled wait.',
    (tester) async {
      final backend = QueueStream();
      final message = queue.queued('live:q:1', words);
      final container = await openQueue(tester, backend, [message]);
      backend.changes.add(const ThreadChange(gone: ['live:q:1']));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      backend.changes.add(ThreadChange(resync: true, items: [message]));
      await tester.pump();

      backend.changes.add(const ThreadChange(gone: ['live:q:1']));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final atOldDeadline = idsIn(container);
      await tester.pump(const Duration(seconds: 1));
      final atNewDeadline = idsIn(container);

      expect(atOldDeadline, ['live:q:1']);
      expect(atNewDeadline, isEmpty);
    },
  );

  testWidgets('Given your queued message and its message both in the thread, '
      'when a change brings that message again and takes the queued one, '
      'then the message keeps its own place and the queued one goes.', (
    tester,
  ) async {
    final backend = QueueStream();
    final message = queue.taken('m:1', words);
    final container = await openQueue(tester, backend, [
      message,
      queue.queued('live:q:1', words),
    ]);

    backend.changes.add(
      ThreadChange(items: [message], gone: const ['live:q:1']),
    );
    await tester.pump();

    expect(idsIn(container), ['m:1']);
    expect(container.read(threadProvider(chat)).fromQueue, isEmpty);
  });

  testWidgets('Given the newest page holds your message, '
      'when the live tail brings its queued copy, its taking and that message, '
      'then the message stays the page\'s, which doesn\'t open in.', (
    tester,
  ) async {
    final message = queue.taken('m:1', words);
    final backend = FakeBackend(
      threads: {
        chat: [message],
      },
    );
    final container = ProviderContainer.test(
      overrides: [backendProvider.overrideWithValue(backend)],
    );
    container.listen(threadProvider(chat), (_, _) {});
    await tester.pump();

    backend.write(
      chat,
      [queue.queued('live:q:1', words), message],
      gone: ['live:q:1'],
    );
    await tester.pump();

    expect(
      container.read(threadProvider(chat)).arrived,
      isNot(contains('m:1')),
    );
  });
}
