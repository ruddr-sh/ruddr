import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

class PendingAnswers extends FakeBackend {
  PendingAnswers({super.chats});

  final reply = Completer<void>();

  @override
  Future<void> answer(ChatId chat, Approval approval, {required bool allow}) {
    answered.add((approval.id, allow));
    return reply.future;
  }
}

Finder threadText(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  readsSemantics();

  testWidgets('Given an unanswered Allow? in Retry fix, '
      'when Allow and Deny are tapped before the next frame, '
      'then only the first answer goes to the server.', (tester) async {
    final backend = PendingAnswers(
      chats: FailedState.atRest(FailedState.asking),
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(threadText('Allow'));
    await tester.tap(threadText('Deny'));
    await tester.pump();

    expect(backend.answered, [('push', true)]);
  });

  testWidgets('Given an Allow? whose first answer is still pending, '
      'when you leave Retry fix and return to tap Deny, '
      'then the pending answer is not sent again.', (tester) async {
    final backend = PendingAnswers(
      chats: FailedState.atRest(FailedState.asking),
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(threadText('Allow'));
    await tester.pump();

    await showChat(tester, ChatState.search.id);
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(threadText('Deny'));
    await tester.pump();

    expect(backend.answered, [('push', true)]);
  });

  testWidgets('Given an Allow? whose first answer is still pending, '
      'when you leave Retry fix and return to it, '
      'then its Deny shows as answered, not to be tapped.', (tester) async {
    final backend = PendingAnswers(
      chats: FailedState.atRest(FailedState.asking),
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(threadText('Allow'));
    await tester.pump();

    await showChat(tester, ChatState.search.id);
    await showChat(tester, ChatState.retryFix.id);

    expect(
      tester.getSemantics(threadText('Deny')),
      isSemantics(isButton: true, isEnabled: false),
    );
  });

  testWidgets(
    'Given a dialog whose answer returned before its request left the list, '
    'when you visit its screen and return to tap Deny, '
    'then the answered request is not sent again.',
    (tester) async {
      final backend = PendingAnswers(
        chats: FailedState.atRest(FailedState.blocked),
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);
      await tester.tap(threadText('Allow'));
      backend.reply.complete();
      await tester.pump();

      await tester.tap(threadText('Open screen'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(find.text('Chat'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      await tester.tap(threadText('Deny'));
      await tester.pump();

      expect(backend.answered, [('dialog', true)]);
    },
  );

  testWidgets('Given a hook request that you allowed ten seconds ago, '
      'when a new Claude dialog arrives, '
      'then no line claims that your answer never came.', (tester) async {
    var now = FailedState.askedAt;
    final backend = FakeBackend(chats: [FailedState.asking]);
    await pumpApp(tester, backend: backend, clock: Clock(() => now));
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(threadText('Allow'));
    await deliver(tester);
    await tester.pump(motionLimit);

    now = now.add(const Duration(seconds: 10));
    backend.chats = [
      FailedState.blocked.copyWith(
        approvals: [
          Approval(
            id: 'next-dialog',
            summary: 'git status',
            requestedAt: now,
            kind: ApprovalKind.dialog,
            screen: FailedState.dialog,
          ),
        ],
      ),
    ];
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(threadText('Allowed'), findsOneWidget);
    expect(threadText('Claude showed its own dialog'), findsOneWidget);
    expect(threadText('No answer'), findsNothing);
  });
}
