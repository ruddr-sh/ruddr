import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/shell/decision_card.dart';

import '../support/card_comes.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/retry_fix.dart';

// A chat's card from the server stands as still bars while its model names
// its records on their way, then fills in place as its record comes, the
// server telling them all in after (A351; S511's wire, chat-open/p1 A): it
// never draws as a gone record meanwhile. One whose record never comes
// draws nothing once they're all in.

/// The card of decision [id] in Retry fix's turn, at 14:31.
wire.ChatItem cardOf(int id) => wire.ChatItem(
  id: 'decision-card:$id',
  kind: wire.ChatItemKind.decisionCard,
  decisionId: id,
  at: DateTime.utc(2026, 11, 6, 14, 31),
  truncated: false,
  running: false,
  queued: false,
);

/// Your message under the card in Retry fix, at 14:40.
final underCard = wire.ChatItem(
  id: 'under',
  kind: wire.ChatItemKind.userText,
  text: 'Under the card.',
  at: DateTime.utc(2026, 11, 6, 14, 40),
  truncated: false,
  running: false,
  queued: false,
);

/// P9, asked in Retry fix, waiting, its question its version's, as its
/// model's records hold it.
final p9 = wire.ChatDecision(
  decision: wire.Decision(
    id: 9,
    projectId: 5,
    topic: 'retry',
    code: 'p9',
    chatId: 1,
    state: wire.DecisionState.waiting,
    kind: wire.DecisionKind.one,
    latestVersion: 1,
    folder: 'decisions/5/retry/p9',
    openedAt: DateTime.utc(2026, 11, 6, 14, 30),
    question: 'Which way does the retry go?',
  ),
  version: wire.DecisionVersion(
    decisionId: 9,
    version: 1,
    blocks: [
      wire.DecisionBlock(
        id: 'q',
        text: 'Which way does the retry go?',
        recommended: false,
      ),
    ],
    captures: [],
  ),
  thread: [],
);

/// The server tells [events] on the models' stream, and what they fill or
/// fold comes to rest.
Future<void> serverTells(
  WidgetTester tester,
  FakeApi api,
  List<wire.ChatModelEvent> events,
) async {
  for (final event in events) {
    api.modelStreams.last.add(event);
  }
  await settle(tester);
}

/// Retry fix's record [decision], as the models' stream brings it.
wire.ChatModelEvent recordOf(wire.ChatDecision decision) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.decision,
  chatId: 1,
  decision: decision,
);

/// The server telling Retry fix's records all in.
wire.ChatModelEvent get recordsAllIn => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.follows,
  chatId: 1,
  follows: [],
);

void main() {
  group(
    "Given Retry fix from the server, P9's card over your message, its model naming its records on their way,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..pages[(1, null)] = wire.ChatPage(items: [cardOf(9), underCard])
          ..modelFollows[1] = [wire.ChatModelPart.records],
      );

      testWidgets('when the chat opens, '
          "then P9's card stands as still bars.", (tester) async {
        await openRetryFix(tester, api);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets(
        "when P9's record comes, before the server tells its records all in, "
        "then P9's card reads its question over Open decision, its bars gone.",
        (tester) async {
          await openRetryFix(tester, api);

          await serverTells(tester, api, [recordOf(p9)]);

          expect(
            (
              question: drawsIn(
                find.byType(DecisionCardView),
                'Which way does the retry go?',
              ),
              open: drawsIn(find.byType(DecisionCardView), 'Open decision'),
              bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
            ),
            (question: true, open: true, bars: 0),
          );
        },
      );

      testWidgets(
        "when P9's record comes, and then the server tells its records all in, "
        'then your message under the card stands where it stood.',
        (tester) async {
          await openRetryFix(tester, api);
          final stood = tester.getRect(underShown);

          await serverTells(tester, api, [recordOf(p9), recordsAllIn]);

          expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
        },
      );
    },
  );

  testWidgets(
    'Given Retry fix from the server, the card of a decision since deleted over your message, its model naming its records on their way, '
    'when the server tells its records all in, none of them its own, '
    'then its card draws nothing.',
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(items: [cardOf(404), underCard])
        ..modelFollows[1] = [wire.ChatModelPart.records];
      await openRetryFix(tester, api);

      await serverTells(tester, api, [recordsAllIn]);

      expect(tester.getSize(find.byType(DecisionCardView)).height, 0);
    },
  );
}
