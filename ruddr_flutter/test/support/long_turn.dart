import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import 'app.dart';
import 'fake_api.dart';
import 'motion.dart';
import 'wire_fixtures.dart';

// Retry fix in a long turn of calls, its history read a page at a time
// (L100, L104).

/// Retry fix's chat, the one the server lists.
const retryFix = ChatId(1);

/// Your message that began the long turn, at 14:00.
const longCheck = 'Run the long check.';

/// The agent's call [n] in the long turn, done, [n] seconds after 14:00.
wire.ChatItem call(int n) => wire.ChatItem(
  id: 'c$n',
  kind: wire.ChatItemKind.toolCall,
  toolName: 'Bash',
  toolSummary: 'dart test part $n',
  toolCallId: 'k$n',
  truncated: false,
  running: false,
  queued: false,
  at: DateTime.utc(2026, 11, 6, 14).add(Duration(seconds: n + 1)),
);

/// Where the turns stand as a page of the long turn begins: in a turn of
/// yours, not ended.
final inYourTurn = wire.ChatPageLead(
  yours: true,
  turnEnded: false,
  yourCalls: [],
);

/// Where the turns stand as a page of the long turn begins when the agent
/// wrote words between its calls: in a turn of yours, its words last.
final afterItsWords = wire.ChatPageLead(
  yours: true,
  turnEnded: true,
  yourCalls: [],
);

/// Retry fix's history ending in a turn of yours, [longCheck], then 10
/// calls on each of [pages] pages before, each page's cursor `p<n>`, the
/// newest first, each beginning where [lead] says, or saying nothing of it
/// with none; the page from the chat's start holds your message.
FakeApi longTurn({required int pages, required wire.ChatPageLead? lead}) {
  final api = FakeApi();
  for (var page = 0; page < pages; page++) {
    final newest = (pages - page) * 10 - 1;
    api.pages[(1, page == 0 ? null : 'p$page')] = wire.ChatPage(
      items: [for (var n = newest - 9; n <= newest; n++) call(n)],
      before: 'p${page + 1}',
      lead: lead,
    );
  }
  api.pages[(1, 'p$pages')] = wire.ChatPage(
    items: [
      wire.ChatItem(
        id: 'ask',
        kind: wire.ChatItemKind.userText,
        text: longCheck,
        truncated: false,
        running: false,
        queued: false,
        at: DateTime.utc(2026, 11, 6, 14),
      ),
    ],
  );
  return api;
}

/// Starts the app over [api], which lists Retry fix, and opens it.
Future<void> openRetryFix(WidgetTester tester, FakeApi api) async {
  await pumpApp(tester, backend: ServerBackend(api));
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [retryFixRow()],
    ),
  );
  await deliver(tester);
  openChat(tester, retryFix);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Lets the thread read as far as it reads, a frame at a time.
Future<void> readOn(WidgetTester tester) async {
  for (var frame = 0; frame < 200; frame++) {
    await tester.pump(midMotion);
  }
}

/// What the thread draws of [text].
Finder inThread(String text) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.textContaining(text, findRichText: true),
);
