import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver, heard;

void main() {
  group("Given your two messages in Search's queue on the server,", () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()
        ..pulls[2] = wire.PulledMessages(
          text: 'And the same in dark theme.\nThen the phone width.',
          images: [],
        );
    });

    test('when Up pulls them back, '
        "then the server is asked to pull Search's queue back.", () async {
      await backendOver(api).pullQueue(ChatState.search.id);

      expect(api.calls, [
        ['pullQueue', 2],
      ]);
    });

    test('when Up pulls them back, '
        'then their text comes back as the server answered it.', () async {
      final pulled = await backendOver(api).pullQueue(ChatState.search.id);

      expect(
        pulled,
        const PulledMessages(
          text: 'And the same in dark theme.\nThen the phone width.',
        ),
      );
    });
  });

  test(
    "Given your message with two screenshots in Search's queue on the server, "
    'when Up pulls it back, '
    'then its words come back with both images, by their ids, in order.',
    () async {
      final api = FakeApi()
        ..pulls[2] = wire.PulledMessages(
          text: 'Both widths, side by side.',
          images: [
            '20261106T143000.000Z-search-light.png',
            '20261106T143000.001Z-search-dark.png',
          ],
        );

      final pulled = await backendOver(api).pullQueue(ChatState.search.id);

      expect(
        pulled,
        const PulledMessages(
          text: 'Both widths, side by side.',
          images: [
            '20261106T143000.000Z-search-light.png',
            '20261106T143000.001Z-search-dark.png',
          ],
        ),
      );
    },
  );

  test("Given nothing of yours in Search's queue on the server, "
      'when Up pulls it back, '
      'then nothing comes back.', () async {
    final api = FakeApi();

    final pulled = await backendOver(api).pullQueue(ChatState.search.id);

    expect(pulled, isNull);
  });

  test("Given a dialog open in Search's agent, "
      'when Up pulls its queue back, '
      "then the pull is refused in the server's words.", () async {
    final api = FakeApi()
      ..pullRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.blocked,
        message: 'a dialog is open in t8: Up would move its choice',
      );

    final pull = backendOver(api).pullQueue(ChatState.search.id);

    await expectLater(
      pull,
      throwsA(
        isA<Refused>().having(
          (it) => it.reason,
          'reason',
          'A dialog is open in t8: Up would move its choice.',
        ),
      ),
    );
  });

  group("Given Search's thread followed, with your message queued,", () {
    late FakeApi api;
    late List<ThreadChange> changes;

    setUp(() async {
      api = FakeApi();
      changes = heard(backendOver(api).watchThread(ChatState.search.id));
      await pumpEventQueue();
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.resync,
          items: [
            itemOfKind(
              wire.ChatItemKind.userText,
              text: 'And the same in dark theme.',
              queued: true,
            ),
          ],
        ),
      );
    });

    test('when the stream says Up pulled it back, '
        'then the thread hears it was pulled back.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          removedIds: ['i-1'],
          pulledIds: ['i-1'],
        ),
      );

      expect(changes.last.pulled, ['i-1']);
    });

    test('when the stream says the agent took it, '
        'then the thread hears nothing was pulled back.', () async {
      await api.tell(
        2,
        wire.ChatEvent(
          kind: wire.ChatEventKind.items,
          removedIds: ['i-1'],
          pulledIds: [],
        ),
      );

      expect(changes.last.pulled, isEmpty);
    });
  });
}
