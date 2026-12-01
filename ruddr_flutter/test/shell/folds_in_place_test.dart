import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'history_notice_test.dart' as notice;
import 'queue_test.dart' as queue;

/// What you send Design pages' agent while it works, which waits queued.
const words = 'And the same in dark theme.';

/// Opens Design pages while its agent works, in the window's [frame] if one
/// is given, and queues your message there.
Future<FakeBackend> queueInDesignPages(
  WidgetTester tester, {
  WindowFrame? frame,
}) async {
  final backend = FakeBackend(
    chats: ChatState.chats,
    threads: {
      ChatState.designPages.id: [queue.asked('Draw the Projects view.')],
    },
  );
  await pumpApp(tester, backend: backend, frame: frame);
  await queue.showChat(tester, ChatState.designPages.id);
  backend.write(ChatState.designPages.id, [queue.queued('live:q:1', words)]);
  await deliver(tester);
  await tester.pump(motionLimit);
  return backend;
}

/// Lets Design pages' agent take your queued message.
Future<void> takeQueued(WidgetTester tester, FakeBackend backend) async {
  backend.write(
    ChatState.designPages.id,
    [queue.taken('m:1', words)],
    gone: ['live:q:1'],
  );
  await deliver(tester);
}

/// How tall Queued and Interrupt and send show, as they fold: their own
/// fold.
double queuedShown(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(
            of: queuedLineWords,
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

/// Pumps a frame at a time, at 60 Hz, until Queued and Interrupt and send
/// show half of their [full] height or less, so that a capture catches their
/// fold midway. It stops at motion.md's limit.
Future<void> foldHalfway(WidgetTester tester, double full) async {
  const frame = Duration(milliseconds: 16);
  var folding = Duration.zero;
  while (queuedShown(tester) > full / 2 && folding < motionLimit) {
    await tester.pump(frame);
    folding += frame;
  }
}

/// Where Search's notice of the day Claude deletes its history starts, from
/// the window's top.
double noticeTop(WidgetTester tester) =>
    tester.getTopLeft(find.text(notice.in12Days)).dy;

/// The day 30 days after Nov 18, too far off for the notice.
final dayFarOff = DateTime(2026, 12, 18, 9, 40);

/// Nov 18, twelve days after the page's drawing.
final dayNear = DateTime(2026, 11, 18, 9, 40);

void main() {
  group('Given your message queued in Design pages, under the line of what '
      'its agent does now,', () {
    testWidgets('when the agent takes it, '
        'then Queued starts folding away.', (tester) async {
      final backend = await queueInDesignPages(tester);
      final full = queuedShown(tester);

      await takeQueued(tester, backend);
      await tester.pump(midMotion);

      expect(queuedShown(tester), inExclusiveRange(0, full));
    });

    testWidgets('when the agent takes it, '
        'then within the limit Queued is gone.', (tester) async {
      final backend = await queueInDesignPages(tester);

      await takeQueued(tester, backend);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(queuedLineWords, findsNothing);
    });

    testWidgets('when the agent takes it, '
        'then your message glides up over the line, never jumping.', (
      tester,
    ) async {
      final backend = await queueInDesignPages(tester);
      final before = tester.getRect(messageOf(words)).bottom;

      await takeQueued(tester, backend);
      await tester.pump(midMotion);
      final midway = tester.getRect(messageOf(words)).bottom;
      await tester.pump(motionLimit);
      await tester.pump();
      final after = tester.getRect(messageOf(words)).bottom;

      expect(midway, inExclusiveRange(after, before));
    });

    testWidgets('when the agent takes it, '
        'then within the limit the line ends the thread under it.', (
      tester,
    ) async {
      final backend = await queueInDesignPages(tester);

      await takeQueued(tester, backend);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        tester.getRect(find.byType(LiveLine)).top,
        greaterThan(tester.getRect(messageOf(words)).bottom),
      );
    });
  });

  testWidgets('Given Search\'s thread ending with its notice, '
      'when the day moves 30 days off, '
      'then the notice folds away where it was.', (tester) async {
    final backend = notice.searchExpiring(dayNear);
    await pumpApp(tester, backend: backend);
    await notice.showChat(tester, ChatState.search.id);
    final before = noticeTop(tester);
    final full = notice.noticeHeight(tester, notice.in12Days);

    backend.expire(ChatState.search.id, dayFarOff);
    await deliver(tester);
    await tester.pump(midMotion);
    final foldingTop = noticeTop(tester);
    final foldingHeight = notice.noticeHeight(tester, notice.in12Days);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(foldingTop, moreOrLessEquals(before));
    expect(foldingHeight, inExclusiveRange(0, full));
    expect(find.text(notice.in12Days), findsNothing);
  });

  testWidgets('Given Search\'s thread as its notice opens in, '
      'when the day moves 30 days off before it has opened, '
      'then the notice folds away where it is.', (tester) async {
    final backend = notice.searchExpiring(dayFarOff);
    await pumpApp(tester, backend: backend);
    await notice.showChat(tester, ChatState.search.id);
    backend.expire(ChatState.search.id, dayNear);
    await deliver(tester);
    await tester.pump(midMotion);
    final opening = noticeTop(tester);
    final openingHeight = notice.noticeHeight(tester, notice.in12Days);

    backend.expire(ChatState.search.id, dayFarOff);
    await deliver(tester);
    // Observe it before the fold has ended.
    await tester.pump(midMotion ~/ 2);
    final folding = noticeTop(tester);
    final foldingHeight = notice.noticeHeight(tester, notice.in12Days);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(folding, moreOrLessEquals(opening));
    expect(foldingHeight, inExclusiveRange(0, openingHeight));
    expect(find.text(notice.in12Days), findsNothing);
  });

  testWidgets('Given Search\'s thread whose notice folded away, '
      'when the day comes near again, '
      'then the notice opens in where it ends up.', (tester) async {
    final backend = notice.searchExpiring(dayNear);
    await pumpApp(tester, backend: backend);
    await notice.showChat(tester, ChatState.search.id);
    backend.expire(ChatState.search.id, dayFarOff);
    await deliver(tester);
    await settle(tester);

    backend.expire(ChatState.search.id, dayNear);
    await deliver(tester);
    await tester.pump(midMotion);
    final opening = noticeTop(tester);
    final openingHeight = notice.noticeHeight(tester, notice.in12Days);
    await tester.pump(motionLimit);

    expect(opening, moreOrLessEquals(noticeTop(tester)));
    expect(
      openingHeight,
      inExclusiveRange(0, notice.noticeHeight(tester, notice.in12Days)),
    );
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets("Given an Allow? in Focus's Needs you, "
      'when it is answered, '
      "then Needs you's heading folds away where it was.", (tester) async {
    final backend = FakeBackend(chats: [ChatState.retryFix]);
    await pumpApp(tester, backend: backend);
    await lookThrough(tester, 'Focus');
    final before = tester.getTopLeft(find.text('NEEDS YOU')).dy;

    backend.chats = [ChatState.retryFix.copyWith(approvals: const [])];
    await deliver(tester);
    await tester.pump(midMotion);
    final foldingTop = tester.getTopLeft(find.text('NEEDS YOU')).dy;
    await tester.pump(motionLimit);
    await tester.pump();

    expect(foldingTop, before);
    expect(find.text('NEEDS YOU'), findsNothing);
  });

  testWidgets('Given your message queued in Design pages, in the light theme, '
      'when the agent takes it and the window is captured with Queued half folded, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    final backend = await queueInDesignPages(tester, frame: FakeFrame());
    final full = queuedShown(tester);

    await takeQueued(tester, backend);
    await foldHalfway(tester, full);
    final size = await captureWindow(tester, 'queued-fold-midway.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given your message queued in Design pages, in the dark theme, '
      'when the agent takes it and the window is captured with Queued half folded, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    final backend = await queueInDesignPages(tester, frame: FakeFrame());
    final full = queuedShown(tester);

    await takeQueued(tester, backend);
    await foldHalfway(tester, full);
    final size = await captureWindow(tester, 'queued-fold-midway.dark');

    expect(size, desktopDrawing);
  });
}
