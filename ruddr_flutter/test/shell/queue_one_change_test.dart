import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/thread_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'queue_pairing_test.dart' as pairing;
import 'queue_test.dart' as queue;

void main() {
  group('Given nothing queued in the thread,', () {
    testWidgets(
      'when one change brings a queued message, its taking and its message, '
      'then the thread holds the message alone.',
      (tester) async {
        const words = 'And the same in dark theme.';
        final backend = pairing.QueueStream();
        final container = await pairing.openQueue(tester, backend, []);

        backend.changes.add(
          ThreadChange(
            items: [queue.queued('live:q:1', words), queue.taken('m:1', words)],
            gone: const ['live:q:1'],
          ),
        );
        await tester.pump();

        expect(pairing.idsIn(container), ['m:1']);
      },
    );

    testWidgets(
      'when one change brings its message before the queued message and its taking, '
      'then the thread holds the message alone.',
      (tester) async {
        const words = 'And the same in dark theme.';
        final backend = pairing.QueueStream();
        final container = await pairing.openQueue(tester, backend, []);

        backend.changes.add(
          ThreadChange(
            items: [queue.taken('m:1', words), queue.queued('live:q:1', words)],
            gone: const ['live:q:1'],
          ),
        );
        await tester.pump();

        expect(pairing.idsIn(container), ['m:1']);
      },
    );

    testWidgets(
      'when one change brings a queued message and its taking and its message comes in the next, '
      'then the message takes the queued one\'s place.',
      (tester) async {
        const words = 'And the same in dark theme.';
        final backend = pairing.QueueStream();
        final container = await pairing.openQueue(tester, backend, []);

        backend.changes.add(
          ThreadChange(
            items: [queue.queued('live:q:1', words)],
            gone: const ['live:q:1'],
          ),
        );
        await tester.pump();
        backend.changes.add(ThreadChange(items: [queue.taken('m:1', words)]));
        await tester.pump();

        final thread = container.read(threadProvider(pairing.chat));
        expect(pairing.idsIn(container), ['m:1']);
        expect(thread.fromQueue, {'m:1': 'live:q:1'});
      },
    );

    testWidgets(
      'when one change brings a queued message and its taking and its message doesn\'t come for 2 s, '
      'then the queued message leaves.',
      (tester) async {
        const words = 'And the same in dark theme.';
        final backend = pairing.QueueStream();
        final container = await pairing.openQueue(tester, backend, []);

        backend.changes.add(
          ThreadChange(
            items: [queue.queued('live:q:1', words)],
            gone: const ['live:q:1'],
          ),
        );
        await tester.pump();
        final waiting = pairing.idsIn(container);
        await tester.pump(const Duration(seconds: 2));

        expect(waiting, ['live:q:1']);
        expect(pairing.idsIn(container), isEmpty);
      },
    );
  });

  group('Given Design pages open with nothing queued,', () {
    testWidgets(
      'when one change brings your queued message, its taking and its message, '
      'then the message shows once and nothing stays queued.',
      (tester) async {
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
        await tester.pump(motionLimit);
        await tester.pump();

        expect(queue.inThread(words), findsOneWidget);
        expect(find.textContaining('Queued'), findsNothing);
      },
    );

    testWidgets(
      'when one change brings your queued message, its taking and its message, '
      'then the message opens in where it ends up.',
      (tester) async {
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
        await tester.pump(midMotion);
        final opening = queue.shownOf(tester, words);
        await tester.pump(motionLimit);

        expect(opening, inExclusiveRange(0, queue.shownOf(tester, words)));
      },
    );
  });

  testWidgets(
    'Given your message queued and taken in one change in Design pages in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      const words = 'And the same in dark theme.';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.designPages.id: [queue.asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await queue.showChat(tester, ChatState.designPages.id);
      backend.write(
        ChatState.designPages.id,
        [queue.queued('live:q:1', words), queue.taken('m:1', words)],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'taken-at-once.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given your message queued and taken in one change in Design pages in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      const words = 'And the same in dark theme.';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.designPages.id: [queue.asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await queue.showChat(tester, ChatState.designPages.id);
      backend.write(
        ChatState.designPages.id,
        [queue.queued('live:q:1', words), queue.taken('m:1', words)],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      final size = await captureWindow(tester, 'taken-at-once.dark');

      expect(size, desktopDrawing);
    },
  );
}
