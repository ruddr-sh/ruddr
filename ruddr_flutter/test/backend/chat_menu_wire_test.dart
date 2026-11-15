import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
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

  group("Given the server's records of a fresh start,", () {
    test("when the app maps its agent's in its own chat, "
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

    test("when the app maps the reviewer's in its coordinator's chat, "
        'then it is where the reviewer started fresh.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.startedFresh,
        ).copyWith(id: 'fresh-2', toName: 'reviewer'),
      );

      expect(
        switch (item) {
          Pause(:final fresh, :final member) => (fresh, member),
          _ => null,
        },
        (true, 'reviewer'),
      );
    });
  });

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
}
