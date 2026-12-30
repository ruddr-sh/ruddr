import 'package:clock/clock.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app.dart';
import 'fake_api.dart';
import 'motion.dart';
import 'wire_fixtures.dart';

/// Retry fix's chat.
const retryFix = ChatId(1);

/// Starts the app over [api], which lists Retry fix, as [row] when given,
/// and Search, and opens Retry fix, the app and its backend telling the time
/// by [clock] when given, with any [overrides].
Future<void> openRetryFix(
  WidgetTester tester,
  FakeApi api, {
  Clock? clock,
  wire.ChatListRow? row,
  List<Override> overrides = const [],
}) async {
  await pumpApp(
    tester,
    backend: ServerBackend(api, clock: clock),
    clock: clock,
    overrides: overrides,
  );
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [
        row ?? retryFixRow(),
        retryFixRow(name: 'Search').copyWith(chatId: 2, agentId: 't8'),
      ],
    ),
  );
  await deliver(tester);
  openChat(tester, retryFix);
  await settle(tester);
}

/// Takes the thread straight back to its end, as a scrollbar's drag does.
void jumpToEnd(WidgetTester tester) {
  final position = tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        ),
      )
      .position;
  position.jumpTo(position.minScrollExtent);
}
