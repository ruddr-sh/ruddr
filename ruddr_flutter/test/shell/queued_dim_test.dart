import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/thread_view.dart';
import 'package:command_flutter/src/theme/palette.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'queue_test.dart' as queue;

/// Pumps a frame at a time, at 60 Hz, until [words] has come up halfway from
/// the page's dim to full, so that a capture catches it midway. It stops at
/// motion.md's limit.
Future<void> comeUpHalfway(WidgetTester tester, String words) async {
  const frame = Duration(milliseconds: 16);
  const halfway = (queue.queuedDim + 1) / 2;
  var coming = Duration.zero;
  while (queue.groundColour(tester, words).a < halfway &&
      coming < motionLimit) {
    await tester.pump(frame);
    coming += frame;
  }
}

void main() {
  testWidgets('Given Design pages open while its agent works, '
      'when you send a message, '
      'then it opens in dimmed.', (tester) async {
    const words = 'And the same in dark theme.';
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [queue.asked('Draw the Projects view.')],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.designPages.id);

    await queue.sendFromComposer(tester, words);
    await deliver(tester);
    await tester.pump(midMotion);
    final opening = queue.shownOf(tester, words);
    final ground = queue.groundColour(tester, words);
    await tester.pump(motionLimit);

    expect(opening, inExclusiveRange(0, queue.shownOf(tester, words)));
    expect(ground, queue.dimmed(Palette.light.me));
  });

  group('Given your message queued in Design pages,', () {
    testWidgets('when the chat opens, '
        'then its ground is at the page\'s dim.', (tester) async {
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

      expect(queue.groundColour(tester, words), queue.dimmed(Palette.light.me));
    });

    testWidgets(
      'when the chat opens, '
      'then its words are at the page\'s dim, in the ink of a message the agent has.',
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

        expect(
          queue.wordsColour(tester, words),
          queue.dimmed(Palette.light.ink),
        );
      },
    );

    testWidgets('when the chat opens, '
        'then no edge is drawn around it.', (tester) async {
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

      final bubble = tester.renderObject(
        find.ancestor(
          of: queue.inThread(words),
          matching: find.byType(BubbleView),
        ),
      );
      expect(bubble, paintsExactlyCountTimes(#drawRRect, 1));
      expect(bubble, paintsExactlyCountTimes(#drawDRRect, 0));
      expect(bubble, paintsExactlyCountTimes(#drawPath, 0));
    });

    testWidgets(
      'when the agent takes it, '
      'then midway its ground and words come up together, between the page\'s dim and full.',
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

        backend.write(
          ChatState.designPages.id,
          [queue.taken('m:1', words)],
          gone: ['live:q:1'],
        );
        await deliver(tester);
        await tester.pump(midMotion);

        final ground = queue.groundColour(tester, words).a;
        final ink = queue.wordsColour(tester, words).a;
        expect(ground, inExclusiveRange(queue.queuedDim, 1));
        expect(ink, moreOrLessEquals(ground));
      },
    );

    testWidgets('when the agent takes it, '
        'then within motion.md\'s limit its words are in full.', (
      tester,
    ) async {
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

      backend.write(
        ChatState.designPages.id,
        [queue.taken('m:1', words)],
        gone: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(queue.wordsColour(tester, words), Palette.light.ink);
    });
  });

  testWidgets('Given reduced motion and your message queued in Design pages, '
      'when the agent takes it, '
      'then the next frame shows its words in full.', (tester) async {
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
      [queue.taken('m:1', words)],
      gone: ['live:q:1'],
    );
    await deliver(tester);
    await tester.pump();

    expect(queue.wordsColour(tester, words), Palette.light.ink);
  });

  testWidgets('Given your message queued in Design pages, in the light theme, '
      'when the agent takes it and the window is captured with it halfway up, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    const words = 'And the same in dark theme.';
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          queue.asked('Draw the Projects view.'),
          queue.queued('live:q:1', words),
        ],
      },
    );
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await queue.showChat(tester, ChatState.designPages.id);

    backend.write(
      ChatState.designPages.id,
      [queue.taken('m:1', words)],
      gone: ['live:q:1'],
    );
    await deliver(tester);
    await comeUpHalfway(tester, words);
    final size = await captureWindow(tester, 'queued-coming-up.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given your message queued in Design pages, in the dark theme, '
      'when the agent takes it and the window is captured with it halfway up, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    const words = 'And the same in dark theme.';
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          queue.asked('Draw the Projects view.'),
          queue.queued('live:q:1', words),
        ],
      },
    );
    await pumpApp(tester, backend: backend, frame: FakeFrame());
    await queue.showChat(tester, ChatState.designPages.id);

    backend.write(
      ChatState.designPages.id,
      [queue.taken('m:1', words)],
      gone: ['live:q:1'],
    );
    await deliver(tester);
    await comeUpHalfway(tester, words);
    final size = await captureWindow(tester, 'queued-coming-up.dark');

    expect(size, desktopDrawing);
  });
}
