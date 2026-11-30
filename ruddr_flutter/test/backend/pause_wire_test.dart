import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart'
    show backendOver, heard, searchRow, snapshotOf;

void main() {
  test("Given Retry fix's row paused at 15:10, its terminal gone, "
      'when the app maps it, '
      'then the chat is paused since 15:10, with no terminal.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        agentId: null,
        pausedAt: DateTime.utc(2026, 11, 6, 15, 10),
      ),
    );

    expect(
      (chat.paused, chat.pausedAt, chat.agentId),
      (true, DateTime.utc(2026, 11, 6, 15, 10), null),
    );
  });

  test("Given Retry fix's row pausing, "
      'when the app maps it, '
      'then the chat is pausing, and not yet paused.', () {
    final chat = chatOf(retryFixRow().copyWith(pausing: true));

    expect((chat.pausing, chat.paused), (true, false));
  });

  test("Given Retry fix's row pausing, the compaction its pause typed gone "
      'in at 15:10, '
      'when the app maps it, '
      'then the chat is compacting since 15:10.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        pausing: true,
        compactingSince: DateTime.utc(2026, 11, 6, 15, 10),
      ),
    );

    expect(chat.compactingSince, DateTime.utc(2026, 11, 6, 15, 10));
  });

  test("Given Retry fix's row paused at 15:10 and resuming, "
      'when the app maps it, '
      'then the chat is resuming, and still paused.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        agentId: null,
        pausedAt: DateTime.utc(2026, 11, 6, 15, 10),
        resuming: true,
      ),
    );

    expect((chat.resuming, chat.paused), (true, true));
  });

  test("Given Retry fix's row from a server that says nothing of pauses, "
      'when the app maps it, '
      'then the chat is neither pausing, paused nor resuming.', () {
    final chat = chatOf(retryFixRow());

    expect((chat.pausing, chat.paused, chat.resuming), (false, false, false));
  });

  group('Given what the server keeps for an agent until it is ready,', () {
    test(
      'when the app maps a message of yours an @ made wait for the paused reviewer, '
      'then it is your message, queued and kept, for the reviewer.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.userText,
            text: 'Ask @reviewer for a second pass on B with no history.',
            queued: true,
          ).copyWith(
            id: 'held:1',
            held: true,
            toName: 'reviewer',
            toChatId: 23,
          ),
        );

        expect(item, isA<YourMessage>());
        item as YourMessage;
        expect(
          (item.queued, item.held, item.heldFor),
          (true, true, const ChatId(23)),
        );
      },
    );

    test('when the app maps a message of yours for its own chat\'s agent, '
        'then it is kept for no other agent.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.userText,
          text: 'Back to the empty state.',
          queued: true,
        ).copyWith(id: 'held:2', held: true),
      );

      expect(item, isA<YourMessage>());
      item as YourMessage;
      expect((item.held, item.heldFor), (true, null));
    });

    test("when the app maps a message in Claude's own queue, "
        'then it is queued, and not kept by the server.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.userText,
          text: 'And the same in dark theme.',
          queued: true,
        ),
      );

      expect((item as YourMessage).held, isFalse);
    });
  });

  group("Given the server's records of a pause and a resume,", () {
    test("when the app maps its agent's pause in its own chat, "
        'then it is a pause, of no member.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.paused).copyWith(id: 'paused-1'),
      );

      expect(item, isA<Pause>());
      item as Pause;
      expect((item.resumed, item.member), (false, null));
    });

    test("when the app maps its agent's resume in its own chat, "
        'then it is a resume.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.resumed).copyWith(id: 'resumed-1'),
      );

      expect((item as Pause).resumed, isTrue);
    });

    test(
      "when the app maps its agent's pause a restart made in its own chat, saying WSL restarted, "
      'then it is a pause, saying WSL restarted.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.paused,
          ).copyWith(id: 'paused-3', pauseWhy: 'WSL restarted'),
        );

        expect((item as Pause).why, 'WSL restarted');
      },
    );

    test("when the app maps the reviewer's pause in its coordinator's chat, "
        "then it is the reviewer's pause.", () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.paused,
        ).copyWith(id: 'paused-2', toName: 'reviewer'),
      );

      item as Pause;
      expect(item.member, 'reviewer');
    });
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

    test('when you pause it, '
        "then the server is asked to pause Search's agent.", () async {
      await backend.pause(ChatState.search.id);

      expect(api.calls, [
        ['pause', 2],
      ]);
    });

    test('when you resume it, '
        "then the server is asked to resume Search's agent.", () async {
      await backend.resume(ChatState.search.id);

      expect(api.calls, [
        ['resume', 2],
      ]);
    });

    test('when you cancel a message the server keeps for it, '
        'then the server is asked to take that message back.', () async {
      await backend.cancel(ChatState.search.id, 'held:1');

      expect(api.calls, [
        ['cancel', 2, 'held:1'],
      ]);
    });
  });
}
