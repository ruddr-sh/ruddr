import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../support/fixtures.dart';
import '../support/wire_fixtures.dart' as wire_fixtures;
import 'thread_races_test.dart' as races;
import 'thread_resync_test.dart'
    show RestartingBackend, idsIn, message, openThread, search;

/// The Bash call the push's Allow? asked about, which Claude wrote just
/// before its hook asked (SPEC §10).
final pushCall = ToolCall(
  id: 'push-call',
  at: DateTime(2026, 11, 6, 14, 29, 59),
  name: 'Bash',
  summary: 'Push the retry fix to its PR branch',
);

/// The agent's reply once the push went.
final reply = AgentMessage(
  id: 'reply',
  at: DateTime(2026, 11, 6, 14, 31),
  text: 'Pushed. The PR is open as a draft.',
);

/// The push's Allow?, as its card showed it.
final push = Approval(
  id: 'push',
  summary: FailedState.push,
  requestedAt: FailedState.askedAt,
  tool: 'Bash',
);

/// The line of the push's Allow?, which you allowed, at 14:30, when the
/// server first listed it pending: after the call, before the reply.
final pushLine = ApprovalLine(
  id: 'approval:push',
  at: FailedState.askedAt,
  approval: push,
  end: ApprovalEnd.allowed,
);

void main() {
  group("Given Search open on the push's call and the agent's reply after it,", () {
    late RestartingBackend backend;

    setUp(() {
      backend = RestartingBackend(
        threads: {
          search: [pushCall, reply],
        },
      );
    });

    test(
      "when the stream brings the line of the push's Allow? that went, "
      'then the line stands between the call and the reply, as its time puts it.',
      () async {
        final container = await openThread(backend, search);

        await backend.tell(search, ThreadChange(items: [pushLine]));

        expect(idsIn(container, search), [
          'push-call',
          'approval:push',
          'reply',
        ]);
      },
    );

    test("when the stream brings the line of the push's Allow? that went, "
        'then the line opens in.', () async {
      final container = await openThread(backend, search);

      await backend.tell(search, ThreadChange(items: [pushLine]));

      expect(
        container.read(threadProvider(search)).arrived,
        contains('approval:push'),
      );
    });

    test(
      "when its stream starts over with the line of the push's Allow?, which went while the window couldn't hear, "
      'then the line stands between the call and the reply.',
      () async {
        final container = await openThread(backend, search);

        await backend.tell(
          search,
          ThreadChange(lines: [pushLine], resync: true, reread: true),
        );

        expect(idsIn(container, search), [
          'push-call',
          'approval:push',
          'reply',
        ]);
      },
    );
  });

  test(
    "Given Search open on its turn alone, your message, the push's call and the reply, "
    'when its stream starts over with the line of an Allow? older than that turn, '
    'then the thread holds no line, which comes with its page.',
    () async {
      final backend = RestartingBackend(
        threads: {
          search: [message(1), message(2), pushCall, reply],
        },
        pageSize: 2,
      );
      final container = await openThread(backend, search);
      final older = ApprovalLine(
        id: 'approval:old',
        at: DateTime(2026, 11, 6, 14, 1, 30),
        approval: push,
        end: ApprovalEnd.noAnswer,
      );

      await backend.tell(
        search,
        ThreadChange(lines: [older], resync: true, reread: true),
      );

      expect(idsIn(container, search), ['m2', 'push-call', 'reply']);
    },
  );

  test("Given Search open on a page that holds the push's line, "
      'when its stream starts over with that line, '
      'then the thread holds it once.', () async {
    final backend = RestartingBackend(
      threads: {
        search: [pushCall, pushLine, reply],
      },
    );
    final container = await openThread(backend, search);

    await backend.tell(
      search,
      ThreadChange(lines: [pushLine], resync: true, reread: true),
    );

    expect(idsIn(container, search), ['push-call', 'approval:push', 'reply']);
  });

  group(
    'Given Search open on its newest page, at 14:35 and 14:36, while the page before it is on its way,',
    () {
      late races.HeldPages api;
      late ProviderContainer container;
      late Future<void> loading;

      setUp(() async {
        api = races.HeldPages()
          ..pages[(2, null)] = wire.ChatPage(
            items: [races.reply(35), races.reply(36)],
            before: 'older',
          );
        container = await races.openSearch(api);
        api.hold = true;
        loading = races.threadOf(container).loadOlder();
      });

      test(
        "when the stream brings the line of an Allow? asked at 14:30, and then that page comes, at 14:29 and 14:31, "
        "then the line stands among the page's items, as its time puts it.",
        () async {
          await api.tell(
            2,
            wire.ChatEvent(
              kind: wire.ChatEventKind.approvalResolved,
              items: [wire_fixtures.pushLine(end: wire.ApprovalEnd.allowed)],
            ),
          );
          await api.letIn(
            0,
            wire.ChatPage(items: [races.reply(29), races.reply(31)]),
          );
          await loading;

          expect(races.idsIn(container), [
            'm29',
            'approval:push',
            'm31',
            'm35',
            'm36',
          ]);
        },
      );

      test(
        'when that page comes, at 14:29 and 14:31, and then the stream brings the line of an Allow? asked at 14:30, '
        "then the line stands among the page's items, as its time puts it.",
        () async {
          await api.letIn(
            0,
            wire.ChatPage(items: [races.reply(29), races.reply(31)]),
          );
          await loading;
          await api.tell(
            2,
            wire.ChatEvent(
              kind: wire.ChatEventKind.approvalResolved,
              items: [wire_fixtures.pushLine(end: wire.ApprovalEnd.allowed)],
            ),
          );

          expect(races.idsIn(container), [
            'm29',
            'approval:push',
            'm31',
            'm35',
            'm36',
          ]);
        },
      );
    },
  );
}
