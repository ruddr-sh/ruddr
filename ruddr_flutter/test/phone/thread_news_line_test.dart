import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show ChatDoor;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../shell/thread_news_line_test.dart' show rowLine;
import '../support/app.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart' show showHome;
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show threadsTime;

// On the phone, a thread's news holds a chat's row's line only while it
// came after the chat's latest message (L187): a message after it takes
// the line, and the thread keeps its news on Threads. Sync v2's agent
// replied in Conflict rules at 15:44.

void main() {
  testWidgets(
    "Given Sync v2's reply in Conflict rules at 15:44, then its latest message at 15:45, on the phone, "
    'when the chats show, '
    "then Sync v2's row reads its latest message.",
    (tester) async {
      final backend = Threaded.backend()
        ..chats = [
          Threaded.chat,
          Threaded.syncV2.copyWith(
            latest: 'The rules page is next.',
            latestWrittenAt: Threaded.at(15, 45),
          ),
        ];

      await showHome(tester, backend, at: threadsTime);

      expect(
        (
          message: rowLine('The rules page is next.').evaluate().length,
          thread: rowLine(
            'Thread · Conflict rules: coordinator replied',
          ).evaluate().length,
        ),
        (message: 1, thread: 0),
      );
    },
  );

  testWidgets(
    "Given Sync v2's latest message at 15:30, then its reply in Conflict rules at 15:44, on the phone, "
    'when the chats show, '
    "then Sync v2's row reads Thread · Conflict rules: coordinator replied.",
    (tester) async {
      final backend = Threaded.backend()
        ..chats = [
          Threaded.chat,
          Threaded.syncV2.copyWith(
            latest: 'The rules page is next.',
            latestWrittenAt: Threaded.at(15, 30),
          ),
        ];

      await showHome(tester, backend, at: threadsTime);

      expect(
        (
          message: rowLine('The rules page is next.').evaluate().length,
          thread: rowLine(
            'Thread · Conflict rules: coordinator replied',
          ).evaluate().length,
        ),
        (message: 0, thread: 1),
      );
    },
  );

  testWidgets(
    "Given Sync v2's reply in Conflict rules at 15:44, then its latest message at 15:45, on the phone, "
    'when Sync v2 opens, '
    'then its Threads door counts Conflict rules waiting on you.',
    (tester) async {
      final backend = Threaded.backend()
        ..chats = [
          Threaded.chat,
          Threaded.syncV2.copyWith(
            latest: 'The rules page is next.',
            latestWrittenAt: Threaded.at(15, 45),
          ),
        ];
      await showHome(tester, backend, at: threadsTime);

      await showChat(tester, Threaded.syncV2Id);
      await settle(tester);

      expect(tester.widget<ChatDoor>(doorTo(PanelKind.threads)).waiting, 1);
    },
  );

  testWidgets(
    "Given Sync v2 stopped on an error, its latest message at 15:30, then its reply in Conflict rules at 15:44, on the phone, "
    'when the chats show, '
    "then Sync v2's row names its stop, Stopped on an error.",
    (tester) async {
      final backend = Threaded.backend()
        ..chats = [
          Threaded.chat,
          Threaded.syncV2.copyWith(
            state: AgentState.stopped,
            stop: AgentStop.error,
            latest: 'The rules page is next.',
            latestWrittenAt: Threaded.at(15, 30),
          ),
        ];

      await showHome(tester, backend, at: threadsTime);

      expect(
        (
          stopped: rowLine('Stopped · Stopped on an error').evaluate().length,
          thread: rowLine(
            'Thread · Conflict rules: coordinator replied',
          ).evaluate().length,
        ),
        (stopped: 1, thread: 0),
      );
    },
  );
}
