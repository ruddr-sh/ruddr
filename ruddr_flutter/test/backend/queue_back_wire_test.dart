import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThreadId;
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

  group(
    "Given a message of yours with a screenshot in Search's composer's queue on the server, and a reply in its thread 7's,",
    () {
      late FakeApi api;

      setUp(
        () => api = FakeApi()
          ..boxPulls[(2, null)] = [
            wire.PulledMessage(
              id: 'live:q:1',
              was: [],
              text: 'And the same in dark theme.',
              images: ['20261106T143000.000Z-search-dark.png'],
            ),
          ]
          ..boxPulls[(2, 7)] = [
            wire.PulledMessage(
              id: 'live:q:2',
              was: ['live:q:0'],
              text: 'And the phone?',
              images: [],
            ),
          ],
      );

      test(
        "when Up in Search's composer pulls its queue back, "
        'then the message comes back alone, by its id, with its image.',
        () async {
          final pulled = await backendOver(
            api,
          ).pullQueueOf(ChatState.search.id);

          expect(pulled, const [
            PulledMessage(
              id: 'live:q:1',
              text: 'And the same in dark theme.',
              images: ['20261106T143000.000Z-search-dark.png'],
            ),
          ]);
        },
      );

      test(
        "when Up in the thread's box pulls its queue back, "
        'then the reply comes back alone, by its id and the one it stood under before.',
        () async {
          final pulled = await backendOver(
            api,
          ).pullQueueOf(ChatState.search.id, thread: const ChatThreadId(7));

          expect(pulled, const [
            PulledMessage(
              id: 'live:q:2',
              was: ['live:q:0'],
              text: 'And the phone?',
            ),
          ]);
        },
      );
    },
  );

  group("Given Search's model followed, with your message queued,", () {
    late FakeApi api;
    late List<ChatModelChange> changes;

    setUp(() async {
      api = FakeApi();
      changes = heard(backendOver(api).watchModels());
      await pumpEventQueue();
      await api.tellModel(
        wireModelOf(
          2,
          turn: wire.ChatTurn(
            items: [
              itemOfKind(
                wire.ChatItemKind.userText,
                text: 'And the same in dark theme.',
                queued: true,
              ),
            ],
          ),
        ),
      );
    });

    test("when the server queues an ask you sent from a review's sheet, "
        'then the thread hears that it is one.', () async {
      await api.tellModels(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.items,
          chatId: 2,
          items: [
            itemOfKind(
              wire.ChatItemKind.userText,
              text: 'Look at the tests first.',
              queued: true,
            ).copyWith(id: 'i-2', fromAsk: true),
          ],
        ),
      );

      final item = threadChangesIn(changes).single.items.single as YourMessage;
      expect(item.fromAsk, isTrue);
    });

    test('when the server says it went back in the queue under a new id, '
        'then the thread hears what it stood as until then.', () async {
      await api.tellModels(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.items,
          chatId: 2,
          items: [
            itemOfKind(
              wire.ChatItemKind.userText,
              text: 'And the same in dark theme.',
              queued: true,
            ).copyWith(id: 'i-2', was: 'i-1'),
          ],
          removedIds: ['i-1'],
          pulledIds: ['i-1'],
        ),
      );

      final change = threadChangesIn(changes).single;
      final item = change.items.single as YourMessage;
      expect((now: item.id, was: item.was), (now: 'i-2', was: 'i-1'));
    });

    test('when the server says Up pulled it back, '
        'then the thread hears it was pulled back.', () async {
      await api.tellModels(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.items,
          chatId: 2,
          removedIds: ['i-1'],
          pulledIds: ['i-1'],
        ),
      );

      expect(threadChangesIn(changes).single.pulled, ['i-1']);
    });

    test('when the server says the agent took it, '
        'then the thread hears nothing was pulled back.', () async {
      await api.tellModels(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.items,
          chatId: 2,
          removedIds: ['i-1'],
          pulledIds: [],
        ),
      );

      final change = threadChangesIn(changes).single;
      expect((change.gone.join(', '), change.pulled.join(', ')), ('i-1', ''));
    });
  });
}
