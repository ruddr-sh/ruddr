import 'dart:async';

import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/backend/server_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';

/// The chat the server's launch answers with, whose agent is `t9`.
const launched = ChatId(9);

/// A launch that answers after the test lets its rail event arrive.
class HeldLaunch extends FakeApi {
  final ready = Completer<void>();

  @override
  Future<wire.AgentView> launch(wire.LaunchRequest request) async {
    final agent = await super.launch(request);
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
  folder: '/scratch/herdr',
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
  test('Given a launched chat its rows listed without an agent, '
      'when you send to it, '
      'then the message fails as having no agent.', () async {
    final api = FakeApi();
    final backend = await watchRows(api);
    await launch(backend);
    await api.list(listed());

    final sent = backend.send(launched, 'Both widths, please.');

    await expectLater(sent, throwsStateError);
  });

  test('Given a launched chat its rows listed and then dropped, '
      'when you send to it, '
      'then the message fails as having no agent.', () async {
    final api = FakeApi();
    final backend = await watchRows(api);
    await launch(backend);
    await api.list(listed(agentId: 't9'));
    await api.list(dropped);

    final sent = backend.send(launched, 'Both widths, please.');

    await expectLater(sent, throwsStateError);
  });

  test(
    'Given a launched chat its rows listed before its launch answered, and then dropped, '
    'when you send to it, '
    'then the message fails as having no agent.',
    () async {
      final api = HeldLaunch();
      final backend = await watchRows(api);
      final started = launch(backend);
      await api.list(listed(agentId: 't9'));
      api.ready.complete();
      await started;
      await api.list(dropped);

      final sent = backend.send(launched, 'Both widths, please.');

      await expectLater(sent, throwsStateError);
    },
  );
}
