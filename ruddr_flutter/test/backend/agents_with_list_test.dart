import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/as_told.dart' show ListsAsTold;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/phone_copy.dart' show KeptCopy;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fake_api.dart';
import '../support/goals.dart' show codexKeepingGoals;
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver, heard, snapshotOf;

// Your agents come with your chats (A621): the chats' stream tells them
// ahead of its rows, so that no chat waits for a call of its own to say what
// its agent can do, on a start or a return. A server from before that tells
// its rows alone, once hc answers it, and is asked beside them.

void main() {
  group(
    'Given an app that opens on a server that tells its agents ahead of its chats, and never answers a call for them,',
    () {
      late FakeApi api;
      late List<List<Chat>> lists;

      setUp(() async {
        api = FakeApi()..descriptorsHeld = Completer<void>().future;
        final backend = backendOver(api);
        // As the window reads them, before it follows its chats.
        backend.agents().ignore();
        lists = heard(backend.watchChats());
        await pumpEventQueue();
      });

      test('when the server lists Retry fix, '
          'then the app lists it.', () async {
        await api.list(snapshotOf([retryFixRow()]));

        expect(_namesIn(lists.last), 'Retry fix');
      });
    },
  );

  test(
    'Given an app following the chats of a server that tells its agents ahead of them, and never answers a call for them, '
    'when the agents are read before any chat has come, as while the server waits for hc, '
    'then they are those it told.',
    () async {
      final api = FakeApi()..descriptorsHeld = Completer<void>().future;
      final backend = backendOver(api);
      heard(backend.watchChats());

      final agents = await backend.agents();

      expect(agents, agentsOf(api.agentDescriptors));
    },
  );

  test(
    'Given an app following the chats of a server from before A621, whose rows wait for hc, '
    'when the agents are read, '
    'then they are those its own call for them gives.',
    () async {
      final api = FakeApi()..tellsAgents = false;
      final backend = backendOver(api);
      heard(backend.watchChats());

      final agents = await backend.agents();

      expect(
        (agents, api.descriptorReads),
        (agentsOf(api.agentDescriptors), 1),
      );
    },
  );

  test('Given an app following the chats of a server from before A621, '
      'when the server lists Retry fix, '
      'then the app asks for the agents once, and lists it.', () async {
    final api = FakeApi()..tellsAgents = false;
    final lists = heard(backendOver(api).watchChats());
    await pumpEventQueue();

    await api.list(snapshotOf([retryFixRow()]));

    expect((_namesIn(lists.last), api.descriptorReads), ('Retry fix', 1));
  });

  test(
    'Given an app opening on a server from before A621 whose rows wait for hc, '
    'when its first read of the agents loses its connection, '
    'then the app reads the agents again while the rows are still waiting.',
    () async {
      final firstRead = Completer<void>();
      final api = FakeApi()
        ..tellsAgents = false
        ..descriptorsHeld = firstRead.future;
      final app = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backendOver(api))],
        retry: (count, _) => count == 0 ? Duration.zero : null,
      );
      app
        ..listen(chatsProvider, (_, _) {})
        ..listen(agentsProvider, (_, _) {});
      await pumpEventQueue();

      api.descriptorsHeld = null;
      firstRead.completeError(const SocketException('Connection closed'));
      await pumpEventQueue();

      expect(
        (app.read(agentsProvider).value, api.descriptorReads),
        (agentsOf(api.agentDescriptors), 2),
      );
    },
  );

  group(
    'Given an app that lists Retry fix, its Codex keeping no goal, from a server that tells its agents ahead of its chats,',
    () {
      late FakeApi api;
      late ProviderContainer app;
      late int startupReads;

      setUp(() async {
        api = FakeApi();
        app = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        app
          ..listen(chatsProvider, (_, _) {})
          ..listen(agentsProvider, (_, _) {})
          ..listen(agentModelsProvider, (_, _) {});
        await pumpEventQueue();
        await api.list(snapshotOf([retryFixRow()]));
        startupReads = api.descriptorReads;
      });

      test('when its connection drops, and the server lists Retry fix again, '
          'then the app asks for no agents.', () async {
        await api.drop();
        await api.list(snapshotOf([retryFixRow()]));

        expect(api.descriptorReads, startupReads);
      });

      test(
        'when its connection drops, and the server is back with Codex keeping one, '
        "then the app's Codex keeps one, with no call for the agents.",
        () async {
          api.agentDescriptors = _keepingGoals;
          await api.drop();
          await api.list(snapshotOf([retryFixRow()]));

          expect(
            (_codexKeepsGoals(app), api.descriptorReads),
            (true, startupReads),
          );
        },
      );

      test(
        'when its connection drops, and a server from before A621 takes its place, with Codex keeping one, '
        "then the app's Codex keeps one.",
        () async {
          api
            ..tellsAgents = false
            ..agentDescriptors = _keepingGoals;
          await api.drop();
          await api.list(snapshotOf([retryFixRow()]));

          expect(_codexKeepsGoals(app), isTrue);
        },
      );

      test(
        'when the server tells the same agents anew, as when what one starts on changed, '
        'then the app reads their models again (S743).',
        () async {
          final before = _modelReads(api);
          await api.list(
            wire.ChatListEvent(
              kind: wire.ChatListEventKind.agents,
              agents: [...api.agentDescriptors],
            ),
          );

          expect(_modelReads(api) - before, 1);
        },
      );
    },
  );

  group(
    'Given a phone that opens on the agents it kept, its Codex keeping no goal, and a PC whose Codex keeps one since,',
    () {
      late FakeApi api;
      late ProviderContainer phone;

      setUp(() {
        api = FakeApi();
        phone = ProviderContainer.test(
          overrides: [
            backendProvider.overrideWithValue(
              _openingOn(api, agents: api.agentDescriptors),
            ),
          ],
        );
        api.agentDescriptors = _keepingGoals;
      });

      /// The phone opens, and hears as much as the PC tells it.
      Future<void> opens() async {
        phone
          ..listen(chatsProvider, (_, _) {})
          ..listen(agentsProvider, (_, _) {});
        await pumpEventQueue();
      }

      test(
        'when the PC tells its agents ahead of its chats, and never answers a call for them, '
        "then the phone's Codex keeps one.",
        () async {
          api.descriptorsHeld = Completer<void>().future;

          await opens();

          expect(_codexKeepsGoals(phone), isTrue);
        },
      );

      test("when the PC's Ruddr is from before A621, and its rows wait for hc, "
          "then the phone's Codex keeps one.", () async {
        api.tellsAgents = false;

        await opens();

        expect(_codexKeepsGoals(phone), isTrue);
      });
    },
  );
}

/// The app over [api] on a phone that kept [agents] as Ruddr was last behind.
ServerBackend _openingOn(
  FakeApi api, {
  required List<wire.AgentDescriptor> agents,
}) => ServerBackend(
  api,
  wait: (_) => Duration.zero,
  kept: KeptCopy(
    ListsAsTold(agents: agents),
    past: () async => const [],
    chats: ({opens}) => const Stream.empty(),
  ),
);

/// The names of [chats], in order.
String _namesIn(List<Chat> chats) =>
    [for (final chat in chats) chat.name].join(', ');

/// The agents of a server whose Codex keeps a goal, on the wire.
final _keepingGoals = [
  for (final agent in codexKeepingGoals.all) wireDescriptorOf(agent),
];

bool _codexKeepsGoals(ProviderContainer app) =>
    app.read(agentProvider(AgentKind.codex)).can.contains(AgentCan.goals);

/// How many times the app read the agents' models.
int _modelReads(FakeApi api) =>
    api.calls.where((call) => call.first == 'models').length;
