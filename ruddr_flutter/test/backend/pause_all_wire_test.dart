import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

// Pause all and Resume all over the server's calls (S95; A86): the row's
// hold and its session's start, and the calls, a refusal included.

void main() {
  test("Given Retry fix's row held by Pause all, its session begun at 12:10, "
      'when the app maps it, '
      'then the chat is held by Pause all, its session since 12:10.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        inPauseAll: true,
        sessionSince: DateTime.utc(2026, 11, 6, 12, 10),
      ),
    );

    expect(
      (chat.inPauseAll, chat.sessionSince),
      (true, DateTime.utc(2026, 11, 6, 12, 10)),
    );
  });

  test("Given Retry fix's row from a server that says nothing of Pause all, "
      'when the app maps it, '
      'then the chat is held by no Pause all, its session unread.', () {
    final chat = chatOf(retryFixRow());

    expect((chat.inPauseAll, chat.sessionSince), (false, null));
  });

  group('Given Search listed, its agent in t8,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi();
      backend = backendOver(api);
      heard(backend.watchChats());
      await pumpEventQueue();
      await api.list(snapshotOf([searchRow()]));
    });

    test(
      'when you pull Pause all, '
      'then the server is asked to pause all, none compacting first.',
      () async {
        await backend.pauseAll();

        expect(api.calls, [
          ['pauseAll', false, false],
        ]);
      },
    );

    test(
      'when you pull Pause all to compact large contexts first, '
      'then the server is asked to compact them first (handbrake/p2 C).',
      () async {
        await backend.pauseAll(compactFirst: true);

        expect(api.calls, [
          ['pauseAll', false, true],
        ]);
      },
    );

    test('when you press Pause now, '
        'then the server is asked to pause all now.', () async {
      await backend.pauseAll(now: true);

      expect(api.calls, [
        ['pauseAll', true, false],
      ]);
    });

    test('when you pull Pause all while the server says an agent is blocked, '
        "then it is refused in the server's words.", () async {
      api.pauseAllBlocked =
          "nothing paused: answer it first · chat 1's Allow?, Bash: git push";

      final refused = backend.pauseAll();

      await expectLater(
        refused,
        throwsA(
          isA<PauseBlocked>().having(
            (refused) => refused.reason,
            'reason',
            "Nothing paused: answer it first · chat 1's Allow?, Bash: git push.",
          ),
        ),
      );
    });

    test(
      "when you pull Pause all while the server can't keep it, its disk full, "
      "then it is refused in the server's words, as nothing blocks it.",
      () async {
        api.pauseAllRefusal = wire.AgentException(
          kind: wire.AgentErrorKind.failed,
          message: 'the disk is full',
          says: "Your PC's disk is full.",
        );

        final refused = backend.pauseAll();

        await expectLater(
          refused,
          throwsA(
            isA<Refused>()
                .having(
                  (refused) => refused.reason,
                  'reason',
                  "Your PC's disk is full.",
                )
                .having(
                  (refused) => refused is PauseBlocked,
                  'blocked on you',
                  isFalse,
                ),
          ),
        );
      },
    );

    test('when you pull Resume all and the server brings back chats 2 and 21, '
        'then it answers with those chats.', () async {
      api.resumedAll = [2, 21];

      final back = await backend.resumeAll();

      expect(back, const [ChatId(2), ChatId(21)]);
    });
  });
}
