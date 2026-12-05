import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/focus.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'attention_test.dart' as attention;
import 'card_place_test.dart' as card;
import 'live_line_test.dart' show clickLiveLine, inRun;
import 'needs_you_test.dart' as needs;
import 'queue_test.dart' as queue;
import 'thread_leave_test.dart' as leaves;
import 'thread_view_test.dart' as thread;

/// Your message to Search's agent, after its reply.
final yours = YourMessage(
  id: 'search-8',
  at: DateTime(2026, 11, 6, 14, 31),
  text: 'B it is.',
);

/// Opens Search's thread as the page draws it, in the window's [frame] if
/// one is given.
Future<FakeBackend> openSearch(
  WidgetTester tester, {
  WindowFrame? frame,
}) async {
  final backend = FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: ChatState.searchThread},
  );
  await pumpApp(tester, backend: backend, frame: frame);
  await queue.showChat(tester, ChatState.search.id);
  return backend;
}

/// Where [text] starts in the open chat's thread, from the window's top.
double topOf(WidgetTester tester, String text) =>
    tester.getTopLeft(queue.inThread(text)).dy;

/// How far the piece of the thread that holds [text] has opened, from 0 to
/// 1: its own fold, the outermost in the thread, while it is drawn at no
/// height too.
double pieceOpened(WidgetTester tester, String text) => tester
    .widget<SizeTransition>(
      find
          .ancestor(
            of: find.descendant(
              of: find.byType(ThreadView),
              matching: find.text(text, skipOffstage: false),
              skipOffstage: false,
            ),
            matching: find.bySubtype<SizeTransition>(skipOffstage: false),
          )
          .last,
    )
    .sizeFactor
    .value;

/// Pumps a frame at a time, at 60 Hz, until the piece that holds [text] has
/// opened halfway, so that a capture catches it midway. It stops at
/// motion.md's limit.
Future<void> openHalfway(WidgetTester tester, String text) async {
  const frame = Duration(milliseconds: 16);
  var opening = Duration.zero;
  while (pieceOpened(tester, text) < .5 && opening < motionLimit) {
    await tester.pump(frame);
    opening += frame;
  }
}

void main() {
  testWidgets('Given Search\'s thread open, '
      'when your message arrives, '
      'then it opens in where it ends up.', (tester) async {
    final backend = await openSearch(tester);

    backend.write(ChatState.search.id, [yours]);
    await deliver(tester);
    await tester.pump(midMotion);
    final opening = topOf(tester, yours.text);
    final shown = thread.shownOf(tester, yours.text);
    await tester.pump(motionLimit);

    expect(opening, moreOrLessEquals(topOf(tester, yours.text)));
    expect(shown, inExclusiveRange(0, thread.shownOf(tester, yours.text)));
    expect(thread.threadMoves(tester), isFalse);
  });

  testWidgets('Given Search\'s thread open, '
      'when another block of the agent\'s reply arrives, '
      'then the block opens in where it ends up.', (tester) async {
    final backend = await openSearch(tester);
    const block = 'Both are in the page.';
    final before = thread.bubbleRect(tester, ChatState.searchReply);

    backend.write(ChatState.search.id, [
      AgentMessage(
        id: 'search-8',
        at: DateTime(2026, 11, 6, 14, 30),
        messageId: 'search-reply',
        text: block,
      ),
    ]);
    await deliver(tester);
    await tester.pump(midMotion);
    final opening = topOf(tester, block);
    final during = thread.bubbleRect(tester, block);
    await tester.pump(motionLimit);
    final after = thread.bubbleRect(tester, block);

    expect(opening, moreOrLessEquals(topOf(tester, block)));
    expect(during.height, inExclusiveRange(before.height, after.height));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given Retry fix open while its hook\'s Allow? waits, '
      'when the call it asks about comes after its card, '
      'then the call opens in where it ends up, above the card.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await attention.showChat(tester, ChatState.retryFix.id);

    backend.write(ChatState.retryFix.id, [card.pushCall]);
    backend.chats = FailedState.atRest(
      FailedState.asking.copyWith(latestAt: card.pushCall.at),
    );
    await deliver(tester);
    await tester.pump(midMotion);
    final opening = topOf(tester, card.pushCall.summary!);
    final shown = leaves.pieceShown(tester, card.pushCall.summary!);
    await tester.pump(motionLimit);

    expect(opening, moreOrLessEquals(topOf(tester, card.pushCall.summary!)));
    expect(
      shown,
      inExclusiveRange(0, leaves.pieceShown(tester, card.pushCall.summary!)),
    );
    expect(thread.threadMoves(tester), isFalse);
  });

  testWidgets(
    'Given an agent at work whose run of four calls ends the thread, opened from the line of what it does now, '
    'when a call arrives, '
    'then its line opens in where it ends up.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.asked('Draw the Projects view.'),
            queue.bash('ls', 'cmdr agent ls'),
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
      final opening = tester.getTopLeft(inRun(command)).dy;
      final shown = thread.shownOf(tester, command, where: inRun);
      await tester.pump(motionLimit);

      expect(opening, moreOrLessEquals(tester.getTopLeft(inRun(command)).dy));
      expect(
        shown,
        inExclusiveRange(0, thread.shownOf(tester, command, where: inRun)),
      );
      expect(thread.threadMoves(tester), isFalse);
    },
  );

  testWidgets('Given Retry fix\'s Allow? alone in Focus\'s Needs you, '
      'when Search asks an Allow? too, '
      'then its row opens in from its top, where it ends up.', (tester) async {
    final searchTests = Approval(
      id: 'tests',
      summary: 'flutter test',
      requestedAt: DateTime(2026, 11, 6, 14, 20),
    );
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await lookThrough(tester, 'Focus');

    backend.chats = [
      for (final chat in ChatState.atRest)
        chat.id == ChatState.search.id
            ? needs.asking(ChatState.search, searchTests)
            : chat,
    ];
    await deliver(tester);
    await tester.pump(midMotion);
    const line = 'Allow? · flutter test';
    final opening = tester.getTopLeft(find.text(line)).dy;
    final shown = needs.shownOf(tester, 'Search');
    await tester.pump(motionLimit);

    expect(opening, tester.getTopLeft(find.text(line)).dy);
    expect(shown, inExclusiveRange(0, needs.shownOf(tester, 'Search')));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given Search\'s thread open, in the light theme, '
      'when your message arrives and the window is captured with it half open, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    final backend = await openSearch(tester, frame: FakeFrame());

    backend.write(ChatState.search.id, [yours]);
    await deliver(tester);
    await openHalfway(tester, yours.text);
    final size = await captureWindow(tester, 'arrival-midway.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search\'s thread open, in the dark theme, '
      'when your message arrives and the window is captured with it half open, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    final backend = await openSearch(tester, frame: FakeFrame());

    backend.write(ChatState.search.id, [yours]);
    await deliver(tester);
    await openHalfway(tester, yours.text);
    final size = await captureWindow(tester, 'arrival-midway.dark');

    expect(size, desktopDrawing);
  });
}
