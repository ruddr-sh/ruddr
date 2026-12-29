import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

/// The chat that shows, told again as the chats' models' stream opens
/// again (S520): a server that restarted, as after an install, reads the
/// chat the owner has open first, which the window told it before it
/// went.
void main() {
  /// Search's seens the server was told, in order: its chat and whether it
  /// shows.
  List<List<Object?>> seensOf(FakeApi api) => [
    for (final call in api.calls)
      if (call.first == 'seenChat') call,
  ];

  group(
    "Given the chats' models followed, Search listed, and the window telling the server Search shows,",
    () {
      late FakeApi api;
      late Backend backend;

      setUp(() async {
        api = FakeApi()..pages[(2, null)] = wire.ChatPage(items: []);
        backend = backendOver(api);
        heard(backend.watchModels());
        await pumpEventQueue();
        await backend.seeChat(ChatState.search.id, shows: true);
      });

      test("when the models' stream drops and opens again, listing Search, "
          'then the server is told again that Search shows.', () async {
        await api.modelStreams.last.close();
        await pumpEventQueue();

        expect(seensOf(api), [
          ['seenChat', 2, true],
          ['seenChat', 2, true],
        ]);
      });

      test(
        "when it's told you saw Search's news up to 14:10, and the models' stream drops and opens again, "
        'then the server is told again that Search shows, up to 14:10 alone (S830).',
        () async {
          final drawn = DateTime.utc(2026, 11, 6, 14, 10);

          await backend.seeChat(ChatState.search.id, upTo: drawn);
          await api.modelStreams.last.close();
          await pumpEventQueue();

          expect(seensOf(api).last, ['seenChat', 2, true, drawn]);
        },
      );

      test(
        "when it's told you saw Search's news as it came, and the models' stream drops and opens again, "
        'then the server is told again that Search shows (A512).',
        () async {
          await backend.seeChat(ChatState.search.id);
          await api.modelStreams.last.close();
          await pumpEventQueue();

          expect(seensOf(api), [
            ['seenChat', 2, true],
            ['seenChat', 2, null],
            ['seenChat', 2, true],
          ]);
        },
      );
    },
  );

  group(
    "Given the chats' models followed, Search listed, and the window telling the server Search shows, then that it stopped showing,",
    () {
      late FakeApi api;

      setUp(() async {
        api = FakeApi()..pages[(2, null)] = wire.ChatPage(items: []);
        final backend = backendOver(api);
        heard(backend.watchModels());
        await pumpEventQueue();
        await backend.seeChat(ChatState.search.id, shows: true);
        await backend.seeChat(ChatState.search.id, shows: false);
      });

      test("when the models' stream drops and opens again, listing Search, "
          'then the server is told nothing more.', () async {
        await api.modelStreams.last.close();
        await pumpEventQueue();

        expect(seensOf(api), [
          ['seenChat', 2, true],
          ['seenChat', 2, false],
        ]);
      });
    },
  );

  test(
    'Given Search listed, with news for you at 14:10, '
    "when you leave it having drawn that, and its row says news at 14:11, before this device's own time, "
    'then you last saw it at 14:10, so what came since is news here too (S830).',
    () async {
      final drawn = DateTime.utc(2026, 11, 6, 14, 10);
      final api = FakeApi()..pages[(2, null)] = wire.ChatPage(items: []);
      final backend = backendOver(api);
      final lists = heard(backend.watchChats());
      await api.list(snapshotOf([searchRow().copyWith(forYouAt: drawn)]));

      await backend.seeChat(ChatState.search.id, shows: false, upTo: drawn);
      api.send(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.changed,
          row: searchRow().copyWith(
            forYouAt: drawn.add(const Duration(minutes: 1)),
          ),
        ),
      );
      await pumpEventQueue();

      expect(lists.last.single.seenAt?.toUtc(), drawn);
    },
  );
}
