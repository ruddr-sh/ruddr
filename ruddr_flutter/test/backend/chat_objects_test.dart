import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

// A131: a chat whose row didn't change is the chat the app had, so that what
// draws it, as its kept view coming back, builds none of it anew.

void main() {
  test(
    'Given the server listing Search and Retry fix, '
    "when it tells a change of Retry fix's row, "
    "then the app's list holds the Search it had, and Retry fix as it changed.",
    () async {
      final api = FakeApi();
      final lists = heard(backendOver(api).watchChats());
      await pumpEventQueue();
      await api.list(snapshotOf([searchRow(), retryFixRow()]));

      await api.list(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.changed,
          row: retryFixRow(name: 'Retry fix, again'),
        ),
      );

      Chat of(List<Chat> list, ChatId chat) =>
          list.singleWhere((each) => each.id == chat);
      final [..., before, after] = lists;
      expect(
        (
          identical(
            of(before, ChatState.search.id),
            of(after, ChatState.search.id),
          ),
          of(after, ChatState.retryFix.id).name,
        ),
        (true, 'Retry fix, again'),
      );
    },
  );
}
