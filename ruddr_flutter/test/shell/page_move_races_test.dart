import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'thread_races_test.dart';

// A page that moves from Search to another chat leaves its card there, its
// move's line in the card's place, whichever of the stream and a page read
// brings the line, and in whichever order they come (S114).

/// Search's card of its page 1, which Search took [minute] minutes after
/// 14:00.
wire.ChatItem cardOf(int minute) => wire.ChatItem(
  id: 'page:1',
  kind: wire.ChatItemKind.pageCard,
  pageId: 1,
  at: DateTime.utc(2026, 11, 6, 14, minute),
  truncated: false,
  running: false,
  queued: false,
);

/// The line [id] of page 1's move from chat [from] to chat [to], [movedAt]
/// minutes after 14:00, standing at [standsAt]: in the chat it left, where
/// its card stood; in the chat it came to, on its card.
wire.ChatItem moveOf(
  String id, {
  required int from,
  required int to,
  required int movedAt,
  required int standsAt,
}) => wire.ChatItem(
  id: id,
  kind: wire.ChatItemKind.pageLine,
  pageId: 1,
  at: DateTime.utc(2026, 11, 6, 14, standsAt),
  pageEntry: wire.PageEntry(
    kind: wire.PageEntryKind.move,
    at: DateTime.utc(2026, 11, 6, 14, movedAt),
    fromChatId: from,
    toChatId: to,
  ),
  truncated: false,
  running: false,
  queued: false,
);

void main() {
  test("Given Search holding its page's card, taken at 14:02, "
      'when the page moves to chat 3 at 14:20 while the connection is down and Search reads its newest page again as it comes back, '
      "then the move's line stands in the card's place.", () async {
    final api = HeldPages()
      ..pages[(2, null)] = wire.ChatPage(
        items: [reply(1), cardOf(2), reply(3)],
      );
    final container = await openSearch(api);
    api.pages[(2, null)] = wire.ChatPage(
      items: [
        reply(1),
        moveOf('page:1:move', from: 2, to: 3, movedAt: 20, standsAt: 2),
        reply(3),
      ],
    );

    await startOver(api);

    expect(idsIn(container), ['m1', 'page:1:move', 'm3']);
  });

  test(
    "Given Search's newest page on its way after the stream started over, holding its page's card taken at 14:02, "
    "when the stream brings the page's move to chat 3 at 14:20 before that page comes, "
    "then the move's line alone stands in the card's place.",
    () async {
      final api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [reply(1), cardOf(2), reply(3)],
        );
      final container = await openSearch(api);
      api.hold = true;
      await startOver(api);

      await bring(api, [
        moveOf('page:1:move', from: 2, to: 3, movedAt: 20, standsAt: 2),
      ]);
      await api.letIn(0, wire.ChatPage(items: [reply(1), cardOf(2), reply(3)]));

      expect(idsIn(container), ['m1', 'page:1:move', 'm3']);
    },
  );

  test(
    "Given Search's older page on its way, holding its page's card taken at 14:02 between replies at 14:01 and 14:03, "
    "when the stream brings the page's move to chat 3 at 14:20 before that page comes, "
    "then the move's line alone stands in the card's place, between those replies.",
    () async {
      final api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(items: [reply(10)], before: 'older');
      final container = await openSearch(api);
      api.hold = true;
      final older = threadOf(container).loadOlder();

      await bring(api, [
        moveOf('page:1:move', from: 2, to: 3, movedAt: 20, standsAt: 2),
      ]);
      await api.letIn(0, wire.ChatPage(items: [reply(1), cardOf(2), reply(3)]));
      await older;

      expect(idsIn(container), ['m1', 'page:1:move', 'm3', 'm10']);
    },
  );

  test(
    'Given Search, whose page moved to chat 3 at 14:20 and came back at 14:30, '
    'when Search opens, '
    "then the card it took back at 14:30 stands, after the line of the page's move away.",
    () async {
      final api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [
            reply(1),
            moveOf('page:1:move', from: 2, to: 3, movedAt: 20, standsAt: 2),
            reply(3),
            cardOf(30),
            moveOf('page:1:move2', from: 3, to: 2, movedAt: 30, standsAt: 30),
          ],
        );

      final container = await openSearch(api);

      expect(idsIn(container), [
        'm1',
        'page:1:move',
        'm3',
        'page:1',
        'page:1:move2',
      ]);
    },
  );

  test(
    "Given Search's newest page on its way after the stream started over, holding its page's card taken at 14:02, "
    'when the stream brings the page moving to chat 3 at 14:20 and coming back at 14:30 before that page comes, '
    'then the card it took back at 14:30 stays where it stood, after the line of the move away.',
    () async {
      final api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [reply(1), cardOf(2), reply(3)],
        );
      final container = await openSearch(api);
      api.hold = true;
      await startOver(api);

      await bring(api, [
        moveOf('page:1:move', from: 2, to: 3, movedAt: 20, standsAt: 2),
      ]);
      await bring(api, [
        cardOf(30),
        moveOf('page:1:move2', from: 3, to: 2, movedAt: 30, standsAt: 30),
      ]);
      await api.letIn(0, wire.ChatPage(items: [reply(1), cardOf(2), reply(3)]));

      expect(idsIn(container), [
        'm1',
        'page:1:move',
        'm3',
        'page:1',
        'page:1:move2',
      ]);
      expect(cardIn(container).at, DateTime.utc(2026, 11, 6, 14, 30));
    },
  );

  test(
    "Given Search's older page on its way, holding its page's card taken at 14:02 between replies at 14:01 and 14:03, "
    'when the stream brings the page moving to chat 3 at 14:20 and coming back at 14:30 before that page comes, '
    'then the card it took back at 14:30 stays where it stood, after the line of the move away.',
    () async {
      final api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(items: [reply(10)], before: 'older');
      final container = await openSearch(api);
      api.hold = true;
      final older = threadOf(container).loadOlder();

      await bring(api, [
        moveOf('page:1:move', from: 2, to: 3, movedAt: 20, standsAt: 2),
      ]);
      await bring(api, [
        cardOf(30),
        moveOf('page:1:move2', from: 3, to: 2, movedAt: 30, standsAt: 30),
      ]);
      await api.letIn(0, wire.ChatPage(items: [reply(1), cardOf(2), reply(3)]));
      await older;

      expect(idsIn(container), [
        'm1',
        'page:1:move',
        'm3',
        'm10',
        'page:1',
        'page:1:move2',
      ]);
      expect(cardIn(container).at, DateTime.utc(2026, 11, 6, 14, 30));
    },
  );
}

/// The page's card Search's thread holds.
PageCard cardIn(ProviderContainer container) =>
    container.read(threadProvider(search)).items.whereType<PageCard>().single;
