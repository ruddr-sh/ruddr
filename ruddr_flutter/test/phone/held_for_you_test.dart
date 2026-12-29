import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../shell/held_for_you_test.dart' show holdingFor;
import '../shell/pause_held_test.dart' show heldLineSaying;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';

// A message you sent while its chat's agent waits on you, on the phone
// (S755): it says what of yours it waits for in the desktop's words.

/// Opens [chat] on the phone on [backend], at the drawing's time.
Future<void> openOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  Chat chat,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(ChatState.drawnAt),
  );
  await deliver(tester);
  await showChat(tester, chat.id);
}

void main() {
  testWidgets(
    'Given your message "Then open the PR." held for Retry fix, whose agent asks you to allow a push, '
    'when its chat opens on the phone, '
    'then under your message it says it waits for your Allow?, before Cancel.',
    (tester) async {
      await openOnPhone(
        tester,
        holdingFor(ChatState.retryFix),
        ChatState.retryFix,
      );

      expect(heldLineSaying('Waits for your Allow? · '), findsOneWidget);
    },
  );

  testWidgets(
    'Given your message "Then open the PR." held for Search, whose agent stands at a question of its own, '
    'when its chat opens on the phone, '
    'then under your message it says it waits for your answer, before Cancel.',
    (tester) async {
      final asking = ChatState.search.copyWith(
        state: AgentState.stopped,
        stop: AgentStop.ownDialog,
      );

      await openOnPhone(tester, holdingFor(asking), asking);

      expect(heldLineSaying('Waits for your answer · '), findsOneWidget);
    },
  );
}
