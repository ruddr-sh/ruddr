import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:flutter_test/flutter_test.dart';

import 'thread_races_test.dart' as races;

void main() {
  test('Given an older page on its way with a transient call still running, '
      'when the live tail removes that call before the page arrives, '
      'then the finished call stays out of the thread.', () async {
    final call = wire.ChatItem(
      id: 'call',
      kind: wire.ChatItemKind.toolCall,
      toolName: 'shell',
      toolCallId: 'call',
      toolSummary: 'cargo test',
      at: DateTime.utc(2026, 11, 6, 14, 7),
      truncated: false,
      running: true,
      queued: false,
    );
    final api = races.HeldPages()
      ..pages[(2, null)] = wire.ChatPage(
        items: [races.reply(10)],
        before: 'older',
      );
    final container = await races.openSearch(api);
    await races.bring(api, [call]);
    api.hold = true;
    final older = races.threadOf(container).loadOlder();

    await api.tell(
      2,
      wire.ChatEvent(kind: wire.ChatEventKind.items, removedIds: ['call']),
    );
    final afterTail = races.idsIn(container);
    await api.letIn(0, wire.ChatPage(items: [races.reply(3), call]));
    await older;

    expect(afterTail, ['m10']);
    expect(races.idsIn(container), ['m3', 'm10']);
  });
}
