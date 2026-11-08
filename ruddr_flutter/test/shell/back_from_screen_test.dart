import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'queue_test.dart' as queue;
import 'screen_lifecycle_test.dart' as screens;

/// Goes back from the agent's screen to its chat, and lets the thread fade
/// halfway in.
Future<void> backHalfway(WidgetTester tester) async {
  await tester.tap(screens.screenWords('Chat'));
  await tester.pump();
  await tester.pump(midMotion);
}

void main() {
  testWidgets('Given a message that came into Retry fix as you read it, '
      'when you come back to the chat from its agent\'s screen, '
      'then the message is in its place as the thread fades in.', (
    tester,
  ) async {
    const words = 'The push went through.';
    final said = AgentMessage(
      id: 'm:9',
      at: DateTime(2026, 11, 6, 15, 29),
      text: words,
    );
    final backend = FakeBackend(
      chats: [FailedState.blocked],
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.retryFix.id);
    backend.write(ChatState.retryFix.id, [said]);
    await deliver(tester);
    await tester.pump(motionLimit);
    final settled = queue.shownOf(tester, words);
    await screens.showScreen(tester, ChatState.retryFix.id);

    await backHalfway(tester);

    expect(queue.shownOf(tester, words), settled);
  });

  testWidgets(
    'Given a message that came into Retry fix while its agent\'s screen showed, '
    'when you come back to the chat, '
    'then the message is in its place as the thread fades in.',
    (tester) async {
      const words = 'The push went through.';
      final said = AgentMessage(
        id: 'm:9',
        at: DateTime(2026, 11, 6, 15, 29),
        text: words,
      );
      final backend = FakeBackend(
        chats: [FailedState.blocked],
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await screens.showScreen(tester, ChatState.retryFix.id);
      backend.write(ChatState.retryFix.id, [said]);
      await deliver(tester);

      await backHalfway(tester);
      final returning = queue.shownOf(tester, words);
      await tester.pump(motionLimit);

      expect(returning, queue.shownOf(tester, words));
    },
  );

  testWidgets(
    'Given your queued message in Retry fix taken while its agent\'s screen showed, '
    'when you come back to the chat, '
    'then the message is in its place as the thread fades in.',
    (tester) async {
      const queuedWords = 'Push it again once the fix is in.';
      final backend = FakeBackend(
        chats: [FailedState.blocked],
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.retryFix.id);
      backend.write(ChatState.retryFix.id, [
        queue.queued('live:q:1', queuedWords),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);
      await screens.showScreen(tester, ChatState.retryFix.id);
      backend.write(
        ChatState.retryFix.id,
        [queue.taken('m:1', queuedWords)],
        gone: ['live:q:1'],
      );
      await deliver(tester);

      await backHalfway(tester);
      final returning = queue.shownOf(tester, queuedWords);
      await tester.pump(motionLimit);

      expect(returning, queue.shownOf(tester, queuedWords));
    },
  );
}
