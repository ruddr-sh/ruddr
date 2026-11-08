import 'package:command_flutter/src/backend/backend.dart';
import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/thread_state.dart';
import 'package:command_flutter/src/theme/palette.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'queue_pairing_test.dart' as pairing;
import 'queue_test.dart' as queue;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

void main() {
  testWidgets(
    'Given a queued message with Interrupt and send in Design pages, '
    'when you tap it and one change takes that message and a newly queued message, '
    'then the drawn bubble comes up as Queued folds and the unseen message opens in.',
    (tester) async {
      const words = 'And the same in dark theme.';
      const nextWords = 'Check the empty state too.';
      final backend = queue.SlowStops(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.asked('Draw the Projects view.'),
            queue.queued('live:q:1', words),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);
      final line = find
          .ancestor(
            of: find.text('Interrupt and send'),
            matching: find.byType(SizeTransition),
          )
          .first;
      final before = tester.getSize(line).height;

      await tester.tap(find.text('Interrupt and send'));
      backend.write(
        ChatState.designPages.id,
        [
          queue.queued('live:q:2', nextWords),
          queue.taken('m:1', words),
          queue.taken('m:2', nextWords),
        ],
        gone: ['live:q:1', 'live:q:2'],
      );
      await deliver(tester);
      await tester.pump(midMotion);
      final folding = tester.getSize(line).height;
      final filling = queue.groundColour(tester, words).a;
      final opening = queue.shownOf(tester, nextWords);
      await tester.pump(motionLimit);
      final full = queue.shownOf(tester, nextWords);

      expect(backend.interrupted, [ChatState.designPages.id]);
      expect(folding, inExclusiveRange(0, before));
      expect(filling, inExclusiveRange(0, Palette.light.me.a));
      expect(opening, inExclusiveRange(0, full));
      expect(queue.inThread(words), findsOneWidget);
      expect(queue.inThread(nextWords), findsOneWidget);
      expect(queue.groundColour(tester, words), Palette.light.me);
      expect(queue.groundColour(tester, nextWords), Palette.light.me);
      expect(find.textContaining('Queued'), findsNothing);
    },
  );

  testWidgets('Given reduced motion and nothing queued in Design pages, '
      'when one change brings an enqueue and its removal and message, '
      'then the next frame shows only the full message with no animation.', (
    tester,
  ) async {
    setReducedMotion(tester);
    const words = 'And the same in dark theme.';
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {
        ChatState.designPages.id: [queue.asked('Draw the Projects view.')],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.designPages.id);

    backend.write(
      ChatState.designPages.id,
      [queue.queued('live:q:1', words), queue.taken('m:1', words)],
      gone: ['live:q:1'],
    );
    await deliver(tester);
    await tester.pump();

    expect(queue.inThread(words), findsOneWidget);
    expect(find.textContaining('Queued'), findsNothing);
    expect(queue.groundColour(tester, words), Palette.light.me);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given the newest page already holds the taken message, '
    'when the live tail brings its queued copy and its taking with that message, '
    'then only the taken message remains and no pairing wait is started.',
    (tester) async {
      const words = 'And the same in dark theme.';
      final message = queue.taken('m:1', words);
      final backend = FakeBackend(
        threads: {
          pairing.chat: [message],
        },
      );
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      container.listen(threadProvider(pairing.chat), (_, _) {});
      await tester.pump();

      backend.write(
        pairing.chat,
        [queue.queued('live:q:1', words), message],
        gone: ['live:q:1'],
      );
      await tester.pump();
      final result = container.read(threadProvider(pairing.chat));
      await tester.pump(const Duration(seconds: 2));

      expect(result.items.map((item) => item.id), ['m:1']);
      expect(result.taken, isEmpty);
    },
  );

  testWidgets('Given a taken message from a prior live change, '
      'when that same change repeats its enqueue and removal and message, '
      'then no queued copy comes back.', (tester) async {
    const words = 'And the same in dark theme.';
    final backend = pairing.QueueStream();
    final container = await pairing.openQueue(tester, backend, []);
    final change = ThreadChange(
      items: [queue.queued('live:q:1', words), queue.taken('m:1', words)],
      gone: const ['live:q:1'],
    );
    backend.changes.add(change);
    await tester.pump();

    backend.changes.add(change);
    await tester.pump();
    final result = container.read(threadProvider(pairing.chat));
    await tester.pump(const Duration(seconds: 2));

    expect(result.items.map((item) => item.id), ['m:1']);
    expect(result.taken, isEmpty);
  });

  testWidgets(
    'Given one queued message already held and a second with identical words, '
    'when a change takes both and brings the second queue copy after their messages, '
    'then each message stays once with only the earlier queue entry keeping its identity.',
    (tester) async {
      const words = 'And the same in dark theme.';
      final backend = pairing.QueueStream();
      final container = await pairing.openQueue(tester, backend, [
        queue.queued('live:q:1', words),
      ]);

      backend.changes.add(
        ThreadChange(
          items: [
            queue.taken('m:1', words),
            queue.taken('m:2', words),
            queue.queued('live:q:2', words),
          ],
          gone: const ['live:q:1', 'live:q:2'],
        ),
      );
      await tester.pump();
      final result = container.read(threadProvider(pairing.chat));

      expect(result.items.map((item) => item.id), ['m:1', 'm:2']);
      expect(result.fromQueue, {'m:1': 'live:q:1'});
      expect(result.arrived, contains('m:2'));
      expect(result.taken, isEmpty);
    },
  );

  testWidgets('Given Design pages has nothing queued, '
      'when the enqueue and taken message arrive in separate changes before any frame draws the queue, '
      'then the taken message opens in as a new bubble.', (tester) async {
    const words = 'And the same in dark theme.';
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {
        ChatState.designPages.id: [queue.asked('Draw the Projects view.')],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.designPages.id);

    backend.write(ChatState.designPages.id, [queue.queued('live:q:1', words)]);
    await tester.idle();
    backend.write(
      ChatState.designPages.id,
      [queue.taken('m:1', words)],
      gone: ['live:q:1'],
    );
    await tester.idle();
    await tester.pump();
    await tester.pump(midMotion);
    final opening = queue.shownOf(tester, words);
    await tester.pump(motionLimit);
    final full = queue.shownOf(tester, words);

    expect(opening, inExclusiveRange(0, full));
    expect(queue.inThread(words), findsOneWidget);
    expect(find.textContaining('Queued'), findsNothing);
  });

  testWidgets(
    'Given a drawn queued message in Design pages, '
    'when its removal and message come with the queued copy after that message, '
    'then Queued folds away while the same bubble comes up to full.',
    (tester) async {
      const words = 'And the same in dark theme.';
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.asked('Draw the Projects view.'),
            queue.queued('live:q:1', words),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);
      final line = find
          .ancestor(
            of: find.text('Interrupt and send'),
            matching: find.byType(SizeTransition),
          )
          .first;
      final before = tester.getSize(line).height;

      backend.write(
        ChatState.designPages.id,
        [queue.taken('m:1', words), queue.queued('live:q:1', words)],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(midMotion);
      final folding = tester.getSize(line).height;
      final filling = queue.groundColour(tester, words).a;
      await tester.pump(motionLimit);

      expect(folding, inExclusiveRange(0, before));
      expect(filling, inExclusiveRange(0, Palette.light.me.a));
      expect(queue.groundColour(tester, words), Palette.light.me);
      expect(find.textContaining('Queued'), findsNothing);
      expect(queue.inThread(words), findsOneWidget);
    },
  );

  testWidgets(
    'Given reduced motion and a drawn queued message, '
    'when its copy and removal and message arrive together with an interrupt key line, '
    'then the next frame has one full bubble and the key line without Queued.',
    (tester) async {
      const words = 'And the same in dark theme.';
      setReducedMotion(tester);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.asked('Draw the Projects view.'),
            queue.queued('live:q:1', words),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);

      backend.write(
        ChatState.designPages.id,
        [
          Notice(
            id: 'live:key:1',
            at: ChatState.drawnAt,
            text: 'You pressed Esc',
            live: true,
          ),
          queue.queued('live:q:1', words),
          queue.taken('m:1', words),
        ],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump();

      expect(queue.inThread(words), findsOneWidget);
      expect(queue.inThread('You pressed Esc'), findsOneWidget);
      expect(find.textContaining('Queued'), findsNothing);
      expect(queue.groundColour(tester, words), Palette.light.me);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );
}
