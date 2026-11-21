import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'decisions_test.dart' show decisionsOf, p8Note, p8Row, p8Snapshot;
import 'page_notes_wire_test.dart' show decisionDeleteOf;
import 'pages_test.dart' show pageEntryCame, ruleNote, ruleWrite, v2Snapshot;
import 'server_backend_test.dart' show backendOver;

// A page's answers waiting with its notes, and a note that waits edited,
// on the wire (S136): the row of a question whose answer waits, your
// answer replacing yours that waited, your edits in a thread, and the
// calls an answer and an edit make.

/// Your answer [options] on P8, numbered [id], at 17:44 UTC, replacing your
/// answer [replaces] that waited, when named.
wire.DecisionEntry p8AnswerOf(
  String id,
  List<String> options, {
  String? replaces,
}) => wire.DecisionEntry(
  id: id,
  kind: wire.DecisionEntryKind.answer,
  at: DateTime.utc(2026, 11, 6, 17, 44),
  version: 1,
  options: options,
  deletes: replaces,
);

/// What P8's stream brings after its snapshot: [entry].
wire.DecisionViewEvent p8EntryCame(wire.DecisionEntry entry) =>
    wire.DecisionViewEvent(
      kind: wire.DecisionViewEventKind.entry,
      entry: entry,
    );

void main() {
  group('Given the server listing P8,', () {
    late FakeApi api;
    late Heard<List<Decision>> lists;

    setUp(() {
      api = FakeApi();
      lists = Heard(backendOver(api).watchDecisions());
    });

    test(
      'when its row comes waiting on no one, with your answer A, as one that waits with its page\'s notes, '
      'then P8 is answered, waiting for Send notes, on neither you nor its agent.',
      () async {
        api.decisionLists.last.add(
          decisionsOf([
            p8Row().copyWith(
              answered: [
                wire.TitledOption(id: 'A', title: 'Docked, with Pop out'),
              ],
            ),
          ]),
        );
        final p8 = (await lists.next).single;

        expect(
          (
            waits: p8.answerWaits,
            onYou: p8.onYou,
            onAgent: p8.onAgent,
            needsYou: p8.needsYou,
          ),
          (waits: true, onYou: false, onAgent: false, needsYou: false),
        );
      },
    );
  });

  group("Given P8's stream from the server,", () {
    late FakeApi api;
    late Heard<DecisionView> views;

    setUp(() {
      api = FakeApi();
      views = Heard(backendOver(api).watchDecision(const DecisionId(8)));
    });

    test(
      'when your answer B comes after its snapshot of your answer A that waited, naming A gone, '
      'then its view holds your answer B alone.',
      () async {
        api.decisionViews[8]!.last.add(
          p8Snapshot().copyWith(
            thread: [
              p8AnswerOf('n1', ['A']),
            ],
          ),
        );
        await views.next;

        api.decisionViews[8]!.last.add(
          p8EntryCame(p8AnswerOf('n2', ['B'], replaces: 'n1')),
        );
        final view = await views.next;

        expect(
          [for (final entry in view.thread) entry.options],
          [
            ['B'],
          ],
        );
      },
    );

    test('when your delete of your answer A comes after its snapshot of it, '
        'then its view holds no answer.', () async {
      api.decisionViews[8]!.last.add(
        p8Snapshot().copyWith(
          thread: [
            p8AnswerOf('n1', ['A']),
          ],
        ),
      );
      await views.next;

      api.decisionViews[8]!.last.add(p8EntryCame(decisionDeleteOf('n1')));
      final view = await views.next;

      expect(view.thread, isEmpty);
    });

    test(
      'when your edit of your note on A comes after its snapshot of it, '
      'then its view reads the note with the edit\'s words, and no edit.',
      () async {
        api.decisionViews[8]!.last.add(
          p8Snapshot().copyWith(thread: [p8Note()]),
        );
        await views.next;

        api.decisionViews[8]!.last.add(
          p8EntryCame(
            wire.DecisionEntry(
              kind: wire.DecisionEntryKind.edit,
              at: DateTime.utc(2026, 11, 6, 17, 41),
              edits: 'n1',
              text: 'Pop-out alone.',
            ),
          ),
        );
        final view = await views.next;

        expect(
          [for (final entry in view.thread) (entry.id, entry.text)],
          [('n1', 'Pop-out alone.')],
        );
      },
    );
  });

  group("Given the decisions page's stream from the server,", () {
    late FakeApi api;
    late Heard<AgentPageView> views;

    setUp(() {
      api = FakeApi();
      views = Heard(backendOver(api).watchAgentPage(const PageId(1)));
    });

    test(
      'when your edit of n1 comes after its snapshot of n1 and your write in it, '
      "then its view reads n1 with the edit's words, your write as it was, and no edit.",
      () async {
        api.pageViews[1]!.last.add(
          v2Snapshot(thread: [ruleNote(), ruleWrite()]),
        );
        final before = await views.next;

        api.pageViews[1]!.last.add(
          pageEntryCame(
            wire.PageEntry(
              kind: wire.PageEntryKind.edit,
              at: DateTime.utc(2026, 11, 6, 14, 41),
              edits: 'n1',
              text: 'Only the rule.',
            ),
          ),
        );
        final view = await views.next;

        expect(
          [for (final entry in view.thread) (entry.id, entry.words)],
          [('n1', 'Only the rule.'), ('n2', before.thread.last.words)],
        );
      },
    );
  });

  group('Given the decisions page and P8 on the server,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test("when your answer A to P8 is sent with its page's notes, "
        'then the server is asked to keep it with them.', () async {
      await backend.answerDecision(
        const DecisionId(8),
        version: 1,
        options: const ['A'],
        withNotes: true,
      );

      expect(api.calls, [
        [
          'answer',
          8,
          1,
          ['A'],
          null,
          'withNotes: true',
        ],
      ]);
    });

    test('when your answer A to P8 is sent at once, '
        'then the server is asked to take it, naming no withNotes.', () async {
      await backend.answerDecision(
        const DecisionId(8),
        version: 1,
        options: const ['A'],
      );

      expect(api.calls, [
        [
          'answer',
          8,
          1,
          ['A'],
          null,
        ],
      ]);
    });

    test("when n4 on the page is edited to It could, on its line., "
        'then the server is asked to edit n4 with those words.', () async {
      await backend.editPageNote(
        const PageId(1),
        'n4',
        'It could, on its line.',
      );

      expect(api.calls, [
        ['editPageNote', 1, 'n4', 'It could, on its line.'],
      ]);
    });

    test(
      "when P8's n2 is edited to Or a second screen?, "
      'then the server is asked to edit n2 on P8 with those words.',
      () async {
        await backend.editDecisionNote(
          const DecisionId(8),
          'n2',
          'Or a second screen?',
        );

        expect(api.calls, [
          ['editDecisionNote', 8, 'n2', 'Or a second screen?'],
        ]);
      },
    );
  });
}
