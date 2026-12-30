import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/phone_copy.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/phone_copy.dart';
import '../support/wire_fixtures.dart';
import 'decisions_test.dart' show changedTo, decisionsOf, p17Row, p3Row, p8Row;
import 'pages_test.dart'
    show decisionsPageRow, pageChangedTo, pagesOf, shellPageRow;
import 'server_backend_test.dart' show heard, searchRow, snapshotOf;

// What a phone keeps of your lists is what its window showed as Ruddr went
// behind (A619): one list, which each event of the server's moves once.

void main() {
  group('Given a paired phone, its window hearing its PC,', () {
    late FakeApi api;
    late PhoneCopy copy;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi();
      final phone = KeptPhone();
      copy = phone.copyBy('build-1');
      backend = ServerBackend(api, wait: (_) => Duration.zero, copy: copy);
      await backend.startPairing(
        keep: phone.keep,
        platform: TargetPlatform.android,
        phone: true,
      );
      await pumpEventQueue();
    });

    /// What the phone keeps as Ruddr goes behind now.
    Future<KeptCopy> kept() async {
      backend.keepCopy();
      await copy.written;
      return (await copy.read('token-1'))!;
    }

    test(
      'when P3 and P8 come, P8 is settled and P17 opens, and Ruddr goes behind, '
      'then the phone keeps the three as the window shows them.',
      () async {
        final lists = heard(backend.watchDecisions());
        await pumpEventQueue();
        api.decisionLists.last
          ..add(decisionsOf([p3Row(), p8Row()]))
          ..add(changedTo(p8Row(state: wire.DecisionState.settled)))
          ..add(changedTo(p17Row()));
        await pumpEventQueue();

        final read = await kept();
        final past = await read.past();

        final keeps = [
          for (final row in [...read.lists.decisions!.values, ...past])
            ?decisionOf(row),
        ];
        expect(keeps, unorderedEquals(lists.last));
        expect(
          {for (final decision in keeps) decision.code: decision.state},
          {
            'p3': DecisionState.waiting,
            'p8': DecisionState.settled,
            'p17': DecisionState.notBlocking,
          },
        );
      },
    );

    test(
      "when the decisions page comes, it's at v3 and the shell page opens, and Ruddr goes behind, "
      'then the phone keeps both as the window shows them.',
      () async {
        final lists = heard(backend.watchAgentPages());
        await pumpEventQueue();
        api.pageLists.last
          ..add(pagesOf([decisionsPageRow()]))
          ..add(pageChangedTo(decisionsPageRow(latestVersion: 3)))
          ..add(pageChangedTo(shellPageRow()));
        await pumpEventQueue();

        final read = await kept();

        final keeps = [
          for (final row in read.lists.pages!.values) ?agentPageOf(row),
        ];
        expect(keeps, lists.last);
        expect(
          [for (final page in keeps) (page.topic, page.latestVersion)],
          [('decisions-page', 3), ('shell', 1)],
        );
      },
    );

    test(
      'when Retry fix and Search come, Retry fix is renamed and Search goes, and Ruddr goes behind, '
      'then the phone keeps Retry fix alone, by its new name, as the window shows it.',
      () async {
        final lists = heard(backend.watchChats());
        await pumpEventQueue();
        api.lists.last
          ..add(snapshotOf([retryFixRow(), searchRow()]))
          ..add(
            wire.ChatListEvent(
              kind: wire.ChatListEventKind.changed,
              row: retryFixRow(name: 'Retry window'),
            ),
          )
          ..add(
            wire.ChatListEvent(
              kind: wire.ChatListEventKind.removed,
              chatId: ChatState.search.id.value,
            ),
          );
        await pumpEventQueue();

        final read = await kept();

        expect(
          (
            shown: [for (final chat in lists.last) chat.name].join(', '),
            kept: [
              for (final row in read.lists.rows!.values) row.name,
            ].join(', '),
          ),
          (shown: 'Retry window', kept: 'Retry window'),
        );
      },
    );

    test(
      'when Search comes and is kept, you see it up to 14:10, the server says so back, and Ruddr goes behind, '
      'then the phone keeps it as seen then, though what the server said back moved nothing the window shows.',
      () async {
        final seen = DateTime.utc(2026, 11, 6, 14, 10);
        final lists = heard(backend.watchChats());
        await pumpEventQueue();
        api.lists.last.add(snapshotOf([searchRow()]));
        await pumpEventQueue();
        await kept();
        await backend.seeChat(ChatState.search.id, upTo: seen);
        await pumpEventQueue();
        final shown = lists.length;

        api.lists.last.add(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.changed,
            row: searchRow().copyWith(seenAt: seen),
          ),
        );
        await pumpEventQueue();
        final read = await kept();

        expect(
          (
            moved: lists.length - shown,
            seenAt: read.lists.rows!.values.single.seenAt,
          ),
          (moved: 0, seenAt: seen),
        );
      },
    );
  });
}
