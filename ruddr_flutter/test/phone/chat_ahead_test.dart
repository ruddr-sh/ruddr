import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/card_comes_wire_test.dart'
    show cardOf, p9, recordOf, serverTells, underCard;
import '../support/app.dart';
import '../support/card_comes.dart';
import '../support/fake_api.dart';
import '../support/messages_first.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/retry_fix.dart' show retryFix;

// A chat opened on the phone before its model has come (A455), read by
// itself ahead of the others, its messages first (A518): the stream's own
// then takes its place under you, moving nothing you read.

/// The agent's reply number [at], a minute after the one before it.
wire.ChatItem numbered(int at) => wire.ChatItem(
  id: 'reply-$at',
  kind: wire.ChatItemKind.assistantText,
  truncated: false,
  running: false,
  queued: false,
  text: 'Reply $at.',
  at: DateTime.utc(2026, 11, 6, 13, at),
);

/// Retry fix's turn, its replies from 1 to [last].
wire.ChatTurn repliesTo(int last) =>
    wire.ChatTurn(items: [for (var at = 1; at <= last; at++) numbered(at)]);

/// Starts the phone over [api], which lists Search and then Retry fix, and
/// opens Retry fix.
Future<void> openBehindSearch(WidgetTester tester, FakeApi api) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: ServerBackend(api));
  api.lists.last.add(searchThenRetryFix);
  await deliver(tester);
  openChat(tester, retryFix);
  await settle(tester);
}

/// Scrolls up to Retry fix's reply 25.
Future<void> scrollUpToReply25(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Reply 25.'),
    80,
    scrollable: find
        .descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await settle(tester);
}

void main() {
  group(
    "Given Retry fix opened on the phone with its model in line behind Search's, its 40 replies read by itself,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..modelsInLine.addAll([1, 2])
          ..wholeModels[1] = wireModelOf(1, turn: repliesTo(40)),
      );

      testWidgets(
        'when you scroll up to its reply 25 and its model comes with a reply more, '
        'then Reply 25. stands where it stood.',
        (tester) async {
          await openBehindSearch(tester, api);
          await scrollUpToReply25(tester);
          final stood = tester.getTopLeft(find.text('Reply 25.'));

          api.pages[(1, null)] = wire.ChatPage(items: repliesTo(41).items);
          api.letModelCome(1);
          await settle(tester);

          expect(tester.getTopLeft(find.text('Reply 25.')), stood);
        },
      );

      testWidgets('when its model comes with a reply more, '
          'then Reply 41. shows at its foot, once.', (tester) async {
        await openBehindSearch(tester, api);

        api.pages[(1, null)] = wire.ChatPage(items: repliesTo(41).items);
        api.letModelCome(1);
        await settle(tester);

        expect(find.text('Reply 41.'), findsOneWidget);
      });
    },
  );

  group(
    "Given Retry fix opened on the phone with its model in line behind Search's, and its 40 replies sent first,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..modelsInLine.addAll([1, 2])
          ..wholeModels[1] = messagesFirst(
            wireModelOf(1, turn: repliesTo(40)),
            key: 'first',
          ),
      );

      testWidgets('when they are in, '
          'then Reply 40. shows at its foot.', (tester) async {
        await openBehindSearch(tester, api);

        expect(find.text('Reply 40.'), findsOneWidget);
      });

      testWidgets(
        "when you scroll up to its reply 25, and the stream's copy, from before them, brings them with a reply more and says that it caught up, "
        'then Reply 25. stands where it stood.',
        (tester) async {
          await openBehindSearch(tester, api);
          await scrollUpToReply25(tester);
          final stood = tester.getTopLeft(find.text('Reply 25.'));

          api.letModelCome(1);
          await serverTells(tester, api, [
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.items,
              chatId: 1,
              items: repliesTo(41).items,
            ),
            caughtUpWith(1, key: 'first'),
          ]);

          expect(tester.getTopLeft(find.text('Reply 25.')), stood);
        },
      );
    },
  );

  group(
    "Given Retry fix opened on the phone with its model in line behind Search's, and sent with P9's card over your message, P9's record on its way,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..modelsInLine.addAll([1, 2])
          ..modelFollows[1] = [wire.ChatModelPart.records]
          ..pages[(1, null)] = wire.ChatPage(items: [cardOf(9), underCard])
          ..wholeModels[1] = messagesFirst(
            wireModelOf(1, turn: wire.ChatTurn(items: [cardOf(9), underCard])),
            key: 'first',
          ),
      );

      testWidgets('when its messages are in, '
          "then P9's card stands as still bars.", (tester) async {
        await openBehindSearch(tester, api);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets(
        "when the stream's copy comes, says that it caught up, and brings P9's record, "
        "then P9's card reads its question, its bars gone.",
        (tester) async {
          await openBehindSearch(tester, api);

          api.letModelCome(1);
          await serverTells(tester, api, [
            caughtUpWith(
              1,
              key: 'first',
              follows: [wire.ChatModelPart.records],
            ),
            recordOf(p9),
          ]);

          expect(
            (
              question: drawsIn(
                find.byType(DecisionCardView),
                'Which way does the retry go?',
              ),
              bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
            ),
            (question: true, bars: 0),
          );
        },
      );
    },
  );
}
