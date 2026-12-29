import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';

/// The chat the server's launch answers with, whose agent is `t9`.
const launched = ChatId(9);

/// A launch that answers after the test lets its rail event arrive.
class HeldLaunch extends FakeApi {
  final ready = Completer<void>();

  @override
  Future<wire.AgentView> launch(
    wire.LaunchRequest request, {
    String? sendId,
  }) async {
    final agent = await super.launch(request, sendId: sendId);
    await ready.future;
    return agent;
  }
}

/// The rows' event that lists the launched chat, with [agentId] as its
/// agent.
wire.ChatListEvent listed({String? agentId}) => wire.ChatListEvent(
  kind: wire.ChatListEventKind.added,
  row: retryFixRow(name: null).copyWith(chatId: 9, agentId: agentId),
);

/// The rows' event that drops the launched chat.
final dropped = wire.ChatListEvent(
  kind: wire.ChatListEventKind.removed,
  chatId: 9,
);

/// Starts Claude in a new chat, as the first message does.
Future<ChatId> launch(ServerBackend backend) => backend.launch(
  kind: AgentKind.claude,
  folder: '/scratch/kestrel',
  task: 'Hello.',
  seed: 'as56',
);

/// Watches the rail's rows over [api], until the test ends.
Future<ServerBackend> watchRows(FakeApi api) async {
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
  return backend;
}

void main() {
  test("Given the server refusing a launch in a folder that isn't there, "
      "when a new chat's agent is started, "
      "then it is refused, with the server's reason (A425).", () async {
    final api = FakeApi()
      ..launchRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'no folder at /scratch/kestrel',
      );
    final backend = ServerBackend(api);

    final refused = await launch(
      backend,
    ).then<Object?>((_) => null, onError: (Object error) => error);

    expect(
      refused,
      isA<Refused>().having(
        (refused) => refused.reason,
        'reason',
        'No folder at /scratch/kestrel.',
      ),
    );
  });

  test('Given the server out of reach of hc, '
      "when a new chat's agent is started, "
      'then it fails as out of reach, not as refused (A425).', () async {
    final api = FakeApi()
      ..launchRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: 'hc is not running',
      );
    final backend = ServerBackend(api);

    final failed = await launch(
      backend,
    ).then<Object?>((_) => null, onError: (Object error) => error);

    expect(
      (refused: failed is Refused, outOfReach: failed is wire.AgentException),
      (refused: false, outOfReach: true),
    );
  });

  test('Given a launched chat its rows listed without an agent, '
      'when you press its stop key, '
      'then the key fails as having no agent.', () async {
    final api = FakeApi();
    final backend = await watchRows(api);
    await launch(backend);
    await api.list(listed());

    final pressed = backend.interrupt(launched);

    await expectLater(pressed, throwsStateError);
  });

  test('Given a launched chat its rows listed and then dropped, '
      'when you press its stop key, '
      'then the key fails as having no agent.', () async {
    final api = FakeApi();
    final backend = await watchRows(api);
    await launch(backend);
    await api.list(listed(agentId: 't9'));
    await api.list(dropped);

    final pressed = backend.interrupt(launched);

    await expectLater(pressed, throwsStateError);
  });

  test(
    'Given a launched chat its rows listed before its launch answered, and then dropped, '
    'when you press its stop key, '
    'then the key fails as having no agent.',
    () async {
      final api = HeldLaunch();
      final backend = await watchRows(api);
      final started = launch(backend);
      await api.list(listed(agentId: 't9'));
      api.ready.complete();
      await started;
      await api.list(dropped);

      final pressed = backend.interrupt(launched);

      await expectLater(pressed, throwsStateError);
    },
  );

  test('Given a new chat named Plan the release, '
      'when its agent starts, '
      'then the launch carries Plan the release as its name.', () async {
    final api = FakeApi();

    await ServerBackend(api).launch(
      kind: AgentKind.claude,
      folder: '/scratch/kestrel',
      task: 'Hello.',
      seed: 'as56',
      name: 'Plan the release',
    );

    expect(api.launchRequests.single.name, 'Plan the release');
  });

  test('Given a new chat left unnamed, '
      'when its agent starts, '
      'then the launch carries no name.', () async {
    final api = FakeApi();

    await launch(ServerBackend(api));

    expect(api.launchRequests.single.name, isNull);
  });
}
