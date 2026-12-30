import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/wire.dart'
    show RefusedByServer, asRefused;

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';

class FailingApi extends FakeApi {
  FailingApi(this.failure);

  final wire.AgentException failure;

  @override
  Future<bool> sendToChat(
    int chatId,
    String text, {
    List<wire.ChatImage> images = const [],
    bool keepsDraft = false,
    List<wire.MessageChip>? chips,
    String? sendId,
    bool stopsLoop = false,
  }) async => throw asRefused(failure);

  @override
  Future<wire.AgentView> launch(
    wire.LaunchRequest request, {
    String? sendId,
  }) async => throw asRefused(failure);

  @override
  Future<wire.ApprovalAnswer> answer(
    String approvalId, {
    required bool allow,
  }) async => throw asRefused(failure);
}

void main() {
  test('Given a send refused because the agent is blocked, '
      'when the app sends to its listed agent, '
      'then the server error reaches the send failure path.', () async {
    final failure = wire.AgentException(
      kind: wire.AgentErrorKind.blocked,
      message: 'Answer the card first.',
    );
    final api = FailingApi(failure);
    final backend = ServerBackend(api);
    final watching = backend.watchChats().listen((_) {});
    addTearDown(watching.cancel);
    await pumpEventQueue();
    await api.list(
      wire.ChatListEvent(
        kind: wire.ChatListEventKind.snapshot,
        rows: [retryFixRow()],
      ),
    );

    final sent = backend.send(const ChatId(1), 'Both widths, please.');

    await expectLater(
      sent,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Answer the card first.',
        ),
      ),
    );
  });

  test(
    "Given hc's answer to a send lost on its way, typed or not, "
    'when the app sends to its listed agent, '
    'then the send fails with no refusal, as an answer the connection lost does.',
    () async {
      final failure = wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: "hc's core closed the connection.",
      );
      final api = FailingApi(failure);
      final backend = ServerBackend(api);
      final watching = backend.watchChats().listen((_) {});
      addTearDown(watching.cancel);
      await pumpEventQueue();
      await api.list(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.snapshot,
          rows: [retryFixRow()],
        ),
      );

      final sent = backend.send(const ChatId(1), 'Both widths, please.');

      await expectLater(sent, throwsA(isNot(isA<Refused>())));
    },
  );

  test(
    'Given a launch refused for a missing folder, '
    'when the first message starts the agent, '
    "then the launch is refused in the server's words, as a send is (A425's answer 1).",
    () async {
      final failure = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'Folder missing.',
      );
      final backend = ServerBackend(FailingApi(failure));

      final started = backend.launch(
        kind: AgentKind.claude,
        folder: '/missing',
        task: 'Hello.',
        seed: 'as56',
      );

      await expectLater(
        started,
        throwsA(
          isA<Refused>().having(
            (refused) => refused.reason,
            'reason',
            'Folder missing.',
          ),
        ),
      );
    },
  );

  test(
    'Given an answer refused by the server, '
    'when you allow the request, '
    "then the card's failure path gets the server's refusal, in its words (A426's answer 3).",
    () async {
      final failure = wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'Agent gone.',
      );
      final backend = ServerBackend(FailingApi(failure));
      final approval = Approval(
        id: 'push',
        summary: 'git push',
        requestedAt: DateTime.utc(2026, 11, 6),
      );

      final answered = backend.answer(const ChatId(1), approval, allow: true);

      await expectLater(
        answered,
        throwsA(
          isA<Refused>().having(
            (refused) => refused.reason,
            'reason',
            'Agent gone.',
          ),
        ),
      );
    },
  );

  test("Given the chats' models' stream, "
      "when the server's refusal terminates its source, "
      'then the backend forwards it and ends the stream.', () async {
    final api = FakeApi();
    final backend = ServerBackend(api, wait: (_) => Duration.zero);
    final errors = <Object>[];
    var done = false;
    final watching = backend.watchModels().listen(
      (_) {},
      onError: errors.add,
      onDone: () => done = true,
    );
    addTearDown(watching.cancel);
    await pumpEventQueue();
    final failure = wire.AgentException(
      kind: wire.AgentErrorKind.unauthorized,
      message: 'Not paired.',
    );

    api.modelStreams.single.addError(failure);
    await pumpEventQueue();

    expect(errors, [
      isA<RefusedByServer>().having(
        (refused) => refused.answer,
        'answer',
        same(failure),
      ),
    ]);
    expect(done, isTrue);
    expect(api.modelStreams, hasLength(1));
  });

  test('Given a launch returned its agent before the rail event arrived, '
      'when the next message follows the completed launch, '
      "then it goes to the launched agent's chat.", () async {
    final api = FakeApi();
    final backend = ServerBackend(api);
    final watching = backend.watchChats().listen((_) {});
    addTearDown(watching.cancel);
    await pumpEventQueue();
    await api.list(
      wire.ChatListEvent(
        kind: wire.ChatListEventKind.snapshot,
        rows: [retryFixRow()],
      ),
    );
    final chat = await backend.launch(
      kind: AgentKind.claude,
      folder: '/scratch/kestrel',
      task: 'Hello.',
      seed: 'as56',
    );

    Object? failure;
    try {
      await backend.send(chat, 'Both widths, please.');
    } catch (error) {
      failure = error;
    }

    expect(failure, isNull);
    expect(api.calls.last, ['sendToChat', 9, 'Both widths, please.']);
  });

  test(
    "Given the chats' models' stream receiving an event from a later server, "
    'when its JSON kind is unknown to the generated client, '
    "then the backend ignores it and accepts the next chat's model.",
    () async {
      final api = FakeApi();
      final backend = ServerBackend(api);
      final changes = <ChatModelChange>[];
      final listening = backend.watchModels().listen(changes.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();

      await api.tellModels(
        wire.ChatModelEvent.fromJson({
          'kind': 'futureEvent',
          'chatId': 2,
          'futureField': 'unused',
        }),
      );
      await api.tellModel(wireModelOf(2, turn: wire.ChatTurn(items: [])));

      expect(changes, [isA<ChatModelWhole>()]);
    },
  );
}
