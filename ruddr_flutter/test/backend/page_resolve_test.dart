import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'pages_test.dart'
    show pageEntryCame, ruleNote, ruleReply, ruleWrite, v2Snapshot;
import 'server_backend_test.dart' show backendOver;

// You resolve a page's thread from its card's head (L117; decisions.md,
// *The agent resolves a note with the version that answers it*): the
// app's own call, pages.resolveNote, and its resolve, yours, on the wire.

/// A resolve of n1 at 14:40 UTC up to [upTo], [yours] or its agent's.
wire.PageEntry ruleResolve({required int upTo, bool? yours}) => wire.PageEntry(
  kind: wire.PageEntryKind.resolve,
  at: DateTime.utc(2026, 11, 6, 14, 40),
  note: 'n1',
  upTo: upTo,
  yours: yours,
);

void main() {
  group('Given the decisions page on the server, n1 open on it,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test(
      'when you resolve n1, '
      'then the server is asked to resolve n1 on the page, as you.',
      () async {
        await backend.resolvePageNote(const PageId(1), 'n1');

        expect(api.calls, [
          ['resolvePageNote', 1, 'n1'],
        ]);
      },
    );

    test('when you resolve n1, '
        'then its entry is a resolve of n1 that is yours.', () async {
      final entry = await backend.resolvePageNote(const PageId(1), 'n1');

      expect(
        (entry.kind, entry.note, entry.byYou),
        (PageEntryKind.resolve, 'n1', true),
      );
    });
  });

  group(
    "Given the decisions page's stream from the server, its snapshot n1, your write in it and its agent's reply,",
    () {
      late FakeApi api;
      late Heard<AgentPageView> views;

      setUp(() async {
        api = FakeApi();
        views = Heard(backendOver(api).watchAgentPage(const PageId(1)));
        api.pageViews[1]!.last.add(
          v2Snapshot(thread: [ruleNote(), ruleWrite(), ruleReply()]),
        );
        await views.next;
      });

      test('when your resolve of n1 up to your write comes, '
          "then n1 is resolved, its resolve yours.", () async {
        api.pageViews[1]!.last.add(
          pageEntryCame(ruleResolve(upTo: 2, yours: true)),
        );
        final view = await views.next;

        final n1 = view.notes.single;
        expect((n1.open, n1.thread.last.byYou), (false, true));
      });

      test("when its agent's resolve of n1 up to your write comes, "
          "then n1 is resolved, its resolve its agent's.", () async {
        api.pageViews[1]!.last.add(pageEntryCame(ruleResolve(upTo: 2)));
        final view = await views.next;

        final n1 = view.notes.single;
        expect((n1.open, n1.thread.last.byYou), (false, false));
      });
    },
  );

  test('Given the server refusing to resolve n1, resolved already, '
      'when you resolve n1, '
      "then it is refused, with the server's reason.", () async {
    final api = FakeApi()
      ..pageRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: 'decisions-page/n1 is resolved already',
      );
    final backend = backendOver(api);

    final refused = await backend
        .resolvePageNote(const PageId(1), 'n1')
        .then<Object?>((_) => null, onError: (Object error) => error);

    expect(
      refused,
      isA<Refused>().having(
        (refused) => refused.reason,
        'reason',
        'decisions-page/n1 is resolved already.',
      ),
    );
  });
}
