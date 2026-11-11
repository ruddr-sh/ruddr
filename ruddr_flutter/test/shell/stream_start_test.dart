import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/wire_fixtures.dart';
import 'history_notice_test.dart' show in12Days;
import 'thread_end_test.dart' as ended;
import 'thread_view_test.dart' show threadMoves;

/// Retry fix's newest page: three of your messages, a minute apart from
/// noon.
final newestPage = wire.ChatPage(
  items: [
    for (var n = 1; n <= 3; n++)
      wire.ChatItem(
        id: 'm$n',
        kind: wire.ChatItemKind.userText,
        text: 'Message $n',
        at: DateTime.utc(2026, 11, 6, 12, n),
        truncated: false,
        running: false,
        queued: false,
      ),
  ],
);

/// What you queued for Retry fix's agent, which no page holds.
const queuedWords = 'And the same check for the narrow window.';

/// The agent's reply, which the stream brings after its start.
const replyWords = 'Both widths pass now.';

/// The stream's start, as the server sends it once the stream opens, with
/// [items] queued, the lines of the Allow?s that went, [lines], and the day
/// Claude starts deleting the chat's history, [expiresAt].
wire.ChatEvent streamStart({
  List<wire.ChatItem> items = const [],
  List<wire.ChatItem> lines = const [],
  DateTime? expiresAt,
}) => wire.ChatEvent(
  kind: wire.ChatEventKind.resync,
  items: items,
  approvalLines: lines,
  historyExpiresAt: expiresAt,
);

/// What you queued, as the server's stream brings it.
final queuedItem = itemOfKind(
  wire.ChatItemKind.userText,
  text: queuedWords,
  queued: true,
);

/// The agent's reply, as the server's stream brings it.
final replyItem = wire.ChatItem(
  id: 'reply',
  kind: wire.ChatItemKind.assistantText,
  text: replyWords,
  at: DateTime.utc(2026, 11, 6, 12, 20),
  truncated: false,
  running: false,
  queued: false,
);

/// Sends [event] on Retry fix's stream, and lets the window take it: the
/// stream delivers it in one frame, and the window builds with it in the
/// next.
Future<void> tell(
  WidgetTester tester,
  FakeApi api,
  wire.ChatEvent event,
) async {
  api.chats[1]!.last.add(event);
  await deliver(tester);
}

/// Finds [text] in the open chat's thread, drawn or still folded shut.
Finder inThread(String text) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.text(text, skipOffstage: false),
  skipOffstage: false,
);

/// The information line of the open chat's thread that says [what], drawn
/// or still folded shut.
Finder lineSaying(String what) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.byWidgetPredicate(
    (widget) => widget is InfoLineRow && widget.what == what,
    skipOffstage: false,
  ),
  skipOffstage: false,
);

/// How far open the piece of the thread that [finder] finds is, 1 when
/// whole: its own fold's, the outermost in the thread.
double openness(WidgetTester tester, Finder finder) {
  SizeTransition? outermost;
  tester.element(finder).visitAncestorElements((element) {
    if (element.widget is ThreadView) return false;
    if (element.widget case final SizeTransition fold) outermost = fold;
    return true;
  });
  return outermost!.sizeFactor.value;
}

void main() {
  testWidgets(
    'Given Retry fix open over the server with its newest page in and its stream not started, '
    'when the stream starts with a message you queued, '
    'then in the next frame the message is whole and nothing in the thread moves.',
    (tester) async {
      final api = FakeApi()..pages[(1, null)] = newestPage;
      await ended.openRetryFix(tester, api);

      await tell(tester, api, streamStart(items: [queuedItem]));

      expect(openness(tester, inThread(queuedWords)), 1);
      expect(threadMoves(tester), isFalse);
    },
  );

  testWidgets(
    'Given Retry fix open over the server with its newest page in and its stream not started, '
    'when the stream starts with the line of the push\'s Allow? you allowed, '
    'then in the next frame the line is whole and nothing in the thread moves.',
    (tester) async {
      final api = FakeApi()..pages[(1, null)] = newestPage;
      await ended.openRetryFix(tester, api);

      await tell(
        tester,
        api,
        streamStart(lines: [pushLine(end: wire.ApprovalEnd.allowed)]),
      );

      expect(openness(tester, lineSaying('Allowed')), 1);
      expect(threadMoves(tester), isFalse);
    },
  );

  testWidgets(
    'Given Retry fix open over the server with its newest page in and its stream not started, '
    'when the stream starts saying Claude deletes its history from Nov 18, '
    'then in the next frame the notice is whole and nothing in the thread moves.',
    (tester) async {
      final api = FakeApi()..pages[(1, null)] = newestPage;
      await ended.openRetryFix(tester, api);

      await tell(
        tester,
        api,
        streamStart(expiresAt: DateTime.utc(2026, 11, 18, 9, 40)),
      );

      expect(openness(tester, inThread(in12Days)), 1);
      expect(threadMoves(tester), isFalse);
    },
  );

  testWidgets(
    'Given Retry fix open over the server, its stream started after its newest page with a message you queued, '
    'when the agent\'s reply arrives a frame later, '
    'then the reply opens in while the queued message stays whole.',
    (tester) async {
      final api = FakeApi()..pages[(1, null)] = newestPage;
      await ended.openRetryFix(tester, api);
      await tell(tester, api, streamStart(items: [queuedItem]));

      await tell(
        tester,
        api,
        wire.ChatEvent(kind: wire.ChatEventKind.items, items: [replyItem]),
      );
      await tester.pump(midMotion);

      expect(openness(tester, inThread(replyWords)), inExclusiveRange(0, 1));
      expect(openness(tester, inThread(queuedWords)), 1);
    },
  );
}
