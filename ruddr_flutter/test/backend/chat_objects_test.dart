import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

// A131: a chat whose row didn't change is the chat the app had, so that what
// draws it, as its kept view coming back, builds none of it anew; A181: as
// does a row the server tells again as it was, and one whose seenAt alone
// moved draws as it did.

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
  test('Given the server listing Search and Retry fix, '
      "when it tells Search's row again as it was, "
      "then the app's list holds the Search it had.", () async {
    final api = FakeApi();
    final lists = heard(backendOver(api).watchChats());
    await pumpEventQueue();
    await api.list(snapshotOf([searchRow(), retryFixRow()]));

    await api.list(
      wire.ChatListEvent(
        kind: wire.ChatListEventKind.changed,
        row: searchRow(),
      ),
    );

    final [..., before, after] = lists;
    expect(
      identical(
        before.singleWhere((each) => each.id == ChatState.search.id),
        after.singleWhere((each) => each.id == ChatState.search.id),
      ),
      isTrue,
    );
  });

  test(
    'Given the server listing Search and Retry fix, '
    "when it tells Search's row seen at 14:31 and nothing else moved, "
    "then the app's Search draws as the one it had, seen at 14:31.",
    () async {
      final api = FakeApi();
      final lists = heard(backendOver(api).watchChats());
      await pumpEventQueue();
      await api.list(snapshotOf([searchRow(), retryFixRow()]));

      await api.list(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.changed,
          row: searchRow().copyWith(seenAt: DateTime(2026, 11, 6, 14, 31)),
        ),
      );

      final [..., before, after] = lists;
      final had = before.singleWhere((each) => each.id == ChatState.search.id);
      final now = after.singleWhere((each) => each.id == ChatState.search.id);
      expect(
        (now.drawsAs(had), now.seenAt),
        (true, DateTime(2026, 11, 6, 14, 31)),
      );
    },
  );

  test('Given the server listing Search and Retry fix, '
      "when it tells Search's row with a new latest line, "
      "then the app's Search no longer draws as the one it had.", () async {
    final api = FakeApi();
    final lists = heard(backendOver(api).watchChats());
    await pumpEventQueue();
    await api.list(snapshotOf([searchRow(), retryFixRow()]));

    await api.list(
      wire.ChatListEvent(
        kind: wire.ChatListEventKind.changed,
        row: searchRow().copyWith(latestMessage: 'Both layouts are drawn.'),
      ),
    );

    final [..., before, after] = lists;
    final had = before.singleWhere((each) => each.id == ChatState.search.id);
    final now = after.singleWhere((each) => each.id == ChatState.search.id);
    expect(now.drawsAs(had), isFalse);
  });
}
