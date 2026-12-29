import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver;

void main() {
  group('Given P8 on the server,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test('when your note on A is sent on v1, '
        'then the server is asked to note it, with its words.', () async {
      await backend.noteDecision(
        const DecisionId(8),
        version: 1,
        pin: 'A',
        text: 'Pop-out or the expand button that we have already added',
      );

      expect(api.calls, [
        [
          'note',
          8,
          1,
          'A',
          'Pop-out or the expand button that we have already added',
        ],
      ]);
    });

    test(
      'when your note on A is sent on v1, '
      'then it comes back as the server keeps it, n1 in its thread.',
      () async {
        final entry = await backend.noteDecision(
          const DecisionId(8),
          version: 1,
          pin: 'A',
          text: 'Pop-out or the expand button that we have already added',
        );

        expect(
          (entry.id, entry.kind, entry.pin, entry.version, entry.text),
          (
            'n1',
            DecisionEntryKind.note,
            'A',
            1,
            'Pop-out or the expand button that we have already added',
          ),
        );
      },
    );

    test(
      'when your note on its question is sent with the Flags 2 card you clicked on v2 of its page, '
      "then the server is asked to note it with the card: its path, its text, the page's address and v2.",
      () async {
        await backend.noteDecision(
          const DecisionId(8),
          version: 1,
          pin: 'q',
          text: 'What opens when clicking here?',
          path: '#flags > div:nth-child(2)',
          element: 'Flags 2',
          address: '#d-anew',
          pageVersion: 2,
        );

        expect(api.calls, [
          [
            'note',
            8,
            1,
            'q',
            'What opens when clicking here?',
            '#flags > div:nth-child(2)',
            'Flags 2',
            '#d-anew',
            2,
          ],
        ]);
      },
    );

    test(
      'when your note on its question is sent with the Flags 2 card you clicked on v2 of its page, '
      'then it comes back as the server keeps it, on the card.',
      () async {
        final entry = await backend.noteDecision(
          const DecisionId(8),
          version: 1,
          pin: 'q',
          text: 'What opens when clicking here?',
          path: '#flags > div:nth-child(2)',
          element: 'Flags 2',
          address: '#d-anew',
          pageVersion: 2,
        );

        expect(
          (entry.path, entry.element, entry.address, entry.pageVersion),
          ('#flags > div:nth-child(2)', 'Flags 2', '#d-anew', 2),
        );
      },
    );

    group('when your note on A is sent on v1 under its send id,', () {
      late DecisionEntry entry;

      setUp(
        () async => entry = await backend.noteDecision(
          const DecisionId(8),
          version: 1,
          pin: 'A',
          text: 'Pop-out or the expand button that we have already added',
          sendId: 'w1-4',
        ),
      );

      test('then the server is asked to note it under that id (S491).', () {
        expect(api.calls, [
          [
            'note',
            8,
            1,
            'A',
            'Pop-out or the expand button that we have already added',
            'sendId: w1-4',
          ],
        ]);
      });

      test('then the entry it made carries that id (A338).', () {
        expect(entry.sendId, 'w1-4');
      });
    });

    test('when your answer of A is sent on v2 under its send id, '
        'then the server is asked to take it under that id (S491).', () async {
      await backend.answerDecision(
        const DecisionId(8),
        version: 2,
        options: const ['A'],
        sendId: 'w1-5',
      );

      expect(api.calls, [
        [
          'answer',
          8,
          2,
          ['A'],
          null,
          'sendId: w1-5',
        ],
      ]);
    });

    test('when your answer of A is sent on v2 with words, '
        'then the server is asked to take it with them as its note.', () async {
      await backend.answerDecision(
        const DecisionId(8),
        version: 2,
        options: const ['A'],
        note: 'Expand is enough.',
      );

      expect(api.calls, [
        [
          'answer',
          8,
          2,
          ['A'],
          'Expand is enough.',
        ],
      ]);
    });

    test('when your answer of none is sent with no words, '
        'then the server is asked to take it with no note.', () async {
      await backend.answerDecision(
        const DecisionId(8),
        version: 1,
        options: const [],
      );

      expect(api.calls, [
        ['answer', 8, 1, <String>[], null],
      ]);
    });

    test('when the window has shown its reply, '
        'then the server is told you saw it, with no version.', () async {
      await backend.seeDecision(const DecisionId(8));

      expect(api.calls, [
        ['seen', 8, null],
      ]);
    });

    test('when the window has shown its v2, '
        'then the server is told you saw v2.', () async {
      await backend.seeDecision(const DecisionId(8), version: 2);

      expect(api.calls, [
        ['seen', 8, 2],
      ]);
    });
  });

  group('Given P8 on the server, settled meanwhile,', () {
    late FakeApi api;
    late Backend backend;

    setUp(() {
      api = FakeApi()
        ..decisionRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.invalid,
          message:
              'shell/p8 is settled: it takes only notes, replies and links',
        );
      backend = backendOver(api);
    });

    test('when your answer is sent, '
        "then it is refused, with the server's reason.", () async {
      final refused = await backend
          .answerDecision(const DecisionId(8), version: 1, options: const ['A'])
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        refused,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'shell/p8 is settled: it takes only notes, replies and links.',
        ),
      );
    });
  });

  group("Given Design pages' thread from the server,", () {
    test("when it holds P8's card, "
        'then the card is P8\'s, at its time.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.decisionCard,
        ).copyWith(id: 'decision:8', decisionId: 8),
      );

      expect(item, isA<DecisionCard>());
      item as DecisionCard;
      expect((item.id, item.decision), ('decision:8', const DecisionId(8)));
    });

    test('when it holds a card with no decision, '
        'then it draws nothing for it.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.decisionCard));

      expect(item, isNull);
    });

    test('when it holds the line for your note on P8\'s A, '
        'then the line is P8\'s, with your note.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.decisionLine).copyWith(
          id: 'decision:8:n1',
          decisionId: 8,
          entry: wire.DecisionEntry(
            id: 'n1',
            kind: wire.DecisionEntryKind.note,
            at: DateTime.utc(2026, 11, 6, 17, 36),
            pin: 'A',
            version: 1,
            text: 'Pop-out or the expand button that we have already added',
          ),
        ),
      );

      expect(item, isA<DecisionLine>());
      item as DecisionLine;
      expect(
        (item.decision, item.entry.kind, item.entry.pin, item.entry.text),
        (
          const DecisionId(8),
          DecisionEntryKind.note,
          'A',
          'Pop-out or the expand button that we have already added',
        ),
      );
    });

    test("when it holds a line for P8's reply, which the chat's own words say, "
        'then it draws nothing for it.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.decisionLine).copyWith(
          id: 'decision:8:n2',
          decisionId: 8,
          entry: wire.DecisionEntry(
            id: 'n2',
            kind: wire.DecisionEntryKind.reply,
            at: DateTime.utc(2026, 11, 6, 17, 38),
            replyTo: 'n1',
            text: 'Expand covers it, so A drops Pop out.',
          ),
        ),
      );

      expect(item, isNull);
    });
  });

  test("Given P8's row marked with a reply you have not seen, "
      'when the app maps it, '
      'then the decision is marked so.', () {
    final decision = decisionOf(
      wire.Decision(
        id: 8,
        projectId: 3,
        topic: 'shell',
        code: 'p8',
        chatId: 3,
        state: wire.DecisionState.waiting,
        kind: wire.DecisionKind.one,
        latestVersion: 2,
        folder: 'decisions/3/shell/p8',
        openedAt: DateTime.utc(2026, 11, 6, 17, 31),
        replyUnseen: true,
      ),
    );

    expect(decision?.replyUnseen, isTrue);
  });

  test("Given P8's row withdrawn by its agent at 17:44 UTC, with its reason, "
      'when the app maps it, '
      'then the decision is withdrawn, at 17:44 UTC, with the reason.', () {
    final decision = decisionOf(
      wire.Decision(
        id: 8,
        projectId: 3,
        topic: 'shell',
        code: 'p8',
        chatId: 3,
        state: wire.DecisionState.withdrawn,
        kind: wire.DecisionKind.one,
        latestVersion: 1,
        folder: 'decisions/3/shell/p8',
        openedAt: DateTime.utc(2026, 11, 6, 17, 31),
        withdrawnAt: DateTime.utc(2026, 11, 6, 17, 44),
        withdrawnReason: 'Opened twice: P7 asks it.',
      ),
    );

    expect(
      (decision?.state, decision?.withdrawnAt, decision?.withdrawnReason),
      (
        DecisionState.withdrawn,
        DateTime.utc(2026, 11, 6, 17, 44),
        'Opened twice: P7 asks it.',
      ),
    );
  });

  test("Given P8's withdraw in its thread, with its agent's reason, "
      'when the app maps it, '
      'then the entry is the withdraw, with the reason.', () {
    final entry = decisionEntryOf(
      wire.DecisionEntry(
        kind: wire.DecisionEntryKind.withdraw,
        at: DateTime.utc(2026, 11, 6, 17, 44),
        text: 'Opened twice: P7 asks it.',
      ),
    );

    expect(
      (entry?.kind, entry?.text),
      (DecisionEntryKind.withdraw, 'Opened twice: P7 asks it.'),
    );
  });

  test("Given P8's row at v2, the newest you had seen v1, "
      'when the app maps it, '
      'then the decision has seen v1.', () {
    final decision = decisionOf(
      wire.Decision(
        id: 8,
        projectId: 3,
        topic: 'shell',
        code: 'p8',
        chatId: 3,
        state: wire.DecisionState.waiting,
        kind: wire.DecisionKind.one,
        latestVersion: 2,
        folder: 'decisions/3/shell/p8',
        openedAt: DateTime.utc(2026, 11, 6, 17, 31),
        seenVersion: 1,
      ),
    );

    expect(decision?.seenVersion, 1);
  });

  test("Given P8's row waiting on you again since its agent's reply at 17:40, "
      'when the app maps it, '
      'then the decision waits on you since 17:40.', () {
    final decision = decisionOf(
      wire.Decision(
        id: 8,
        projectId: 3,
        topic: 'shell',
        code: 'p8',
        chatId: 3,
        state: wire.DecisionState.waiting,
        kind: wire.DecisionKind.one,
        latestVersion: 1,
        folder: 'decisions/3/shell/p8',
        openedAt: DateTime.utc(2026, 11, 6, 17, 31),
        waitsOn: wire.DecisionWaitsOn.you,
        waitsSince: DateTime.utc(2026, 11, 6, 17, 40),
      ),
    );

    expect(decision?.waitsSince, DateTime.utc(2026, 11, 6, 17, 40));
  });
}
