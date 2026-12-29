import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fixtures.dart';
import 'compaction_test.dart' show openAt;
import 'pause_held_test.dart' show heldLineSaying;

/// A message you sent while its chat's agent waits on you (S755; SPEC §9.6):
/// it stands where one for a paused agent does, saying what of yours it
/// waits for, with Cancel.

/// "Then open the PR.", which you sent [chat] after its agent asked you
/// something, as the server holds it.
FakeBackend holdingFor(Chat chat) => FakeBackend(
  chats: [chat],
  threads: {
    chat.id: [
      YourMessage(
        id: 'held:1',
        at: DateTime(2026, 11, 6, 14, 30),
        text: 'Then open the PR.',
        queued: true,
        held: true,
      ),
    ],
  },
);

void main() {
  testWidgets(
    'Given your message "Then open the PR." held for Retry fix, whose agent asks you to allow a push, '
    'when its chat opens, '
    'then under your message it says it waits for your Allow?, before Cancel.',
    (tester) async {
      await openAt(
        tester,
        holdingFor(ChatState.retryFix),
        now: ChatState.drawnAt,
        chat: ChatState.retryFix.id,
      );

      expect(heldLineSaying('Waits for your Allow? · '), findsOneWidget);
    },
  );

  testWidgets(
    'Given your message "Then open the PR." held for Search, whose agent stands at a question of its own, '
    'when its chat opens, '
    'then under your message it says it waits for your answer, before Cancel.',
    (tester) async {
      final asking = ChatState.search.copyWith(
        state: AgentState.stopped,
        stop: AgentStop.ownDialog,
      );

      await openAt(
        tester,
        holdingFor(asking),
        now: ChatState.drawnAt,
        chat: asking.id,
      );

      expect(heldLineSaying('Waits for your answer · '), findsOneWidget);
    },
  );
}
