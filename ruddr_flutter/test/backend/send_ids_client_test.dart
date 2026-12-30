import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import 'note_images_client_test.dart' show RecordingClient, backendOver;

// A send's id reaches the server's endpoint whole (A347): through the
// backend, the app's API and the server's generated client, to the call
// that takes it once (S497), for an edit of a note that waits, on a page
// and on a decision, an edit of a GitHub draft, a GitHub thread's Comment
// and a question on a state block.

void main() {
  test("Given the server answering with your edit of n4 on the decisions page, "
      'when n4 is edited to Only who opened it. under send id w1-4, '
      'then pages.edit is called with n4, its words and that id.', () async {
    final client = RecordingClient(
      wire.PageEntry(
        kind: wire.PageEntryKind.edit,
        at: DateTime.utc(2026, 11, 6, 14, 31),
        edits: 'n4',
        text: 'Only who opened it.',
      ),
    );

    await backendOver(client).editPageNote(
      const PageId(1),
      'n4',
      'Only who opened it.',
      sendId: 'w1-4',
    );

    final [call] = client.taken;
    expect(
      (
        call.endpoint,
        call.method,
        call.args['note'],
        call.args['text'],
        call.args['sendId'],
      ),
      ('pages', 'edit', 'n4', 'Only who opened it.', 'w1-4'),
    );
  });

  test(
    "Given the server answering with your edit of n2 on P9, "
    'when n2 is edited to Would it keep its size? under send id w1-5, '
    'then decisions.edit is called with n2, its words and that id.',
    () async {
      final client = RecordingClient(
        wire.DecisionEntry(
          kind: wire.DecisionEntryKind.edit,
          at: DateTime.utc(2026, 11, 6, 14, 31),
          edits: 'n2',
          text: 'Would it keep its size?',
        ),
      );

      await backendOver(client).editDecisionNote(
        const DecisionId(9),
        'n2',
        'Would it keep its size?',
        sendId: 'w1-5',
      );

      final [call] = client.taken;
      expect(
        (
          call.endpoint,
          call.method,
          call.args['note'],
          call.args['text'],
          call.args['sendId'],
        ),
        ('decisions', 'edit', 'n2', 'Would it keep its size?', 'w1-5'),
      );
    },
  );

  test(
    "Given the server answering with your edit of n8's draft on PR #212's review, "
    'when the draft is edited to The pick reads well. under send id w1-6, '
    'then reviews.editDraft is called with n8, its words and that id.',
    () async {
      final client = RecordingClient(
        wire.PageEntry(
          id: 'n10',
          kind: wire.PageEntryKind.draft,
          at: DateTime.utc(2026, 11, 23, 11, 5),
          note: 'n8',
          text: 'The pick reads well.',
        ),
      );

      await backendOver(client).editDraft(
        const PageId(7),
        'n8',
        'The pick reads well.',
        sendId: 'w1-6',
      );

      final [call] = client.taken;
      expect(
        (
          call.endpoint,
          call.method,
          call.args['note'],
          call.args['text'],
          call.args['sendId'],
        ),
        ('reviews', 'editDraft', 'n8', 'The pick reads well.', 'w1-6'),
      );
    },
  );

  test(
    "Given the server answering with your comment drafted on n8's lines in PR #212's review, "
    'when "Keep it once." is sent as that comment under the draft "It returns early." with send id w1-8, '
    'then reviews.editDraft is called with n8, both in one, your words beside them, and that id (A620; A786).',
    () async {
      final client = RecordingClient(
        wire.PageEntry(
          id: 'n10',
          kind: wire.PageEntryKind.draft,
          at: DateTime.utc(2026, 11, 23, 11, 5),
          note: 'n8',
          text: 'It returns early.\n\nKeep it once.',
        ),
      );

      await backendOver(client).editDraft(
        const PageId(7),
        'n8',
        'It returns early.\n\nKeep it once.',
        adds: 'Keep it once.',
        sendId: 'w1-8',
      );

      final [call] = client.taken;
      expect(
        (
          call.endpoint,
          call.method,
          call.args['note'],
          call.args['text'],
          call.args['adds'],
          call.args['sendId'],
        ),
        (
          'reviews',
          'editDraft',
          'n8',
          'It returns early.\n\nKeep it once.',
          'Keep it once.',
          'w1-8',
        ),
      );
    },
  );

  test(
    "Given the server answering with your reply drafted in tvaldez's thread on PR #212's review, "
    'when "It keeps nothing." is sent on Comment in thread 501 under send id w1-7, '
    'then reviews.commentOnGitHub is called with thread 501, its words and that id, to join any draft there (A620).',
    () async {
      final client = RecordingClient(
        wire.PageEntry(
          id: 'n11',
          kind: wire.PageEntryKind.draft,
          at: DateTime.utc(2026, 11, 23, 11, 6),
          note: 'n9',
          text: 'It keeps nothing.',
        ),
      );

      await backendOver(client).commentOnGitHub(
        const PageId(7),
        501,
        'It keeps nothing.',
        sendId: 'w1-7',
      );

      final [call] = client.taken;
      expect(
        (
          call.endpoint,
          call.method,
          call.args['thread'],
          call.args['text'],
          call.args['sendId'],
          call.args['joins'],
        ),
        ('reviews', 'commentOnGitHub', 501, 'It keeps nothing.', 'w1-7', true),
      );
    },
  );

  test("Given the server answering with your question on Round 2's block S25, "
      'when Why not first? is asked about S25 under send id w1-8, '
      'then state.ask is called with S25, its words and that id.', () async {
    final client = RecordingClient(
      wire.StateEntry(
        id: 'q1',
        kind: wire.StateEntryKind.question,
        text: 'Why not first?',
        at: DateTime.utc(2026, 11, 6, 14, 31),
      ),
    );

    await backendOver(
      client,
    ).askState(const ChatId(80), 's25', 'Why not first?', sendId: 'w1-8');

    final [call] = client.taken;
    expect(
      (
        call.endpoint,
        call.method,
        call.args['block'],
        call.args['text'],
        call.args['sendId'],
      ),
      ('state', 'ask', 's25', 'Why not first?', 'w1-8'),
    );
  });
}
