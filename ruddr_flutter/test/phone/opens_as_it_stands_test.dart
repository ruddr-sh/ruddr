import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart';

import '../shell/decision_card_test.dart' show cardWords;
import '../shell/opens_as_it_stands_test.dart'
    show answerLineOf, settledP8, writtenIn;
import '../shell/warm_chat_test.dart' show rowOf;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'opens_from_memory_test.dart' show backHome, startOnHome, switchThrough;

// A131 on the phone (chat/p10 A, the owner, 2026-11-21, on the phone:
// "elements still mutate after they loaded (like decisions that start
// folded and later expanded as cards)"): a chat opens as its model stands,
// every frame from the first as it stands a second later.

void main() {
  testWidgets(
    "Given Design pages' thread with P8's card, P8 waiting at v2, its agent's reply to your note in its thread, and the phone on Home, "
    'when Design pages opens from its row, '
    "then every frame from the first draws P8's card whole: its kind, topic and time, its question and its options with their captures, over Waits on you · Design pages replied and Open decision.",
    (tester) async {
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      );
      await startOnHome(tester, backend);

      final frames = await switchThrough(tester, [
        DecisionsPage.designPages.id,
      ], (_) => cardWords(tester));

      expect(
        frames,
        everyElement([
          'DECISION',
          'topic: Shell · P8',
          '14:31',
          "Where does the live app's window go?",
          'A',
          'Docked, with Expand',
          '8 captures',
          'B',
          'Always its own window',
          '8 captures',
          'Waits on you · Design pages replied',
          'Open decision',
        ]),
      );
    },
  );

  group(
    "Given Design pages' thread once P8 settled on your answer of A, its row naming A as chosen, and the phone on Home,",
    () {
      late FakeBackend backend;

      setUp(() => backend = settledP8(DecisionsPage.designPagesSettledThread));

      testWidgets(
        'when Design pages opens from its row, '
        "then every frame from the first draws P8's card as its question and Settled · A · Docked, with Expand.",
        (tester) async {
          await startOnHome(tester, backend);

          final frames = await switchThrough(tester, [
            DecisionsPage.designPages.id,
          ], (_) => cardWords(tester));

          expect(
            frames,
            everyElement([
              "Where does the live app's window go?",
              'Settled · A · Docked, with Expand',
            ]),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' thread once P8 settled on your answer of A, your answer's line its last, its row naming A as chosen, and the phone on Home, "
    'when Design pages opens from its row, '
    "then every frame from the first draws the run under P8's card resting on your answer's line: You answered Shell P8, with A's title.",
    (tester) async {
      final backend = settledP8([
        ...DecisionsPage.designPagesThread,
        DecisionsPage.p8AnswerLine,
      ]);
      await startOnHome(tester, backend);

      final frames = await switchThrough(tester, [
        DecisionsPage.designPages.id,
      ], (_) => wordsIn(tester, answerLineOf(DecisionsPage.p8AnswerLine)));

      expect(
        frames,
        everyElement(['You answered Shell P8', 'A · Docked, with Expand']),
      );
    },
  );

  testWidgets(
    'Given "Keep these notes." written in Search and saved, the phone back on Home, and Retry fix opened since, '
    'when Search opens from its row, '
    'then every frame from the first holds "Keep these notes." in its box.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await startOnHome(tester, backend);
      await tester.tap(rowOf(ChatState.search.id));
      await settle(tester);
      await writeInComposer(tester, 'Keep these notes.');
      await tester.pump(draftPause);
      await deliver(tester);
      await backHome(tester);
      await tester.tap(rowOf(ChatState.retryFix.id));
      await settle(tester);
      await backHome(tester);

      final frames = await switchThrough(tester, [
        ChatState.search.id,
      ], (_) => writtenIn(tester, ChatState.search.id));

      expect(frames, everyElement('Keep these notes.'));
    },
  );
}
