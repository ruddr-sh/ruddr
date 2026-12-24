import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import 'server_backend_test.dart' show backendOver, heard;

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
}
