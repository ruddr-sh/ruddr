import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart' show DecisionId;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';

import '../support/fake_api.dart';
import 'pull_reviews_wire_test.dart' show reviewRow;
import 'server_backend_test.dart' show backendOver;

// The picks of the boxes that aren't a chat's own, over the wire (S757's
// `chips`; A551): a decision's note, its answer and its edit, a question on
// the state, the asks, the drafts asked for, and a quick note.

/// Your words with test picked in them, where it stands, and the pick as
/// the server's call names it.
const words = r'Use $test first';
const picked = [
  MessageChip(kind: ChipKind.skill, start: 4, end: 9, value: 'test'),
];
const named = [
  ['skill', 4, 9, 'test'],
];

/// [picked] as the server keeps it.
final kept = [
  wire.MessageChip(
    kind: wire.MessageChipKind.skill,
    start: 4,
    end: 9,
    value: 'test',
  ),
];

/// A quick note of [words], with [chips].
Note noteWith(List<MessageChip> chips) => Note(
  id: '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
  project: const ProjectId(5),
  title: 'Tests',
  text: words,
  chips: chips,
);

void main() {
  group('Given words with the test skill picked in them,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi()..pullPage = reviewRow(chatId: 72);
      backend = backendOver(api);
    });

    test('when they go as a note on a decision, '
        'then the server gets the pick with them.', () async {
      await backend.noteDecision(
        const DecisionId(8),
        version: 1,
        pin: 'q',
        text: words,
        chips: picked,
      );

      expect(api.calls.last, ['note', 8, 1, 'q', words, named]);
    });

    test('when they go with an answer to a decision, '
        'then the server gets the pick with them.', () async {
      await backend.answerDecision(
        const DecisionId(8),
        version: 1,
        options: const ['A'],
        note: words,
        chips: picked,
      );

      expect(api.calls.last, [
        'answer',
        8,
        1,
        ['A'],
        words,
        named,
      ]);
    });

    test("when they go as an edit of a decision's note that waits, "
        'then the server gets the pick with them.', () async {
      await backend.editDecisionNote(
        const DecisionId(8),
        'n2',
        words,
        chips: picked,
      );

      expect(api.calls.last, ['editDecisionNote', 8, 'n2', words, named]);
    });

    test("when they go as a question on a chat's block, "
        'then the server gets the pick with them.', () async {
      await backend.askState(const ChatId(80), 's24', words, chips: picked);

      expect(api.calls.last, ['askState', 80, 's24', words, named]);
    });

    test('when they give a review to a chat, '
        'then the server gets the pick with them.', () async {
      await backend.giveReview(
        const PageId(31),
        const ChatId(72),
        words,
        chips: picked,
      );

      expect(api.calls.last, ['giveReview', 31, 72, words, named]);
    });

    test('when they start a reviewer, '
        'then its launch carries the pick with them.', () async {
      await backend.startReviewer(
        const PageId(31),
        kind: AgentKind.codex,
        ask: words,
        chips: picked,
        seed: 'aa61',
      );

      expect(api.calls.last, [
        'startReviewer',
        31,
        wire.AgentKind.codex,
        words,
        named,
        'aa61',
        null,
        null,
        null,
      ]);
    });

    test('when they give an issue to a chat, '
        'then the server gets the pick with them.', () async {
      await backend.giveIssue(
        const ProjectId(3),
        6021,
        const ChatId(2),
        words,
        chips: picked,
      );

      expect(api.calls.last, ['giveIssue', 3, 6021, 2, words, named]);
    });

    test(
      "when they start an issue's coordinator with your first note, a file picked in it, "
      "then its launch carries the ask's pick, and the call the note's.",
      () async {
        await backend.startIssueCoordinator(
          const ProjectId(3),
          6021,
          kind: AgentKind.claude,
          ask: words,
          chips: picked,
          seed: 'aa61',
          note: (
            path: 'issue',
            words: 'See #/tmp/a.md',
            quoted: null,
            images: const [],
            chips: const [
              MessageChip(
                kind: ChipKind.file,
                start: 4,
                end: 14,
                value: '/tmp/a.md',
              ),
            ],
            drafts: false,
          ),
        );

        expect(api.calls.last, [
          'startIssueCoordinator',
          3,
          6021,
          wire.AgentKind.claude,
          '',
          words,
          named,
          'aa61',
          null,
          null,
          null,
          'issue',
          'See #/tmp/a.md',
          [
            ['file', 4, 14, '/tmp/a.md'],
          ],
          {'draft': false},
        ]);
      },
    );

    test("when they ask for your reply in an issue's thread, "
        'then the server gets the pick with them.', () async {
      await backend.askIssueDraft(
        const ProjectId(3),
        6021,
        'n1',
        words,
        chips: picked,
      );

      expect(api.calls.last, ['askIssueDraft', 3, 6021, 'n1', words, named]);
    });

    test("when they ask for your comment in a review's thread, "
        'then the server gets the pick with them.', () async {
      await backend.askDraft(const PageId(31), 'n1', words, chips: picked);

      expect(api.calls.last, ['askDraft', 31, 'n1', words, named]);
    });

    test('when they are saved as a quick note, '
        'then the server keeps the pick with them.', () async {
      await backend.saveNote(noteWith(picked));

      expect(FakeApi.chipsNamed(api.savedNoteChips.single), [named]);
    });
  });

  test('Given a quick note whose pick you took out, '
      'when it is saved, '
      'then the server is told it has none, so that it keeps none.', () async {
    final api = FakeApi();

    await backendOver(api).saveNote(noteWith(const []));

    expect(api.savedNoteChips.single, isEmpty);
  });

  group(
    'Given words of yours the server keeps with the test skill picked,',
    () {
      test("when they come as a decision's note, "
          'then the app has the pick where it stands in them.', () {
        final entry = decisionEntryOf(
          wire.DecisionEntry(
            id: 'n1',
            kind: wire.DecisionEntryKind.note,
            at: DateTime.utc(2026, 11, 6, 17, 36),
            text: words,
            chips: kept,
          ),
        );

        expect(entry!.chips, picked);
      });

      test("when they come as a question on a chat's block, "
          'then the app has the pick where it stands in them.', () {
        final entry = stateEntryOf(
          wire.StateEntry(
            id: 'q1',
            kind: wire.StateEntryKind.question,
            at: DateTime.utc(2026, 11, 6, 17, 36),
            text: words,
            chips: kept,
          ),
        );

        expect(entry!.chips, picked);
      });

      test('when they come as a quick note, '
          'then the app has the pick where it stands in them.', () {
        final note = noteOfView(
          wire.NoteView(
            id: '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70',
            projectId: 5,
            title: 'Tests',
            text: words,
            chips: kept,
          ),
        );

        expect(note.chips, picked);
      });
    },
  );
}
