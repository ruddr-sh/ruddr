import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/history_on_its_way_test.dart' show drop;
import 'app.dart';
import 'fake_api.dart';
import 'motion.dart';
import 'retry_fix.dart';
import 'wire_fixtures.dart';

/// Retry fix's transcript as its server reads it: the lines the chat opens
/// with, each new one told live in the events the test names, and under them
/// what waits in its agent's queue. Its agent works, its window's clock at
/// 15:59:10 on 2026-11-06 as it opens.
class Transcript {
  Transcript(List<wire.ChatItem> lines) : _lines = [...lines] {
    _page();
  }

  final api = FakeApi();
  final List<wire.ChatItem> _lines;
  var _queued = <wire.ChatItem>[];

  void _page() => api.pages[(1, null)] = wire.ChatPage(
    items: List.unmodifiable([..._lines, ..._queued]),
  );

  void _write(List<wire.ChatItem> items, List<String> gone) {
    _queued = [
      for (final each in _queued)
        if (!gone.contains(each.id)) each,
    ];
    for (final item in items) {
      (item.queued ? _queued : _lines).add(item);
    }
    _page();
  }

  /// Opens the chat, in a window started anew.
  Future<void> open(WidgetTester tester) => openRetryFix(
    tester,
    api,
    clock: drawingClock(DateTime.utc(2026, 11, 6, 15, 59, 10).toLocal()),
    row: retryFixRow(status: statusOf(wire.AgentState.working)),
  );

  /// Its agent writes [items], those [gone] leaving its queue first, which
  /// the server tells in one event.
  void tell({
    List<wire.ChatItem> items = const [],
    List<String> gone = const [],
  }) {
    _write(items, gone);
    api.chats[1]!.last.add(
      wire.ChatEvent(
        kind: wire.ChatEventKind.items,
        items: items,
        removedIds: gone,
      ),
    );
  }

  /// Its server restarts, its agent writing [items] meanwhile, those [gone]
  /// leaving its queue first: the chat's model comes whole again.
  Future<void> restarts(
    WidgetTester tester, {
    List<wire.ChatItem> items = const [],
    List<String> gone = const [],
  }) async {
    _write(items, gone);
    drop(api);
    await deliver(tester);
    await tester.pump(const Duration(seconds: 1));
    await deliver(tester);
  }
}

/// The agent's words in Retry fix's transcript, at [second] past 15:59 on
/// 2026-11-06.
wire.ChatItem agents(String id, String text, {required int second}) =>
    _line(id, wire.ChatItemKind.assistantText, text, second);

/// Your words in Retry fix's transcript, at [second] past 15:59 on
/// 2026-11-06, or in its agent's queue.
wire.ChatItem yours(
  String id,
  String text, {
  required int second,
  bool queued = false,
}) => _line(id, wire.ChatItemKind.userText, text, second, queued: queued);

wire.ChatItem _line(
  String id,
  wire.ChatItemKind kind,
  String text,
  int second, {
  bool queued = false,
}) => wire.ChatItem(
  id: id,
  kind: kind,
  text: text,
  truncated: false,
  running: false,
  queued: queued,
  at: DateTime.utc(2026, 11, 6, 15, 59, second),
);

/// Sends [text] from the open chat's box with its Send, and lets it open in.
Future<void> sendWithButton(WidgetTester tester, String text) async {
  await pressSend(tester, text);
  await tester.pump(motionLimit);
}

/// Writes [text] in the open chat's box and presses its Send.
Future<void> pressSend(WidgetTester tester, String text) async {
  final box = find.byType(Composer);
  await tester.enterText(
    find.descendant(of: box, matching: find.byType(EditableText)),
    text,
  );
  await tester.pump();
  await tester.tap(find.descendant(of: box, matching: find.byType(SendButton)));
  await tester.pump();
}

/// The messages the open chat's thread shows, yours and its agent's, from
/// its top down.
List<String> messagesIn(WidgetTester tester) {
  final bubbles = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(BubbleView),
  );
  final shown = [
    for (final element in bubbles.evaluate())
      (
        top: tester
            .getTopLeft(find.byElementPredicate((each) => each == element))
            .dy,
        words: (element.widget as BubbleView).bubble.blocks
            .map(
              (block) => switch (block) {
                YourMessage(:final text) || AgentMessage(:final text) => text,
                _ => '',
              },
            )
            .join(' '),
      ),
  ]..sort((a, b) => a.top.compareTo(b.top));
  return [for (final each in shown) each.words];
}

/// What [transcript]'s chat shows once what moves rests, [live], then as it
/// opens again in a window started anew on the same server: a thread's order
/// is its transcript's either way (A514).
Future<({List<String> live, List<String> openedAgain})> liveThenOpenedAgain(
  WidgetTester tester,
  Transcript transcript,
) async {
  await tester.pump(motionLimit);
  await tester.pump();
  final live = messagesIn(tester);
  await tester.pumpWidget(const SizedBox());
  await transcript.open(tester);
  return (live: live, openedAgain: messagesIn(tester));
}
