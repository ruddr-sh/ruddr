import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'live_line_test.dart' show clickLiveLine, inRun;
import 'opens_in_place_test.dart' as arrival;
import 'queue_test.dart' as queue;
import 'thread_view_test.dart' as thread;

void main() {
  testWidgets(
    'Given a working agent whose run has one call at the thread end, opened from the line of what it does now, '
    'when its second call arrives and the run gains its frame, '
    'then the new line opens where it ends up with its foot fixed.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.asked('Draw the Projects view.'),
            queue.bash('list', 'cmdr agent ls'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);
      await clickLiveLine(tester);
      const command = 'cmdr agent start prototyper';

      backend.write(ChatState.designPages.id, [queue.bash('start', command)]);
      await deliver(tester);
      await tester.pump(midMotion);
      final opening = tester.getRect(inRun(command));
      final shown = thread.shownOf(tester, command, where: inRun);
      await tester.pump(motionLimit);
      final settled = tester.getRect(inRun(command));

      expect(
        shown,
        inExclusiveRange(0, thread.shownOf(tester, command, where: inRun)),
      );
      expect(opening.bottom, moreOrLessEquals(settled.bottom));
      expect(thread.threadMoves(tester), isFalse);
    },
  );

  testWidgets('Given a resting run of two calls at the thread end, '
      'when you open it from its last line, '
      'then the earlier line opens where it ends up with its foot fixed.', (
    tester,
  ) async {
    const earlier = 'cmdr agent ls';
    const latest = 'cmdr agent start prototyper';
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {
        ChatState.search.id: [
          queue.asked('Draw the Projects view.'),
          queue.bash('list', earlier),
          queue.bash('start', latest),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);

    await tester.tap(queue.inThread(latest));
    await tester.pump();
    await tester.pump(midMotion);
    final opening = tester.getRect(queue.inThread(earlier));
    final shown = thread.shownOf(tester, earlier);
    await tester.pump(motionLimit);
    final settled = tester.getRect(queue.inThread(earlier));

    expect(shown, inExclusiveRange(0, thread.shownOf(tester, earlier)));
    expect(opening.bottom, moreOrLessEquals(settled.bottom));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given an expanded resting run of two calls at the thread end, '
      'when you close it from its last line, '
      'then the earlier line folds at the same foot and disappears.', (
    tester,
  ) async {
    const earlier = 'cmdr agent ls';
    const latest = 'cmdr agent start prototyper';
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {
        ChatState.search.id: [
          queue.asked('Draw the Projects view.'),
          queue.bash('list', earlier),
          queue.bash('start', latest),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    await tester.tap(queue.inThread(latest));
    await tester.pump();
    await tester.pump(motionLimit);
    final before = tester.getRect(queue.inThread(earlier));
    final full = thread.shownOf(tester, earlier);

    await tester.tap(queue.inThread(latest));
    await tester.pump();
    await tester.pump(midMotion);
    final closing = tester.getRect(queue.inThread(earlier));
    final shown = thread.shownOf(tester, earlier);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(shown, inExclusiveRange(0, full));
    expect(closing.bottom, moreOrLessEquals(before.bottom));
    expect(queue.inThread(earlier), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given a fifth call still opening in a working run opened from the line of what the agent does now, '
    'when the live tail takes it away before it has opened, '
    'then it shrinks at the same foot and disappears within the motion limit.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.asked('Draw the Projects view.'),
            queue.bash('list', 'cmdr agent ls'),
            queue.bash('start', 'cmdr agent start prototyper'),
            queue.bash('send', 'cmdr agent send prototyper'),
            queue.bash('status', 'cmdr agent status prototyper'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);
      await clickLiveLine(tester);
      const command = 'cmdr agent capture prototyper';
      backend.write(ChatState.designPages.id, [queue.bash('capture', command)]);
      await deliver(tester);
      await tester.pump(midMotion);
      final opening = tester.getRect(inRun(command));
      final openingHeight = thread.shownOf(tester, command, where: inRun);

      backend.write(ChatState.designPages.id, const [], gone: ['capture']);
      await deliver(tester);
      await tester.pump(midMotion ~/ 2);
      final closing = tester.getRect(inRun(command));
      final closingHeight = thread.shownOf(tester, command, where: inRun);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(closingHeight, inExclusiveRange(0, openingHeight));
      expect(closing.bottom, moreOrLessEquals(opening.bottom));
      expect(queue.inThread(command), findsNothing);
      expect(thread.threadMoves(tester), isFalse);
    },
  );

  testWidgets('Given reduced motion and the agent reply in Search open, '
      'when another block joins the reply, '
      'then the whole block is visible immediately with no animation.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = await arrival.openSearch(tester);
    final before = thread.bubbleRect(tester, ChatState.searchReply);
    const block = 'Both are in the page.';

    backend.write(ChatState.search.id, [
      AgentMessage(
        id: 'search-8',
        at: DateTime(2026, 11, 6, 14, 30),
        messageId: 'search-reply',
        text: block,
      ),
    ]);
    await deliver(tester);
    final after = thread.bubbleRect(tester, block);
    final paragraph = tester.getRect(queue.inThread(block));

    expect(after.height, greaterThan(before.height));
    expect(paragraph.top, greaterThan(after.top));
    // On the page, the agent's words end where its message does.
    expect(paragraph.bottom, lessThanOrEqualTo(after.bottom));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
