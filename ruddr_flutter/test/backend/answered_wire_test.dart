import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/answered_thread.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;

import '../support/fake_api.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

// Where a chat's agent answered your notes comes with its row and its model
// (S356; A236): a review's note's, a page's note's and a decision's, the
// newest first, as the server tells them; one of a kind this app doesn't
// know is left out.

/// The threads where Search's agent answered you, as the server tells
/// them: your note on the decisions page at 14:41, on P8 at 14:40, and one
/// of a kind from a server after this app at 14:39.
final _told = [
  wire.AnsweredThread(
    kind: wire.AnsweredThreadKind.page,
    title: 'Decisions page',
    at: DateTime.utc(2026, 11, 6, 14, 41),
    pageId: 1,
    note: 'n1',
  ),
  wire.AnsweredThread(
    kind: wire.AnsweredThreadKind.decision,
    title: 'shell/p8',
    at: DateTime.utc(2026, 11, 6, 14, 40),
    decisionId: 8,
    note: 'n1',
  ),
  wire.AnsweredThread(
    kind: wire.AnsweredThreadKind.unknown,
    title: 'Something newer',
    at: DateTime.utc(2026, 11, 6, 14, 39),
    note: 'n2',
  ),
];

/// The page's and the decision's as the window holds them.
final _held = [
  AnsweredThread(
    kind: AnsweredKind.page,
    title: 'Decisions page',
    at: DateTime.utc(2026, 11, 6, 14, 41),
    note: 'n1',
    page: const PageId(1),
  ),
  AnsweredThread(
    kind: AnsweredKind.decision,
    title: 'shell/p8',
    at: DateTime.utc(2026, 11, 6, 14, 40),
    note: 'n1',
    decision: const DecisionId(8),
  ),
];

void main() {
  test(
    "Given Search's row from the server with the threads where its agent answered you, a page's, a decision's and one of a kind this app doesn't know, "
    'when its snapshot comes, '
    "then Search's chat holds the page's and the decision's, the newest first.",
    () async {
      final api = FakeApi();
      final lists = heard(backendOver(api).watchChats());
      await pumpEventQueue();

      await api.list(
        snapshotOf([searchRow().copyWith(answeredThreads: _told)]),
      );
      await pumpEventQueue();

      expect(lists.last.single.answeredThreads, _held);
    },
  );

  test(
    "Given Search's model from the server, "
    'when the server tells the threads where its agent answered you, a page\'s, a decision\'s and one of a kind this app doesn\'t know, '
    "then the models' stream tells Search's page's and decision's, the newest first.",
    () async {
      final api = FakeApi()..pages[(2, null)] = wire.ChatPage(items: []);
      final changes = heard(backendOver(api).watchModels());
      await pumpEventQueue();

      api.modelStreams.last.add(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.answered,
          chatId: 2,
          answeredThreads: _told,
        ),
      );
      await pumpEventQueue();

      final told = changes.whereType<ChatAnsweredChanged>().single;
      expect([told.chat, ...told.answered], [const ChatId(2), ..._held]);
    },
  );
}
