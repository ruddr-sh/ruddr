import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

void main() {
  test('Given Search listed, '
      'when you name it, '
      'then the server is asked to name its chat so.', () async {
    final api = FakeApi();

    await backendOver(api).rename(ChatState.search.id, 'Search empty state');

    expect(api.calls, [
      ['rename', 2, 'Search empty state'],
    ]);
  });

  test('Given Search listed, '
      'when the window says you see it, as it shows, '
      'then the server is told you saw its chat, which shows.', () async {
    final api = FakeApi();

    await backendOver(api).seeChat(ChatState.search.id, shows: true);

    expect(api.calls, [
      ['seenChat', 2, true],
    ]);
  });

  test('Given Search named by you, '
      'when you clear its name, '
      "then the server is asked to clear its chat's name.", () async {
    final api = FakeApi();

    await backendOver(api).rename(ChatState.search.id, null);

    expect(api.calls, [
      ['rename', 2, null],
    ]);
  });

  test(
    'Given the server listing Search, and then telling a change of its row, '
    'when it lists every chat again, '
    'then the app hears that list as every chat listed again, and the change not.',
    () async {
      final api = FakeApi();
      final lists = heard(backendOver(api).watchChats());
      await pumpEventQueue();
      await api.list(snapshotOf([searchRow()]));
      await api.list(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.changed,
          row: searchRow().copyWith(name: 'Search empty state'),
        ),
      );

      await api.list(snapshotOf([searchRow()]));

      expect(
        [for (final list in lists.skip(1)) (list as ChatListing).resync],
        [false, true],
      );
    },
  );
}
