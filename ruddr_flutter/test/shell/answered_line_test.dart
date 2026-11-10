import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import 'attention_test.dart' as attention;
import 'card_place_test.dart' as card;

/// Retry fix's Allow?, which its hook asked at 14:30 to run the push.
final push = FailedState.asking.approvals.single;

/// A Bash call Retry fix's agent made before its hook's Allow? came, which
/// Retry fix's row hasn't heard of.
final testCall = ToolCall(
  id: 'test-call',
  at: DateTime(2026, 11, 6, 14, 29, 30),
  name: 'Bash',
  summary: 'Run the sync tests once more',
);

/// Starts the app on Retry fix's [thread], with its row's latest line at
/// [latestAt] while its hook's Allow? waits, and opens Search, so that Retry
/// fix's thread is never open.
Future<FakeBackend> openSearchWhileRetryFixAsks(
  WidgetTester tester, {
  required List<ThreadItem> thread,
  required DateTime latestAt,
}) async {
  final backend = FakeBackend(
    chats: FailedState.atRest(FailedState.asking.copyWith(latestAt: latestAt)),
    threads: {ChatState.retryFix.id: thread},
  );
  await pumpApp(
    tester,
    backend: backend,
    clock: Clock.fixed(DateTime(2026, 11, 6, 14, 30, 10)),
  );
  await attention.showChat(tester, ChatState.search.id);
  return backend;
}

void main() {
  testWidgets(
    'Given Search open while Retry fix\'s Allow? waits under the call it asks about, '
    'when the Allow? is allowed elsewhere and Retry fix opens, '
    'then its line sits under that call.',
    (tester) async {
      final backend = await openSearchWhileRetryFixAsks(
        tester,
        thread: [...FailedState.thread, card.pushCall],
        latestAt: card.pushCall.at,
      );

      backend.endApproval(
        ChatState.retryFix.id,
        push,
        end: ApprovalEnd.allowed,
      );
      backend.chats = FailedState.atRest(
        FailedState.asking.copyWith(approvals: [], latestAt: card.pushCall.at),
      );
      await deliver(tester);
      await attention.showChat(tester, ChatState.retryFix.id);

      expect(attention.linesShown(tester), [
        'Bash | Push the retry fix to its PR branch',
        'Allowed | git push origin fix/sync-retry | 14:30',
      ]);
    },
  );

  testWidgets(
    'Given Search open while Retry fix\'s Allow? waits after a call its row hasn\'t heard of, '
    'when the Allow? is allowed elsewhere and Retry fix opens, '
    'then its line sits under that call.',
    (tester) async {
      final stale = DateTime(2026, 11, 6, 14, 29);
      final backend = await openSearchWhileRetryFixAsks(
        tester,
        thread: [...FailedState.thread, testCall],
        latestAt: stale,
      );

      backend.endApproval(
        ChatState.retryFix.id,
        push,
        end: ApprovalEnd.allowed,
      );
      backend.chats = FailedState.atRest(
        FailedState.asking.copyWith(approvals: [], latestAt: stale),
      );
      await deliver(tester);
      await attention.showChat(tester, ChatState.retryFix.id);

      expect(attention.linesShown(tester), [
        'Bash | Run the sync tests once more',
        'Allowed | git push origin fix/sync-retry | 14:30',
      ]);
    },
  );
}
