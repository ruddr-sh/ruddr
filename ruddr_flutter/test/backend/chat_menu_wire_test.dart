import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

void main() {
  test("Given Retry fix's row archived at 14:21, "
      'when the app maps it, '
      'then the chat is archived since 14:21.', () {
    final chat = chatOf(
      retryFixRow().copyWith(archivedAt: DateTime.utc(2026, 11, 6, 14, 21)),
    );

    expect(
      (chat.archived, chat.archivedAt),
      (true, DateTime.utc(2026, 11, 6, 14, 21)),
    );
  });

  test("Given Retry fix's row from a server that says nothing of archiving, "
      'when the app maps it, '
      'then the chat is not archived.', () {
    final chat = chatOf(retryFixRow());

    expect(chat.archived, isFalse);
  });

  test("Given the server's record of an agent's fresh start, "
      "when the app maps it in the agent's own chat, "
      'then it is where the agent started fresh, of no member.', () {
    final item = itemOf(
      itemOfKind(wire.ChatItemKind.startedFresh).copyWith(id: 'fresh-1'),
    );

    expect(
      switch (item) {
        Pause(:final fresh, :final member) => (fresh, member),
        _ => null,
      },
      (true, null),
    );
  });

  test(
    "Given the coordinator's `ruddr agent fresh reviewer`, its team line from the server, naming chat 23, "
    'when the app maps it, '
    "then it is the coordinator's fresh start of reviewer, in chat 23.",
    () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.freshAgent).copyWith(
          id: 'fresh-call',
          text: '',
          toolCallId: 'call-fresh',
          toName: 'reviewer',
          toChatId: 23,
        ),
      );

      expect(
        switch (item) {
          TeamCall(:final kind, :final toName, :final toChat) => (
            kind,
            toName,
            toChat,
          ),
          _ => null,
        },
        (TeamCallKind.fresh, 'reviewer', ChatId(23)),
      );
    },
  );

  group('Given Search listed,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      heard(backend.watchChats());
      await pumpEventQueue();
      await api.list(snapshotOf([searchRow()]));
    });

    test('when you start it fresh, '
        'then the server is asked to start Search fresh.', () async {
      await backend.startFresh(ChatState.search.id);

      expect(api.calls, [
        ['startFresh', 2],
      ]);
    });

    test('when you start it fresh, '
        'then it starts fresh with no wait for its rest (L445).', () async {
      final waits = await backend.startFresh(ChatState.search.id);

      expect(waits, isFalse);
    });

    test('when you undo its fresh start, '
        "then the server is asked to undo Search's fresh start.", () async {
      await backend.undoFresh(ChatState.search.id);

      expect(api.calls, [
        ['undoFresh', 2],
      ]);
    });

    test('when you archive it, '
        'then the server is asked to archive Search.', () async {
      await backend.archive(ChatState.search.id);

      expect(api.calls, [
        ['archive', 2],
      ]);
    });

    test('when you reopen it, '
        'then the server is asked to reopen Search.', () async {
      await backend.reopen(ChatState.search.id);

      expect(api.calls, [
        ['reopen', 2],
      ]);
    });

    test('when you delete it, '
        'then the server is asked to delete Search.', () async {
      await backend.deleteChat(ChatState.search.id);

      expect(api.calls, [
        ['deleteChat', 2],
      ]);
    });
  });

  group(
    "Given Search listed, the server answering its Start fresh with its agent as it runs, which starts fresh at its rest,",
    () {
      late FakeApi api;
      late ServerBackend backend;

      setUp(() async {
        api = FakeApi()..freshAtRest = true;
        backend = backendOver(api);
        heard(backend.watchChats());
        await pumpEventQueue();
        await api.list(snapshotOf([searchRow()]));
      });

      test('when you start it fresh, '
          'then it waits for its rest (L445).', () async {
        final waits = await backend.startFresh(ChatState.search.id);

        expect(waits, isTrue);
      });
    },
  );

  group(
    "Given Search listed, the server refusing what its menu asks with \"Search's agent has reported no session yet: start it fresh once it has\",",
    () {
      late FakeApi api;
      late ServerBackend backend;

      setUp(() async {
        api = FakeApi()
          ..chatMenuRefusal = wire.AgentException(
            kind: wire.AgentErrorKind.running,
            message:
                "Search's agent has reported no session yet: start it fresh "
                'once it has',
          );
        backend = backendOver(api);
        heard(backend.watchChats());
        await pumpEventQueue();
        await api.list(snapshotOf([searchRow()]));
      });

      test('when you start it fresh, '
          "then the refusal comes in the server's words.", () async {
        final refusal = await backend
            .startFresh(ChatState.search.id)
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
          "Search's agent has reported no session yet: start it fresh once it has",
        );
      });

      test('when you pause it, '
          "then the refusal comes in the server's words.", () async {
        final refusal = await backend
            .pause(ChatState.search.id)
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
          "Search's agent has reported no session yet: start it fresh once it has",
        );
      });

      test('when you undo its fresh start, '
          "then the refusal comes in the server's words.", () async {
        final refusal = await backend
            .undoFresh(ChatState.search.id)
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
          "Search's agent has reported no session yet: start it fresh once it has",
        );
      });

      test('when you rename it Sync, '
          "then the refusal comes in the server's words (A426).", () async {
        final refusal = await backend
            .rename(ChatState.search.id, 'Sync')
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
          "Search's agent has reported no session yet: start it fresh once it has",
        );
      });

      test('when you pick Opus at high effort for it, '
          "then the refusal comes in the server's words (A426).", () async {
        final refusal = await backend
            .pick(ChatState.search.id, const RunsOn('Opus', 'high'))
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
          "Search's agent has reported no session yet: start it fresh once it has",
        );
      });

      test('when you pin it to its subscription, '
          "then the refusal comes in the server's words (A426).", () async {
        final refusal = await backend
            .pinSubscription(ChatState.search.id, pinned: true)
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
          "Search's agent has reported no session yet: start it fresh once it has",
        );
      });

      test('when you turn its idle rule on, '
          "then the refusal comes in the server's words (A426).", () async {
        final refusal = await backend
            .setAutoCompact(ChatState.search.id, on: true)
            .then<Object?>((_) => null, onError: (Object error) => error);

        expect(
          switch (refusal) {
            Refused(:final reason) => reason,
            _ => refusal,
          },
          "Search's agent has reported no session yet: start it fresh once it has",
        );
      });
    },
  );

  group(
    "Given Search listed with its Allow? to push, the server refusing its answer with \"hc hasn't told this server its terminals yet\", as while hc is out of reach,",
    () {
      late ServerBackend backend;

      setUp(() async {
        final api = FakeApi()
          ..answerRefusal = wire.AgentException(
            kind: wire.AgentErrorKind.unavailable,
            message: "hc hasn't told this server its terminals yet",
          );
        backend = backendOver(api);
        heard(backend.watchChats());
        await pumpEventQueue();
        await api.list(snapshotOf([searchRow()]));
      });

      test(
        'when you allow it, '
        "then the refusal comes in the server's words, as one that passes (A426's answer 3).",
        () async {
          final refusal = await backend
              .answer(
                ChatState.search.id,
                Approval(
                  id: 'push',
                  summary: 'git push origin fix/sync-retry',
                  requestedAt: DateTime.utc(2026, 11, 6, 14, 30),
                ),
                allow: true,
              )
              .then<Object?>((_) => null, onError: (Object error) => error);

          expect(
            switch (refusal) {
              Refused(:final reason, :final passes) => (reason, passes),
              _ => refusal,
            },
            ("hc hasn't told this server its terminals yet", true),
          );
        },
      );
    },
  );
}
