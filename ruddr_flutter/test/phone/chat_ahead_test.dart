import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/retry_fix.dart' show retryFix;
import '../support/wire_fixtures.dart';

// A chat opened on the phone before its model has come (A455), read by
// itself ahead of the others: the stream's own then takes its place under
// you, moving nothing you read.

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
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [
        retryFixRow(name: 'Search').copyWith(chatId: 2, agentId: 't8'),
        retryFixRow(),
      ],
    ),
  );
  await deliver(tester);
  openChat(tester, retryFix);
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
}
