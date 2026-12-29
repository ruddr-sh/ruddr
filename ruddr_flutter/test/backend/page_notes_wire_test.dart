import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'decisions_test.dart' show decisionsOf, p8Note, p8Row, p8Snapshot;
import 'pages_test.dart'
    show
        decisionsPageRow,
        pageEntryCame,
        pagesOf,
        ruleNote,
        ruleReply,
        ruleWrite,
        v2Snapshot;
import 'server_backend_test.dart' show backendOver;

// A page's notes going together or at once on the wire (S81): its row's
// way and how far your notes went, your deletes and sends in its thread
// and its questions', and the calls the switch, Send notes and Delete make.

/// Your delete of [note] on the page, at 14:40 UTC.
wire.PageEntry pageDeleteOf(String note) => wire.PageEntry(
  kind: wire.PageEntryKind.delete,
  at: DateTime.utc(2026, 11, 6, 14, 40),
  note: note,
  deletes: note,
);

/// Your note on P8's B after your note on A: n2.
wire.DecisionEntry p8SecondNote() => wire.DecisionEntry(
  id: 'n2',
  kind: wire.DecisionEntryKind.note,
  at: DateTime.utc(2026, 11, 6, 17, 38),
  pin: 'B',
  version: 1,
  text: 'Or its own window, on a second screen?',
);

/// Your delete of [note] on P8, at 17:40 UTC.
wire.DecisionEntry decisionDeleteOf(String note) => wire.DecisionEntry(
  kind: wire.DecisionEntryKind.delete,
  at: DateTime.utc(2026, 11, 6, 17, 40),
  deletes: note,
);

void main() {
  group('Given the server listing the decisions page,', () {
    late FakeApi api;
    late Heard<List<AgentPage>> lists;

    setUp(() {
      api = FakeApi();
      lists = Heard(backendOver(api).watchAgentPages());
    });

    test(
      'when its row comes going together, sent up to n3, its agent given n2, '
      'then the page goes together, sent up to 3, given up to 2.',
      () async {
        api.pageLists.last.add(
          pagesOf([
            decisionsPageRow().copyWith(
              notes: wire.PageNotes.together,
              sentUpTo: 3,
              watchedUpTo: 2,
            ),
          ]),
        );
        final page = (await lists.next).single;

        expect(
          (page.notes, page.sentUpTo, page.watchedUpTo),
          (PageNotes.together, 3, 2),
        );
      },
    );

    test('when its row comes with its notes a way the app does not know, '
        'then the page takes them at once, as before S81.', () async {
      api.pageLists.last.add(
        pagesOf([decisionsPageRow().copyWith(notes: wire.PageNotes.unknown)]),
      );
      final page = (await lists.next).single;

      expect(page.notes, PageNotes.atOnce);
    });
  });

  group("Given the decisions page's stream from the server,", () {
    late FakeApi api;
    late Heard<AgentPageView> views;

    setUp(() {
      api = FakeApi();
      views = Heard(backendOver(api).watchAgentPage(const PageId(1)));
    });

    test(
      'when your delete of n1 comes after its snapshot of n1 and your write in it, '
      'then its view loses both.',
      () async {
        api.pageViews[1]!.last.add(
          v2Snapshot(thread: [ruleNote(), ruleWrite()]),
        );
        await views.next;

        api.pageViews[1]!.last.add(pageEntryCame(pageDeleteOf('n1')));
        final view = await views.next;

        expect(view.thread, isEmpty);
      },
    );

    test('when your delete of your write in n1 comes after its snapshot, '
        'then its view loses the write alone.', () async {
      api.pageViews[1]!.last.add(v2Snapshot(thread: [ruleNote(), ruleWrite()]));
      await views.next;

      api.pageViews[1]!.last.add(pageEntryCame(pageDeleteOf('n2')));
      final view = await views.next;

      expect([for (final entry in view.thread) entry.id], ['n1']);
    });

    test('when its snapshot holds your write in n1 and your delete of it, '
        'then its view has n1 alone.', () async {
      api.pageViews[1]!.last.add(
        v2Snapshot(thread: [ruleNote(), ruleWrite(), pageDeleteOf('n2')]),
      );
      final view = await views.next;

      expect([for (final entry in view.thread) entry.id], ['n1']);
    });

    test('when your Send notes comes after its snapshot, '
        'then its view keeps its thread as it was.', () async {
      api.pageViews[1]!.last.add(v2Snapshot(thread: [ruleNote(), ruleWrite()]));
      final before = await views.next;

      api.pageViews[1]!.last.add(
        pageEntryCame(
          wire.PageEntry(
            kind: wire.PageEntryKind.send,
            at: DateTime.utc(2026, 11, 6, 14, 41),
            upTo: 2,
          ),
        ),
      );
      final view = await views.next;

      expect(view.thread, before.thread);
    });

    test(
      "when its snapshot brings n1 and its agent's reply, read already, with no note unread, "
      'then its view marks no note unread.',
      () async {
        api.pageViews[1]!.last.add(
          v2Snapshot(thread: [ruleNote(), ruleReply()], unread: []),
        );
        final view = await views.next;

        expect(view.unread, isEmpty);
      },
    );

    test("when its agent's reply in n1 comes after its snapshot of n1 alone, "
        'then its view marks n1 unread.', () async {
      api.pageViews[1]!.last.add(v2Snapshot(thread: [ruleNote()]));
      await views.next;

      api.pageViews[1]!.last.add(pageEntryCame(ruleReply()));
      final view = await views.next;

      expect(view.unread, {'n1'});
    });
  });

  group('Given the server listing P8,', () {
    late FakeApi api;
    late Heard<List<Decision>> lists;

    setUp(() {
      api = FakeApi();
      lists = Heard(backendOver(api).watchDecisions());
    });

    test('when its row comes sent up to n2, its agent given n1, '
        'then P8 is sent up to 2, given up to 1.', () async {
      api.decisionLists.last.add(
        decisionsOf([p8Row().copyWith(sentUpTo: 2, watchedUpTo: 1)]),
      );
      final p8 = (await lists.next).single;

      expect((p8.sentUpTo, p8.watchedUpTo), (2, 1));
    });
  });

  group("Given P8's stream from the server,", () {
    late FakeApi api;
    late Heard<DecisionView> views;

    setUp(() {
      api = FakeApi();
      views = Heard(backendOver(api).watchDecision(const DecisionId(8)));
    });

    test('when your delete of n2 comes after its snapshot of your two notes, '
        'then its view keeps your note on A alone.', () async {
      api.decisionViews[8]!.last.add(
        p8Snapshot().copyWith(thread: [p8Note(), p8SecondNote()]),
      );
      await views.next;

      api.decisionViews[8]!.last.add(
        wire.DecisionViewEvent(
          kind: wire.DecisionViewEventKind.entry,
          entry: decisionDeleteOf('n2'),
        ),
      );
      final view = await views.next;

      expect([for (final entry in view.thread) entry.id], ['n1']);
    });

    test('when its snapshot holds your two notes and your delete of n2, '
        'then its view keeps your note on A alone.', () async {
      api.decisionViews[8]!.last.add(
        p8Snapshot().copyWith(
          thread: [p8Note(), p8SecondNote(), decisionDeleteOf('n2')],
        ),
      );
      final view = await views.next;

      expect([for (final entry in view.thread) entry.id], ['n1']);
    });
  });

  group('Given the decisions page and P8 on the server,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test('when its notes are set together, '
        'then the server is asked to set them together.', () async {
      await backend.setPageNotes(const PageId(1), PageNotes.together);

      expect(api.calls, [
        ['setPageNotes', 1, wire.PageNotes.together],
      ]);
    });

    test('when its notes are set at once, '
        'then the server is asked to set them at once.', () async {
      await backend.setPageNotes(const PageId(1), PageNotes.atOnce);

      expect(api.calls, [
        ['setPageNotes', 1, wire.PageNotes.atOnce],
      ]);
    });

    test('when Send notes is pressed, '
        'then the server is asked to send its notes.', () async {
      await backend.sendPageNotes(const PageId(1));

      expect(api.calls, [
        ['sendPageNotes', 1],
      ]);
    });

    test("when n4's Delete is pressed, "
        'then the server is asked to delete n4 on the page.', () async {
      await backend.deletePageNote(const PageId(1), 'n4');

      expect(api.calls, [
        ['deletePageNote', 1, 'n4'],
      ]);
    });

    test("when Delete is pressed on P8's n2, "
        'then the server is asked to delete n2 on P8.', () async {
      await backend.deleteDecisionNote(const DecisionId(8), 'n2');

      expect(api.calls, [
        ['deleteDecisionNote', 8, 'n2'],
      ]);
    });
  });

  group('Given the server refusing to delete what was sent,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi()
        ..pageRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'decisions-page/n1 went to its agent',
        )
        ..decisionRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message: 'shell/p8/n1 went to its agent',
        );
      backend = backendOver(api);
    });

    test('when n1 on the page is deleted, '
        "then it is refused, with the server's reason.", () async {
      final refused = await backend
          .deletePageNote(const PageId(1), 'n1')
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refused,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'decisions-page/n1 went to its agent.',
        ),
      );
    });

    test('when n1 on P8 is deleted, '
        "then it is refused, with the server's reason.", () async {
      final refused = await backend
          .deleteDecisionNote(const DecisionId(8), 'n1')
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refused,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'shell/p8/n1 went to its agent.',
        ),
      );
    });
  });
}
