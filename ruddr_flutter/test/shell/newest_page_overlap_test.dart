import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'page_move_races_test.dart' show cardOf, moveOf;
import 'thread_races_test.dart';

// The newest page Search reads again after a dropped connection meets what
// its thread holds only where an item is one it holds by its id and its
// time: its page's card come back to Search later is a new item there, and
// the thread reads what lies between as you go up (L146).

/// Whether Search's thread holds its history from its start.
bool atStartIn(ProviderContainer container) =>
    container.read(threadProvider(search)).atStart;

void main() {
  group(
    "Given Search holding its page's card, taken at 14:02 between replies at 14:01 and 14:03, "
    'the page moving to chat 3 at 14:20 and coming back at 14:30 while the connection is down, '
    'a reply at 14:25 between, and more than a page of replies after it,',
    () {
      late HeldPages api;
      late ProviderContainer container;

      setUp(() async {
        api = HeldPages()
          ..pages[(2, null)] = wire.ChatPage(
            items: [reply(1), cardOf(2), reply(3)],
          );
        container = await openSearch(api);
        api.pages[(2, null)] = wire.ChatPage(
          items: [
            cardOf(30),
            moveOf('page:1:move2', from: 3, to: 2, movedAt: 30, standsAt: 30),
            reply(31),
            reply(32),
          ],
          before: 'older',
        );
        api.pages[(2, 'older')] = wire.ChatPage(
          items: [
            reply(1),
            moveOf('page:1:move', from: 2, to: 3, movedAt: 20, standsAt: 2),
            reply(3),
            reply(25),
          ],
        );
      });

      test(
        'when Search reads its newest page again as the connection comes back, '
        'then the thread starts again from that page, its history before it still to read.',
        () async {
          await startOver(api);

          expect(idsIn(container), ['page:1', 'page:1:move2', 'm31', 'm32']);
          expect(atStartIn(container), isFalse);
        },
      );

      test(
        'when Search reads its newest page again as the connection comes back and you go up, '
        "then the thread reads what lies between, the move's line in the old card's place "
        'and the reply at 14:25 before the card taken back.',
        () async {
          await startOver(api);
          await threadOf(container).loadOlder();

          expect(idsIn(container), [
            'm1',
            'page:1:move',
            'm3',
            'm25',
            'page:1',
            'page:1:move2',
            'm31',
            'm32',
          ]);
        },
      );
    },
  );

  test(
    "Given Search holding its page's card, taken at 14:02 between replies at 14:01 and 14:03, "
    'and more than a page of replies after it while the connection is down, the page never moving, '
    'when Search reads its newest page again as the connection comes back, '
    'then the thread starts again from that page, its history before it still to read.',
    () async {
      final api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [reply(1), cardOf(2), reply(3)],
        );
      final container = await openSearch(api);
      api.pages[(2, null)] = wire.ChatPage(
        items: [reply(31), reply(32)],
        before: 'older',
      );

      await startOver(api);

      expect(idsIn(container), ['m31', 'm32']);
      expect(atStartIn(container), isFalse);
    },
  );

  test(
    "Given Search holding its page's card, taken at 14:02 between replies at 14:01 and 14:03, "
    'and a reply at 14:04 while the connection is down, '
    'when Search reads its newest page again as the connection comes back, '
    'its page beginning at the card, '
    'then the thread holds each item once, the reply at 14:04 after them, from its start.',
    () async {
      final api = HeldPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [reply(1), cardOf(2), reply(3)],
        );
      final container = await openSearch(api);
      api.pages[(2, null)] = wire.ChatPage(
        items: [cardOf(2), reply(3), reply(4)],
        before: 'older',
      );

      await startOver(api);

      expect(idsIn(container), ['m1', 'page:1', 'm3', 'm4']);
      expect(atStartIn(container), isTrue);
    },
  );
}
