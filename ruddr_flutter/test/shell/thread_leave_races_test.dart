import 'package:command_flutter/src/model/thread.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'queue_bound_test.dart' as bound;
import 'queue_test.dart' as queue;
import 'thread_leave_test.dart' as leave;

void main() {
  testWidgets(
    'Given a call halfway through folding out of the thread, '
    'when the live tail restores it before the fold ends, '
    'then the call returns once at full height and stays after the old deadline.',
    (tester) async {
      final backend = leave.searchWith([leave.ask, leave.call]);
      await leave.openSearch(tester, backend);
      final full = leave.pieceShown(tester, leave.call.summary!);
      backend.write(ChatState.search.id, const [], gone: [leave.call.id]);
      await deliver(tester);
      await tester.pump(midMotion);

      backend.write(ChatState.search.id, [leave.call]);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(bound.drawnWith(leave.call.summary!), findsOneWidget);
      expect(leave.pieceShown(tester, leave.call.summary!), full);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given a queued bubble whose dequeued message never arrived, '
    'when its two-second wait ends, '
    'then it folds with its foot still while the preceding message glides down.',
    (tester) async {
      await bound.openWithFirstTaken(tester, queued: [bound.words]);
      final foot = queue.bubbleRect(tester, bound.words).bottom;
      final before = leave.topOf(tester, 'Draw the Projects view.');

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(midMotion);
      final foldingFoot = queue.bubbleRect(tester, bound.words).bottom;
      final midway = leave.topOf(tester, 'Draw the Projects view.');
      await tester.pump(motionLimit);
      await tester.pump();
      final after = leave.topOf(tester, 'Draw the Projects view.');

      expect(foldingFoot, moreOrLessEquals(foot));
      expect(midway, inExclusiveRange(before, after));
      expect(bound.drawnWith(bound.words), findsNothing);
    },
  );

  testWidgets('Given two adjacent transcript pieces above a surviving reply, '
      'when both pieces leave in the same stream change, '
      'then they finish folding and the surviving reply stays in place.', (
    tester,
  ) async {
    final backend = leave.searchWith([leave.ask, leave.call, leave.reply]);
    await leave.openSearch(tester, backend);
    final replyTop = leave.topOf(tester, leave.reply.text);
    final fullAsk = leave.pieceShown(tester, leave.ask.text);
    final fullCall = leave.pieceShown(tester, leave.call.summary!);

    backend.write(
      ChatState.search.id,
      const [],
      gone: [leave.ask.id, leave.call.id],
    );
    await deliver(tester);
    await tester.pump(midMotion);
    final askHeight = leave.pieceShown(tester, leave.ask.text);
    final callHeight = leave.pieceShown(tester, leave.call.summary!);
    final during = leave.topOf(tester, leave.reply.text);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(askHeight, inExclusiveRange(0, fullAsk));
    expect(callHeight, inExclusiveRange(0, fullCall));
    expect(during, moreOrLessEquals(replyTop));
    expect(leave.topOf(tester, leave.reply.text), moreOrLessEquals(replyTop));
    expect(bound.drawnWith(leave.ask.text), findsNothing);
    expect(bound.drawnWith(leave.call.summary!), findsNothing);
  });

  testWidgets('Given reduced motion and two runs separated by a reply, '
      'when the reply leaves and the runs join, '
      'then the reply is gone at once and the surviving call is drawn once.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = leave.searchWith([
      leave.ask,
      leave.call,
      leave.reply,
      leave.later,
    ]);
    await leave.openSearch(tester, backend);

    backend.write(ChatState.search.id, const [], gone: [leave.reply.id]);
    await deliver(tester);
    await tester.pump();

    expect(bound.drawnWith(leave.reply.text), findsNothing);
    expect(bound.drawnWith(leave.later.summary!), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Given a call and the reply beneath it both folding out, '
      'when the window closes before either fold ends, '
      'then their callbacks leave no exception or active animation behind.', (
    tester,
  ) async {
    final backend = leave.searchWith([leave.ask, leave.call, leave.reply]);
    await leave.openSearch(tester, backend);
    backend.write(
      ChatState.search.id,
      const [],
      gone: [leave.call.id, leave.reply.id],
    );
    await deliver(tester);
    await tester.pump(midMotion);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(motionLimit);

    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets(
    'Given a run of two calls without a reply between them, '
    'when a reread brings the intervening reply back, '
    'then the split runs and reply each appear once without a widget error.',
    (tester) async {
      final backend = leave.Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [leave.ask, leave.call, leave.later],
        },
      );
      await leave.openSearch(tester, backend);

      backend.write(
        ChatState.search.id,
        [leave.ask, leave.call, leave.reply, leave.later],
        gone: [leave.ask.id, leave.call.id, leave.later.id],
      );
      backend.tell(
        ChatState.search.id,
        const ThreadChange(resync: true, reread: true),
      );
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(bound.drawnWith(leave.call.summary!), findsOneWidget);
      expect(bound.drawnWith(leave.reply.text), findsOneWidget);
      expect(bound.drawnWith(leave.later.summary!), findsOneWidget);
    },
  );
}
