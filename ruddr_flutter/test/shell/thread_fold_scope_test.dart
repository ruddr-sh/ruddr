import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'attention_test.dart' as attention;
import 'queue_test.dart' as queue;

/// The fold directly holding the thread content found by [content].
Finder foldOf(Finder content) =>
    find.ancestor(of: content, matching: find.byType(Fold)).first;

/// The fold of the thread's piece holding [content], in which the piece
/// opens in and folds away whole.
Finder pieceOf(Finder content) =>
    find.ancestor(of: content, matching: find.byType(FoldTransition)).first;

void main() {
  testWidgets(
    'Given an open hook Allow? card in the thread, '
    'when you allow it and its information line opens beneath it, '
    'then the card keeps its content against its shrinking foot and settles into the line.',
    (tester) async {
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
      final allow = attention.inThread('Allow');
      final fold = pieceOf(allow);
      final full = tester.getSize(fold).height;
      final before = tester.getRect(allow).bottom - tester.getRect(fold).bottom;

      await tester.tap(allow);
      await deliver(tester);
      await tester.pump(midMotion);
      final folding = tester.getSize(fold).height;
      final during = tester.getRect(allow).bottom - tester.getRect(fold).bottom;
      await tester.pump(motionLimit);
      await tester.pump();

      expect(folding, inExclusiveRange(0, full));
      expect(during, moreOrLessEquals(before));
      expect(allow, findsNothing);
      expect(attention.inThread('Allowed'), findsOneWidget);
    },
  );

  testWidgets(
    'Given an expanded message from another agent in the thread above a reply, '
    'when you close the message, '
    'then it folds away with its foot fixed and the reply stays where it was.',
    (tester) async {
      final message = ChatState.reviewerReport.text;
      const reply = 'Both layouts are ready.';
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [
            queue.asked('Draw the empty state.'),
            ChatState.reviewerReport,
            AgentMessage(
              id: 'reply',
              at: DateTime(2026, 11, 6, 14, 13),
              text: reply,
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.search.id);
      await tester.tap(queue.inThread('From reviewer'));
      await tester.pump();
      await tester.pump(motionLimit);
      final content = queue.inThread(message);
      final fold = foldOf(content);
      final full = tester.getSize(fold).height;
      final foot = tester.getRect(content).bottom;
      final replyBefore = tester.getRect(queue.inThread(reply));

      await tester.tap(queue.inThread('From reviewer'));
      await tester.pump();
      await tester.pump(midMotion);
      final folding = tester.getSize(fold).height;
      final foldingFoot = tester.getRect(content).bottom;
      final replyDuring = tester.getRect(queue.inThread(reply));
      await tester.pump(motionLimit);
      await tester.pump();

      expect(folding, inExclusiveRange(0, full));
      expect(foldingFoot, moreOrLessEquals(foot));
      expect(replyDuring, replyBefore);
      expect(content, findsNothing);
      expect(tester.getRect(queue.inThread(reply)), replyBefore);
    },
  );
}
