import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat_map.dart';
import 'package:ruddr_flutter/src/shell/chat_map_state.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../backend/server_backend_test.dart' show backendOver;
import '../support/fake_api.dart';
import '../support/fixtures.dart';

// A chat's map (S119), as the app reads it over the wire and keeps it as
// the chat's stream tells what changed (A105): what the stream told is
// never lost to a read's answer that is older than it.

/// Search's id on the wire.
const search = 2;

/// A map whose stretch [first] is [day]'s, at 10:00 for an hour, on the
/// page [cursor], [messages] bubbles, two runs and a line, the day starting
/// in it.
wire.ChatMap mapOf(
  String day, {
  int first = 0,
  String? cursor,
  int messages = 3,
}) {
  final at = DateTime.parse('${day}T10:00:00Z');
  return wire.ChatMap(
    first: first,
    stretches: [
      wire.MapStretch(
        cursor: cursor,
        from: at,
        to: at.add(const Duration(hours: 1)),
        messages: messages,
        runs: 2,
        lines: 1,
      ),
    ],
    days: [wire.MapDay(day: day, stretch: first, itemId: day, at: at)],
  );
}

/// A server whose next read of a chat's map waits for [mapAnswer] once set,
/// and answers with the map as it was asked for.
class HeldMapApi extends FakeApi {
  Completer<void>? mapAnswer;

  @override
  Future<wire.ChatMap> chatMap(int chatId) async {
    final map = await super.chatMap(chatId);
    await mapAnswer?.future;
    return map;
  }
}

/// Search's thread open over [api], and its map read, as its view does.
Future<ProviderContainer> openSearch(FakeApi api) async {
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backendOver(api))],
  );
  container.listen(chatMapProvider(ChatState.search.id), (_, _) {});
  container.listen(threadProvider(ChatState.search.id), (_, _) {});
  await pumpEventQueue();
  await api.tell(search, wire.ChatEvent(kind: wire.ChatEventKind.resync));
  return container;
}

/// Search's map in [container], as its thread's scrollbar takes it.
ChatMap? mapIn(ProviderContainer container) =>
    container.read(chatMapProvider(ChatState.search.id));

void main() {
  test(
    "Given the server's map of Search, yesterday's stretch on the page p1, "
    'when the app reads it, '
    'then its cursor, its counts and its day come across the wire.',
    () async {
      final api = FakeApi()
        ..chatMapOf[search] = mapOf('2026-11-15', cursor: 'p1');

      final map = await backendOver(api).chatMap(ChatState.search.id);

      expect(
        map,
        ChatMap(
          stretches: [
            MapStretch(
              cursor: 'p1',
              from: DateTime.utc(2026, 11, 15, 10),
              to: DateTime.utc(2026, 11, 15, 11),
              messages: 3,
              runs: 2,
              lines: 1,
            ),
          ],
          days: [
            MapDay(
              day: '2026-11-15',
              stretch: 0,
              itemId: '2026-11-15',
              at: DateTime.utc(2026, 11, 15, 10),
            ),
          ],
        ),
      );
    },
  );

  test(
    'Given Search open, its map holding yesterday on the page p1, '
    'when its stream tells of a stretch for today, '
    'then its map keeps yesterday on p1 and adds today, on no page yet.',
    () async {
      final api = FakeApi()
        ..chatMapOf[search] = mapOf('2026-11-15', cursor: 'p1');
      final container = await openSearch(api);

      await api.tell(
        search,
        wire.ChatEvent(
          kind: wire.ChatEventKind.map,
          map: mapOf('2026-11-16', first: 1, messages: 5),
        ),
      );

      final map = mapIn(container)!;
      expect(
        [
          for (final (index, stretch) in map.stretches.indexed)
            (map.days[index].day, stretch.cursor, stretch.messages),
        ],
        [('2026-11-15', 'p1', 3), ('2026-11-16', null, 5)],
      );
    },
  );

  group(
    'Given Search open, its map holding yesterday, '
    'its stream started anew, and the read of its map that follows waiting,',
    () {
      late HeldMapApi api;
      late ProviderContainer container;
      late List<String> whileItWaits;

      setUp(() async {
        api = HeldMapApi()..chatMapOf[search] = mapOf('2026-11-15');
        container = await openSearch(api);
        api.mapAnswer = Completer<void>();
        await api.chats[search]!.last.close();
        await pumpEventQueue();
        await api.tell(search, wire.ChatEvent(kind: wire.ChatEventKind.resync));
      });

      group(
        'when its stream tells of today before that read, older, answers,',
        () {
          setUp(() async {
            await api.tell(
              search,
              wire.ChatEvent(
                kind: wire.ChatEventKind.map,
                map: mapOf('2026-11-16', first: 1, messages: 5),
              ),
            );
            whileItWaits = [for (final day in mapIn(container)!.days) day.day];
            api.mapAnswer!.complete();
            await pumpEventQueue();
          });

          test('then its map holds today while the read waits.', () {
            expect(whileItWaits, ['2026-11-15', '2026-11-16']);
          });

          test('then its map still holds today once the read answered.', () {
            expect(
              [for (final day in mapIn(container)!.days) day.day],
              ['2026-11-15', '2026-11-16'],
            );
          });
        },
      );
    },
  );
}
