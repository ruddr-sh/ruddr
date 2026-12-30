import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart' show ServerLacks;
import 'package:ruddr_flutter/src/backend/server_backend.dart'
    show ServerBackend;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

// While nobody can see the window, its server sends it none of the chats'
// lines, and what the window holds comes again by its marks as you come back
// (A653; A460).

void main() {
  group("Given the chats' stream open, and chat 1 marked one,", () {
    late FakeApi api;
    late ValueNotifier<bool> rests;
    late Heard<ChatModelChange> changes;

    setUp(() async {
      api = FakeApi();
      rests = ValueNotifier(false);
      changes = Heard(
        backendOver(
          api,
        ).watchModels(holds: () => {const ChatId(1): 'one'}, rests: rests),
      );
      await pumpEventQueue();
    });

    group('when the window rests,', () {
      setUp(() async {
        rests.value = true;
        await pumpEventQueue();
      });

      test('then the server is let go of.', () {
        expect(api.modelStreams.single.hasListener, isFalse);
      });

      test('then nothing of the chats is said to follow any more.', () {
        expect(changes.said.last, isA<ChatModelsDropped>());
      });
    });

    test('when the window rests and you come back, '
        'then the stream opens again naming chat 1 by its mark.', () async {
      rests.value = true;
      await pumpEventQueue();

      rests.value = false;
      await pumpEventQueue();

      expect(api.modelsHolds, hasLength(2));
      expect(api.modelsHolds.last, {1: 'one'});
    });

    test('when the stream drops while the window rests, and you come back, '
        'then the stream opens once.', () async {
      rests.value = true;
      await pumpEventQueue();
      api.modelStreams.single.addError(const wire.WebSocketClosedException());
      await pumpEventQueue();

      rests.value = false;
      await pumpEventQueue();

      expect(api.modelsHolds, hasLength(2));
    });
  });

  group("Given the chats' stream, which a server older than Ruddr lacks,", () {
    late FakeApi api;
    late ValueNotifier<bool> rests;
    late ServerBackend backend;
    late List<Object> said;

    setUp(() async {
      api = FakeApi();
      rests = ValueNotifier(false);
      backend = backendOver(api);
      said = [];
      final listening = backend
          .watchModels(holds: () => const {}, rests: rests)
          .listen((_) {}, onError: said.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();
      api.modelStreams.single.addError(const ServerLacks('chats.watchModels'));
      await api.modelStreams.single.close();
      await pumpEventQueue();
    });

    test('when the window rests and you come back, '
        "then it isn't asked for again (A642).", () async {
      rests.value = true;
      await pumpEventQueue();

      rests.value = false;
      await pumpEventQueue();

      expect(
        (asked: api.modelsHolds.length, said: '$said'),
        (asked: 1, said: '[ServerLacks: chats.watchModels]'),
      );
    });

    test(
      'when the server is updated while the window rests, and you come back, '
      'then the stream opens.',
      () async {
        rests.value = true;
        await pumpEventQueue();
        backend.reach.heardAgain.value++;
        await pumpEventQueue();

        rests.value = false;
        await pumpEventQueue();

        expect(api.modelsHolds, hasLength(2));
      },
    );
  });
}
