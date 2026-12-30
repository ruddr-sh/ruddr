import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/interrupted.dart' show nextTryWords;
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import '../support/wire_fixtures.dart';

void main() {
  group('Given Retry fix\'s row, its agent working on the push, '
      'when the app maps it,', () {
    late Chat chat;

    setUpAll(() {
      chat = chatOf(
        retryFixRow(
          status: statusOf(
            wire.AgentState.working,
            message: 'Pushing fix/sync-retry',
          ),
        ),
      );
    });

    test('then the chat has its name, its folder and its project.', () {
      expect(
        (chat.id, chat.name, chat.titled, chat.folder, chat.project),
        (
          const ChatId(1),
          'Retry fix',
          true,
          '/home/you/code/pebble_sync',
          'pebble_sync',
        ),
      );
    });

    test('then its agent is Claude in t7, drawn from its seed.', () {
      expect(
        (chat.kind, chat.agentId, chat.avatarSeed),
        (AgentKind.claude, 't7', 'aa53'),
      );
    });

    test('then its agent works, with hc\'s word and message.', () {
      expect(
        (chat.state, chat.word, chat.status, chat.since),
        (
          AgentState.working,
          'working',
          'Pushing fix/sync-retry',
          DateTime.utc(2026, 11, 6, 15, 28),
        ),
      );
    });
  });

  test('Given a row its agent hasn\'t named yet, '
      'when the app maps it, '
      'then the chat is a New chat, untitled.', () {
    final chat = chatOf(retryFixRow(name: null));

    expect((chat.name, chat.titled), ('New chat', false));
  });

  test(
    'Given a row whose transcript\'s latest line came after its latest message, '
    'when the app maps it, '
    'then the chat had something new at that line.',
    () {
      final chat = chatOf(
        retryFixRow(
          latestMessageAt: DateTime.utc(2026, 11, 6, 14, 29),
          latestLineAt: DateTime.utc(2026, 11, 6, 14, 30),
        ),
      );

      expect(chat.latestAt, DateTime.utc(2026, 11, 6, 14, 30));
    },
  );

  test('Given a row with no message and no line yet, '
      'when the app maps it, '
      'then the chat had something new when it was made.', () {
    final chat = chatOf(retryFixRow());

    expect(chat.latestAt, createdAt);
  });

  test('Given a row whose agent runs a command, '
      'when the app maps it, '
      'then the chat runs one.', () {
    final chat = chatOf(retryFixRow(runningCommand: 'dart test'));

    expect(chat.running, isTrue);
  });

  test('Given a row whose agent runs dart test since 14:02, '
      'when the app maps it, '
      'then the chat runs dart test since 14:02.', () {
    final chat = chatOf(
      retryFixRow(
        runningCommand: 'dart test',
        runningSince: DateTime.utc(2026, 11, 6, 14, 2),
      ),
    );

    expect(chat.command, 'dart test');
    expect(chat.commandSince, DateTime.utc(2026, 11, 6, 14, 2));
  });

  test(
    'Given a row whose agent left dart test running, which its adapter marks as code, '
    'when the app maps it, '
    "then the chat's command is code (S426).",
    () {
      final chat = chatOf(
        retryFixRow(runningCommand: 'dart test', runningCommandCode: true),
      );

      expect((chat.command, chat.commandCode), ('dart test', true));
    },
  );

  test(
    'Given a row from a server before S426, whose agent runs dart test, unmarked, '
    'when the app maps it, '
    "then the chat's command stays unmarked, for its line to read it as before (chat.md, One machine decides it, 3).",
    () {
      final chat = chatOf(retryFixRow(runningCommand: 'dart test'));

      expect((chat.command, chat.commandCode), ('dart test', null));
    },
  );

  test("Given Retry fix's row at 31,200 tokens of a 600,000 window, "
      'when the app maps it, '
      "then its agent's context is 31,200 tokens of 600,000.", () {
    final chat = chatOf(
      retryFixRow().copyWith(contextTokens: 31200, contextWindow: 600000),
    );

    expect(chat.context, const AgentContext(tokens: 31200, window: 600000));
  });

  test("Given Retry fix's row at 212,000 tokens with no window, "
      'when the app maps it, '
      "then its agent's context is 212,000 tokens with no window.", () {
    final chat = chatOf(retryFixRow().copyWith(contextTokens: 212000));

    expect(chat.context, const AgentContext(tokens: 212000));
  });

  test(
    "Given a row whose agent's context the server doesn't know yet, with its window known, "
    'when the app maps it, '
    'then the chat has no context.',
    () {
      final chat = chatOf(retryFixRow().copyWith(contextWindow: 600000));

      expect(chat.context, isNull);
    },
  );

  test(
    "Given a row whose agent's last turn ended at 15:20, its cache warm until 16:20, "
    'when the app maps it, '
    'then the chat has both.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          lastTurnEndedAt: DateTime.utc(2026, 11, 6, 15, 20),
          cacheWarmUntil: DateTime.utc(2026, 11, 6, 16, 20),
        ),
      );

      expect(
        (chat.turnEndedAt, chat.cacheWarmUntil),
        (DateTime.utc(2026, 11, 6, 15, 20), DateTime.utc(2026, 11, 6, 16, 20)),
      );
    },
  );

  test(
    'Given a row whose last turn ended by itself at 14:02, and whose newest was over at 14:20, as you stopped it, '
    'when the app maps it, '
    'then its newest turn was over at 14:20, its last own end still 14:02.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          lastTurnEndedAt: DateTime.utc(2026, 11, 6, 14, 2),
          turnOverAt: DateTime.utc(2026, 11, 6, 14, 20),
        ),
      );

      expect(
        (chat.turnOverAt, chat.turnEndedAt),
        (DateTime.utc(2026, 11, 6, 14, 20), DateTime.utc(2026, 11, 6, 14, 2)),
      );
    },
  );

  test('Given a row from a server before A480, whose last turn ended at 14:02, '
      'when the app maps it, '
      'then its newest turn was over at 14:02.', () {
    final chat = chatOf(
      retryFixRow().copyWith(lastTurnEndedAt: DateTime.utc(2026, 11, 6, 14, 2)),
    );

    expect(chat.turnOverAt, DateTime.utc(2026, 11, 6, 14, 2));
  });

  test('Given a row whose idle rule is off, '
      'when the app maps it, '
      "then the chat's idle rule is off.", () {
    final chat = chatOf(retryFixRow().copyWith(autoCompact: false));

    expect(chat.autoCompact, isFalse);
  });

  test("Given a Claude row that doesn't say whether its idle rule is on, "
      'when the app maps it, '
      "then the chat's idle rule is on, as the server's is for Claude.", () {
    final chat = chatOf(retryFixRow(), agents: FakeAgents.all);

    expect(chat.autoCompact, isTrue);
  });

  test("Given a Codex row that doesn't say whether its idle rule is on, "
      'when the app maps it, '
      "then the chat's idle rule is off, as the server's is for Codex.", () {
    final chat = chatOf(
      retryFixRow(kind: wire.AgentKind.codex),
      agents: FakeAgents.all,
    );

    expect(chat.autoCompact, isFalse);
  });

  test('Given a row you last saw at 15:20, whose agent answered you at 15:25, '
      'when the app maps it, '
      'then the chat was seen at 15:20 and answered at 15:25.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        seenAt: DateTime.utc(2026, 11, 6, 15, 20),
        answeredAt: DateTime.utc(2026, 11, 6, 15, 25),
      ),
    );

    expect(
      (chat.seenAt, chat.answeredAt),
      (DateTime.utc(2026, 11, 6, 15, 20), DateTime.utc(2026, 11, 6, 15, 25)),
    );
  });

  test('Given a row whose news came at 15:30, '
      'when the app maps it, '
      'then the chat had news at 15:30.', () {
    final chat = chatOf(
      retryFixRow().copyWith(newsAt: DateTime.utc(2026, 11, 6, 15, 30)),
    );

    expect(chat.newsAt, DateTime.utc(2026, 11, 6, 15, 30));
  });

  test('Given a row whose agent\'s machine had an event for you at 15:30, '
      'when the app maps it, '
      'then the chat\'s event for you came at 15:30.', () {
    final chat = chatOf(
      retryFixRow().copyWith(forYouAt: DateTime.utc(2026, 11, 6, 15, 30)),
    );

    expect(chat.forYouAt, DateTime.utc(2026, 11, 6, 15, 30));
  });

  test('Given a row you last wrote in at 15:30, '
      'when the app maps it, '
      'then you last wrote in the chat at 15:30.', () {
    final chat = chatOf(
      retryFixRow().copyWith(wroteAt: DateTime.utc(2026, 11, 6, 15, 30)),
    );

    expect(chat.wroteAt, DateTime.utc(2026, 11, 6, 15, 30));
  });

  test('Given a row whose agent\'s machine stands at work, hc saying it idles, '
      'when the app maps it, '
      'then its chat is at work.', () {
    final chat = chatOf(
      retryFixRow(
        status: statusOf(wire.AgentState.idle),
      ).copyWith(atWork: true),
    );

    expect(chat.atWork, isTrue);
  });

  test('Given a row whose agent\'s machine stands at rest, hc saying it works, '
      'when the app maps it, '
      'then its chat isn\'t at work.', () {
    final chat = chatOf(
      retryFixRow(
        status: statusOf(wire.AgentState.working),
      ).copyWith(atWork: false),
    );

    expect(chat.atWork, isFalse);
  });

  test('Given a row from a server before S211, hc saying its agent works, '
      'when the app maps it, '
      'then its chat is at work as hc says, with no event for you.', () {
    final chat = chatOf(retryFixRow(status: statusOf(wire.AgentState.working)));

    expect((chat.atWork, chat.forYouAt), (true, null));
  });

  test('Given a row whose terminal went, as it says its chat had one, '
      'when the app maps it, '
      'then the chat had a terminal.', () {
    final chat = chatOf(
      retryFixRow().copyWith(agentId: null, hadTerminal: true),
    );

    expect(chat.hadTerminal, isTrue);
  });

  group(
    'Given Retry fix\'s row, its agent blocked on the push\'s Allow? from its hook, '
    'when the app maps it,',
    () {
      late Chat chat;

      setUpAll(() {
        chat = chatOf(
          retryFixRow(
            status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
            approvals: [pushRequest()],
          ),
          agents: FakeAgents.all,
        );
      });

      test('then its agent rests, neither working nor stopped.', () {
        expect((chat.state, chat.stop), (AgentState.idle, null));
      });

      test('then it asks the push\'s Allow? of the hook.', () {
        expect(
          [
            for (final approval in chat.approvals)
              (approval.id, approval.kind, approval.tool, approval.summary),
          ],
          [
            (
              'push',
              ApprovalKind.hook,
              'Bash',
              'git push origin fix/sync-retry',
            ),
          ],
        );
      });
    },
  );

  test(
    'Given Retry fix\'s row with the push\'s Allow? from its hook, and a screen from before, '
    'when the app maps it, '
    'then the Allow? holds no screen, as its card shows none.',
    () {
      final chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
          approvals: [pushRequest()],
        ),
        screen: FailedState.screen,
        agents: FakeAgents.all,
      );

      expect(chat.approvals.single.screen, isNull);
    },
  );

  group('Given Retry fix\'s row at Claude\'s own dialog, with its screen, '
      'when the app maps it,', () {
    late Chat chat;

    setUpAll(() {
      chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
          approvals: [pushRequest(kind: wire.ApprovalKind.dialog)],
        ),
        screen: FailedState.screen,
        agents: FakeAgents.all,
      );
    });

    test('then its agent stopped at its own dialog.', () {
      expect(
        (chat.state, chat.stop),
        (AgentState.stopped, AgentStop.ownDialog),
      );
    });

    test('then the dialog\'s Allow? shows the screen.', () {
      expect(
        (chat.approvals.single.kind, chat.approvals.single.screen),
        (ApprovalKind.dialog, FailedState.screen),
      );
    });
  });

  test('Given a Codex row blocked on a permission, with its screen, '
      'when the app maps it, '
      'then its agent stopped at its own dialog, which its screen shows.', () {
    final chat = chatOf(
      retryFixRow(
        kind: wire.AgentKind.codex,
        status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
      ),
      screen: 'Allow command? [y/n]',
      agents: FakeAgents.all,
    );

    expect(
      (chat.kind, chat.state, chat.stop, chat.attention),
      (
        AgentKind.codex,
        AgentState.stopped,
        AgentStop.ownDialog,
        'Allow command? [y/n]',
      ),
    );
  });

  test('Given a Claude row blocked on a question, with its screen, '
      'when the app maps it, '
      'then its agent stopped at its own dialog, which its screen shows.', () {
    final chat = chatOf(
      retryFixRow(
        status: statusOf(wire.AgentState.blocked, blockKind: 'question'),
      ),
      screen: 'Which branch?',
    );

    expect(
      (chat.state, chat.stop, chat.attention),
      (AgentState.stopped, AgentStop.ownDialog, 'Which branch?'),
    );
  });

  test(
    'Given a row whose agent\'s program exited, with its screen, '
    'when the app maps it, '
    'then its agent stopped as its program exited, which its screen shows.',
    () {
      final chat = chatOf(
        retryFixRow(stopped: wire.AgentStop.exited),
        screen: r'$ ',
      );

      expect(
        (chat.state, chat.stop, chat.attention),
        (AgentState.stopped, AgentStop.exited, r'$ '),
      );
    },
  );

  test('Given a row stopped for a reason the app doesn\'t know, '
      'when the app maps it, '
      'then its agent stopped on an error.', () {
    final chat = chatOf(retryFixRow(stopped: wire.AgentStop.unknown));

    expect((chat.state, chat.stop), (AgentState.stopped, AgentStop.error));
  });

  test("Given a row whose agent's turn ended short on capacity, its 2nd try "
      'due at 14:36, '
      'when the app maps it, '
      'then its chat carries the interruption, its agent at rest.', () {
    final chat = chatOf(
      retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
        interruption: wire.Interruption(
          cause: wire.InterruptionCause.capacity,
          since: DateTime(2026, 11, 6, 14, 30),
          attempt: 1,
          nextTryAt: DateTime(2026, 11, 6, 14, 36),
        ),
      ),
    );

    expect(
      (chat.state, chat.interruption),
      (
        AgentState.idle,
        Interruption(
          cause: InterruptionCause.capacity,
          since: DateTime(2026, 11, 6, 14, 30),
          attempt: 1,
          nextTryAt: DateTime(2026, 11, 6, 14, 36),
        ),
      ),
    );
  });

  test(
    "Given a row whose agent's turn ended short on its usage limit, its question answered for you at 14:30, "
    'when the app maps it, '
    'then its chat carries the answer at 14:30.',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.usageLimit,
            since: DateTime(2026, 11, 6, 14, 30),
            resetsAt: DateTime(2026, 11, 6, 15, 10),
            nextTryAt: DateTime(2026, 11, 6, 15, 15),
            answeredAt: DateTime(2026, 11, 6, 14, 30),
          ),
        ),
      );

      expect(chat.interruption?.answeredAt, DateTime(2026, 11, 6, 14, 30));
    },
  );

  test(
    "Given a row whose agent's interruption waits for you, past its 6 hours, "
    'when the app maps it, '
    'then its agent stopped, interrupted.',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.connection,
            since: DateTime(2026, 11, 6, 8, 30),
            waitsForYouSince: DateTime(2026, 11, 6, 14, 30),
          ),
        ),
      );

      expect(
        (chat.state, chat.stop),
        (AgentState.stopped, AgentStop.interrupted),
      );
    },
  );

  test(
    "Given a row whose agent's lost connection was given up 14 hours after it stopped, its server's computer asleep for 8 of them, "
    'when the app maps it, '
    'then its chat says it had no success in 6 hours (S866).',
    () {
      final chat = chatOf(
        retryFixRow(status: statusOf(wire.AgentState.idle)).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.connection,
            since: DateTime(2026, 11, 5, 23, 50),
            asleepMs: const Duration(hours: 8).inMilliseconds,
            waitsForYouSince: DateTime(2026, 11, 6, 13, 50),
          ),
        ),
      );

      expect(
        nextTryWords(
          chat.interruption!,
          DateTime(2026, 11, 6, 14),
          Hours.twentyFour,
        ),
        'no success in 6 hours',
      );
    },
  );

  test("Given a row whose agent's interruption is of a cause the app doesn't "
      'know, '
      'when the app maps it, '
      'then it reads as another cause.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        interruption: wire.Interruption(cause: wire.InterruptionCause.unknown),
      ),
    );

    expect(chat.interruption?.cause, InterruptionCause.other);
  });

  test(
    "Given S233's row of an agent a restart stopped in its turn, paused at 14:33, its terminal gone, its interruption the restart's, going on at 14:36, "
    'when the app maps it, '
    "then the chat is paused and shows the restart's interruption, going on at 14:36 (A180).",
    () {
      final goesOnAt = DateTime.utc(2026, 11, 28, 14, 36);
      final chat = chatOf(
        retryFixRow().copyWith(
          agentId: null,
          pausedAt: DateTime.utc(2026, 11, 28, 14, 33),
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.restart,
            since: DateTime.utc(2026, 11, 28, 14, 33),
            nextTryAt: goesOnAt,
          ),
        ),
      );

      expect(
        (chat.paused, chat.interrupted?.cause, chat.interrupted?.nextTryAt),
        (true, InterruptionCause.restart, goesOnAt),
      );
    },
  );

  test(
    "Given S233's row of an agent whose lost connection a restart kept as it paused it at 08:00, its terminal gone, Ruddr giving up on it then past its 6 hours, "
    'when the app maps it, '
    'then its agent stops on the interruption for you, as the row unpaused does.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          agentId: null,
          pausedAt: DateTime.utc(2026, 11, 7, 8),
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.connection,
            since: DateTime.utc(2026, 11, 6, 18),
            waitsForYouSince: DateTime.utc(2026, 11, 7, 8),
          ),
        ),
      );

      expect((chat.stop, chat.stopReachesYou), (AgentStop.interrupted, true));
    },
  );

  test('Given a row whose agent is done, with a screen from before, '
      'when the app maps it, '
      'then its agent rests, and no screen needs you.', () {
    final chat = chatOf(
      retryFixRow(status: statusOf(wire.AgentState.done)),
      screen: FailedState.screen,
    );

    expect((chat.state, chat.attention), (AgentState.idle, null));
  });

  test(
    "Given a row of a program the app doesn't know, Claude and Codex described, "
    'when the app maps it, '
    'then its agent keeps a kind of its own, which no descriptor describes, shown as Agent.',
    () {
      final chat = chatOf(
        retryFixRow(kind: wire.AgentKind.unknown),
        agents: FakeAgents.all,
      );

      expect(
        (chat.kind, FakeAgents.all.of(chat.kind).name),
        (AgentKind.unknown, 'Agent'),
      );
    },
  );

  test(
    "Given Retry fix's row, the push's Allow? carrying its coordinator's note as its forward, "
    'when the app maps it, '
    'then the Allow? carries the note.',
    () {
      final chat = chatOf(
        retryFixRow(
          approvals: [
            pushRequest(forward: 'The PR is reviewed; the push opens it.'),
          ],
        ),
      );

      expect(
        chat.approvals.single.forward,
        'The PR is reviewed; the push opens it.',
      );
    },
  );

  test(
    "Given Retry fix's row stopped on an error, its stop carrying the server's reason as its forward, "
    'when the app maps it, '
    "then the chat's stop carries the reason.",
    () {
      final chat = chatOf(
        retryFixRow(
          stopped: wire.AgentStop.error,
          stopForward: "Its coordinator isn't running",
        ),
      );

      expect(
        (chat.stop, chat.stopForward),
        (AgentStop.error, "Its coordinator isn't running"),
      );
    },
  );

  test('Given an Allow? of a kind the app doesn\'t know, '
      'when the app maps it, '
      'then it is the hook\'s.', () {
    final approval = approvalOf(pushRequest(kind: wire.ApprovalKind.unknown));

    expect(approval.kind, ApprovalKind.hook);
  });

  test('Given the line of a key you pressed from the server, '
      'when the app maps it, '
      'then it maps to no line.', () {
    final item = itemOf(
      itemOfKind(
        wire.ChatItemKind.notice,
        text: 'You pressed Esc',
      ).copyWith(id: 'live:key:3'),
    );

    expect(item, isNull);
  });

  test('Given a live notice that a first message did not go in, '
      'when the app maps it, '
      'then it is marked as absent from history pages.', () {
    final item = itemOf(
      itemOfKind(
        wire.ChatItemKind.notice,
        text: "Your first message didn't go in: still starting",
      ).copyWith(id: 'live:task:1'),
    );

    expect((item as Notice).live, isTrue);
  });

  test('Given a notice written in the agent\'s transcript, '
      'when the app maps it, '
      'then it is marked as available on history pages.', () {
    final item = itemOf(
      itemOfKind(wire.ChatItemKind.notice, text: 'Compacting conversation'),
    );

    expect((item as Notice).live, isFalse);
  });

  group('Given transcript items,', () {
    test('when the app maps a message of yours the agent hasn\'t taken, '
        'then it is your message, queued.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.userText,
          text: 'And the same in dark theme.',
          queued: true,
        ),
      );

      expect(item, isA<YourMessage>());
      item as YourMessage;
      expect((item.text, item.queued), ('And the same in dark theme.', true));
    });

    test('when the app maps a block of the agent\'s message, '
        'then it is the agent\'s, with its message.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.assistantText,
          text: 'Pushed.',
          messageId: 'm-1',
        ),
      );

      expect(item, isA<AgentMessage>());
      item as AgentMessage;
      expect(
        (item.text, item.messageId, item.progress),
        ('Pushed.', 'm-1', false),
      );
    });

    test('when the app maps a progress note of the agent\'s, '
        'then it is the agent\'s words, as a progress note.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.progressNote,
          text: 'I’ll run `ls` in the workspace folder.',
        ),
      );

      expect(item, isA<AgentMessage>());
      item as AgentMessage;
      expect(
        (item.text, item.progress),
        ('I’ll run `ls` in the workspace folder.', true),
      );
    });

    test('when the app maps a call, '
        'then it is a call of its tool, on its summary.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.toolCall,
          toolName: 'Bash',
          toolSummary: 'git push origin fix/sync-retry',
        ),
      );

      expect(item, isA<ToolCall>());
      item as ToolCall;
      expect(
        (item.name, item.summary),
        ('Bash', 'git push origin fix/sync-retry'),
      );
    });

    test('when the app maps a call whose words its adapter marks as code, '
        'then its words are code (S426).', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.toolCall,
          toolName: 'exec',
          toolSummary: 'git push origin fix/sync-retry',
          toolSummaryCode: true,
        ),
      );

      expect(item, isA<ToolCall>());
      item as ToolCall;
      expect(
        (item.summary, item.summaryCode),
        ('git push origin fix/sync-retry', true),
      );
    });

    test(
      'when the app maps a call from a server before S426, unmarked, '
      'then its words stay unmarked, for its line to read them as before (chat.md, One machine decides it, 3).',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.toolCall,
            toolName: 'exec',
            toolSummary: 'git push origin fix/sync-retry',
          ),
        );

        expect(item, isA<ToolCall>());
        expect((item! as ToolCall).summaryCode, isNull);
      },
    );

    test(
      'when the app maps a poll the server names the command of, dart test, which the call that left it running marks as code (S426), '
      'then it waits on dart test, as code.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.toolCall,
            toolName: 'exec',
            toolSummary:
                'const r = await tools.write_stdin({session_id: 9292});',
            running: true,
            noStep: true,
            waitsOn: 'dart test',
            waitsOnCode: true,
          ),
        );

        expect(item, isA<ToolCall>());
        final call = item! as ToolCall;
        expect((call.waitsOn, call.waitsOnCode), ('dart test', true));
      },
    );

    test(
      "when the app maps a call the server gives the edit kind, its tool as Grok called it editToolCall (S424), "
      'then it is an edit, its tool as called editToolCall.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.toolCall,
            toolName: 'Edit',
            toolKind: wire.ToolKind.edit,
            toolAsCalled: 'editToolCall',
            toolSummary: 'lib/search/empty_state.dart',
          ),
        );

        expect(item, isA<ToolCall>());
        item as ToolCall;
        expect((item.kind, item.asCalled), (ToolKind.edit, 'editToolCall'));
      },
    );

    test(
      "when the app maps a call of a kind it doesn't know, as a newer server's, "
      'then it has no kind, which its line draws as Other (tool-icons/p1 A).',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.toolCall,
            toolName: 'probe · echo',
            toolKind: wire.ToolKind.unknown,
            toolSummary: 'hello',
          ),
        );

        expect(item, isA<ToolCall>());
        expect((item! as ToolCall).kind, isNull);
      },
    );

    test(
      'when the app maps a running call the server marks as no step of its agent\'s, a poll of a command left running (S58), '
      'then it is a call that polls.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.toolCall,
            toolName: 'exec',
            toolSummary:
                'const r = await tools.write_stdin({session_id: 9292});',
            running: true,
            noStep: true,
          ),
        );

        expect(item, isA<ToolCall>());
        expect((item! as ToolCall).polls, isTrue);
      },
    );

    test(
      'when the app maps a poll the server names the command of, dart test, the one the call that left it running ran (S321), '
      'then it is a call that polls, waiting on dart test.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.toolCall,
            toolName: 'exec',
            toolSummary:
                'const r = await tools.write_stdin({session_id: 9292});',
            running: true,
            noStep: true,
            waitsOn: 'dart test',
          ),
        );

        expect(item, isA<ToolCall>());
        final call = item! as ToolCall;
        expect(
          (polls: call.polls, waitsOn: call.waitsOn),
          (polls: true, waitsOn: 'dart test'),
        );
      },
    );

    test(
      'when the app maps an ended call the server marks as no step of its agent\'s, the record of a command left running that landed once its agent took another step since its call\'s output (S321), '
      'then it is no step, and no poll.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.toolCall,
            toolName: 'command',
            toolSummary: 'sleep 15; echo probe-done',
            noStep: true,
          ),
        );

        expect(item, isA<ToolCall>());
        final call = item! as ToolCall;
        expect(
          (noStep: call.noStep, polls: call.polls),
          (noStep: true, polls: false),
        );
      },
    );

    test('when the app maps an Artifact call the server marks a file of, '
        'then it is a call of Artifact naming that file.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.toolCall,
          toolName: 'Artifact',
          toolSummary: '/home/you/code/kestrel/reports/weekly.html',
          toolFiles: ['/home/you/code/kestrel/reports/weekly.html'],
        ),
      );

      expect(item, isA<ToolCall>());
      item as ToolCall;
      expect(
        (item.name, item.files?.join(', ')),
        ('Artifact', '/home/you/code/kestrel/reports/weekly.html'),
      );
    });

    test('when the app maps a call of a run, the fourth of it, '
        'then it carries its run and its place in it.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.toolCall,
          toolName: 'Bash',
          toolSummary: 'make test',
          runId: 'call-1',
          runAt: 3,
        ),
      );

      expect((item!.runId, item.runAt), ('call-1', 3));
    });

    test(
      'when the app maps the rest of a run, six of its places from its third, '
      'then it stands for those six places of its run alone.',
      () {
        final rest =
            itemOf(
                  itemOfKind(
                    wire.ChatItemKind.runRest,
                    runId: 'call-1',
                    runAt: 2,
                    wholeLength: 6,
                  ),
                )!
                as RunRest;

        expect(
          [for (var at = 0; at < 10; at++) rest.holds('call-1', at)],
          [false, false, true, true, true, true, true, true, false, false],
        );
      },
    );

    test(
      'when the app maps the lines of a run that are no calls, the agent\'s words, a message from another agent and a change of S24, at its fourth to sixth places, '
      'then each carries its run and its place in it.',
      () {
        final items = [
          itemOf(
            itemOfKind(
              wire.ChatItemKind.assistantText,
              text: 'Next, the server.',
              runId: 'call-1',
              runAt: 3,
            ),
          ),
          itemOf(
            itemOfKind(
              wire.ChatItemKind.fromAgent,
              text: 'Captured at both widths.',
              fromTerminal: 't11',
              runId: 'call-1',
              runAt: 4,
            ),
          ),
          itemOf(
            itemOfKind(
              wire.ChatItemKind.stateUpdated,
              text: 'Review round 3 · server-reviewer',
              runId: 'call-1',
              runAt: 5,
            ).copyWith(stateBlock: 's24'),
          ),
        ];

        expect(
          [for (final item in items) (item!.runId, item.runAt)],
          [('call-1', 3), ('call-1', 4), ('call-1', 5)],
        );
      },
    );

    test(
      'when the app maps Ruddr\'s line of a usage limit that stands under the agent\'s words of it, stamped as those words at the eighth place of a run, '
      'then it carries that run and that place.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.limitReached,
            runId: 'call-1',
            runAt: 7,
          ).copyWith(
            subscriptionLine: wire.SubscriptionLine(subscription: 'Main'),
          ),
        );

        expect((item!.runId, item.runAt), ('call-1', 7));
      },
    );

    test(
      'when the app maps Ruddr\'s lines of a pin to Second, of a pick of Second and of a wait for a limit, stamped at the ninth to eleventh places of a run, '
      'then each carries that run and its place.',
      () {
        final items = [
          itemOf(
            itemOfKind(
              wire.ChatItemKind.subscriptionChoice,
              runId: 'call-1',
              runAt: 8,
            ).copyWith(
              subscriptionLine: wire.SubscriptionLine(
                subscription: 'Second',
                pinned: true,
              ),
            ),
          ),
          itemOf(
            itemOfKind(
              wire.ChatItemKind.subscriptionChoice,
              runId: 'call-1',
              runAt: 9,
            ).copyWith(
              subscriptionLine: wire.SubscriptionLine(
                subscription: 'Second',
                picked: true,
              ),
            ),
          ),
          itemOf(
            itemOfKind(
              wire.ChatItemKind.limitWait,
              runId: 'call-1',
              runAt: 10,
            ).copyWith(
              subscriptionLine: wire.SubscriptionLine(
                subscription: 'Second',
                window: wire.UsageWindowKind.fiveHours,
                waitsFor: wire.LimitWait.moveAt,
                goesOnAt: DateTime(2026, 11, 27, 11),
              ),
            ),
          ),
        ];

        expect(
          [for (final item in items) (item!.runId, item.runAt)],
          [('call-1', 8), ('call-1', 9), ('call-1', 10)],
        );
      },
    );

    test('when the app maps a call\'s result, '
        'then the thread draws nothing for it.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.toolResult));

      expect(item, isNull);
    });

    test('when the app maps an item of a kind it doesn\'t know, '
        'then the thread draws nothing for it.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.unknown));

      expect(item, isNull);
    });

    test(
      "when the app maps the line of the push's Allow? that you allowed, "
      'then it is that line, with what the card showed, Allowed, at the time the server first listed it.',
      () {
        final item = itemOf(pushLine(end: wire.ApprovalEnd.allowed));

        expect(
          switch (item) {
            ApprovalLine(:final id, :final at, :final approval, :final end) => (
              id,
              at,
              approval.id,
              approval.tool,
              approval.summary,
              approval.requestedAt,
              end,
            ),
            _ => item,
          },
          (
            'approval:push',
            DateTime.utc(2026, 11, 6, 14, 30, 1),
            'push',
            'Bash',
            'git push origin fix/sync-retry',
            DateTime.utc(2026, 11, 6, 14, 30),
            ApprovalEnd.allowed,
          ),
        );
      },
    );

    test("when the app maps the line of the push's Allow? that you denied, "
        'then it says Denied.', () {
      final item = itemOf(pushLine(end: wire.ApprovalEnd.denied));

      expect((item as ApprovalLine).end, ApprovalEnd.denied);
    });

    test(
      "when the app maps the line of the push's Allow? that went with no answer, "
      'then it says No answer.',
      () {
        final item = itemOf(pushLine(end: wire.ApprovalEnd.noAnswer));

        expect((item as ApprovalLine).end, ApprovalEnd.noAnswer);
      },
    );

    test(
      "when the app maps the line of the push's Allow? with an end it doesn't know, "
      'then it says No answer.',
      () {
        final item = itemOf(pushLine(end: wire.ApprovalEnd.unknown));

        expect((item as ApprovalLine).end, ApprovalEnd.noAnswer);
      },
    );

    test('when the app maps an update of a block of its chat\'s state, '
        'then the thread draws nothing for it yet.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.stateUpdated));

      expect(item, isNull);
    });

    test('when the app maps a drop of a block of its chat\'s state, '
        'then the thread draws nothing for it yet.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.stateDropped));

      expect(item, isNull);
    });

    test('when the app maps a decision\'s card, '
        'then the thread draws nothing for it yet.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.decisionCard));

      expect(item, isNull);
    });

    test('when the app maps a line of a decision\'s, '
        'then the thread draws nothing for it yet.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.decisionLine));

      expect(item, isNull);
    });

    test('when the app maps a compaction you asked for, '
        'then it is a compaction of yours.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.compaction, text: 'manual'),
      );

      expect((item as Compaction).cause, CompactionCause.you);
    });

    test('when the app maps a compaction of a full window, '
        'then it is a compaction of the full window.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.compaction, text: 'auto'),
      );

      expect((item as Compaction).cause, CompactionCause.fullWindow);
    });

    test(
      "when the app maps a compaction the server says the idle rule ran, which Claude's trigger calls manual, "
      'then it is a compaction of the idle rule.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
            text: 'manual',
          ).copyWith(compactionCause: wire.CompactionCause.idle),
        );

        expect((item as Compaction).cause, CompactionCause.idle);
      },
    );

    test(
      "when the app maps a compaction the server says Pause all ran, which Claude's trigger calls manual, "
      'then it is a compaction of the pause.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
            text: 'manual',
          ).copyWith(compactionCause: wire.CompactionCause.pause),
        );

        expect((item as Compaction).cause, CompactionCause.pause);
      },
    );

    test(
      "when the app maps a compaction the server says you asked for, with no trigger of Claude's, as Codex's, "
      'then it is a compaction of yours.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
          ).copyWith(compactionCause: wire.CompactionCause.you),
        );

        expect((item as Compaction).cause, CompactionCause.you);
      },
    );

    test(
      "when the app maps a compaction the server says its coordinator asked for, which Claude's trigger calls manual, "
      'then it is a compaction by its coordinator.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
            text: 'manual',
          ).copyWith(compactionCause: wire.CompactionCause.agent),
        );

        expect((item as Compaction).cause, CompactionCause.agent);
      },
    );

    test(
      "when the app maps a compaction the server says unit S163 asked for, which Claude's trigger calls manual, "
      'then it is a compaction for unit S163.',
      () {
        final item = itemOf(
          itemOfKind(wire.ChatItemKind.compaction, text: 'manual').copyWith(
            compactionCause: wire.CompactionCause.unit,
            compactionUnit: 'S163',
          ),
        );

        expect(
          [(item as Compaction).cause, item.unit],
          [CompactionCause.unit, 'S163'],
        );
      },
    );

    test(
      "when the app maps a compaction the server says a pick asked for, which Claude's trigger calls manual, "
      'then it is a compaction for a pick.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
            text: 'manual',
          ).copyWith(compactionCause: wire.CompactionCause.pick),
        );

        expect((item as Compaction).cause, CompactionCause.pick);
      },
    );

    test(
      "when the app maps a compaction the server says a Codex role asked for, with no trigger of Codex's, "
      'then it is a compaction for its role.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
          ).copyWith(compactionCause: wire.CompactionCause.role),
        );

        expect((item as Compaction).cause, CompactionCause.role);
      },
    );

    test(
      "when the app maps a compaction the server says a resume asked for, which Claude's trigger calls manual, "
      'then it is a compaction to resume.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
            text: 'manual',
          ).copyWith(compactionCause: wire.CompactionCause.resume),
        );

        expect((item as Compaction).cause, CompactionCause.resume);
      },
    );

    test(
      'when the app maps a compaction the server says its coordinator asked for with the focus "keep the plan", '
      'then it is a compaction by the coordinator with that focus, seen.',
      () {
        final item = itemOf(
          itemOfKind(wire.ChatItemKind.compaction, text: 'manual').copyWith(
            compactionCause: wire.CompactionCause.agent,
            compactionFocus: 'keep the plan',
          ),
        );

        expect(
          [(item as Compaction).cause, item.focus, item.seen],
          [CompactionCause.agent, 'keep the plan', isTrue],
        );
      },
    );

    test(
      'when the app maps the server\'s line of a compaction for a pick not seen within its limit, '
      'then it is a compaction for a pick, not seen.',
      () {
        final item = itemOf(
          itemOfKind(wire.ChatItemKind.compaction).copyWith(
            compactionCause: wire.CompactionCause.pick,
            compactionSeen: false,
          ),
        );

        expect(
          [(item as Compaction).cause, item.seen],
          [CompactionCause.pick, isFalse],
        );
      },
    );

    test(
      "when the app maps a compaction the server says filled the window, with no trigger of Claude's, as Codex's, "
      'then it is a compaction of the full window.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
          ).copyWith(compactionCause: wire.CompactionCause.fullWindow),
        );

        expect((item as Compaction).cause, CompactionCause.fullWindow);
      },
    );

    test(
      "when the app maps a compaction of a cause it doesn't know, which Claude's trigger calls auto, "
      'then it is a compaction with no cause.',
      () {
        final item = itemOf(
          itemOfKind(
            wire.ChatItemKind.compaction,
            text: 'auto',
          ).copyWith(compactionCause: wire.CompactionCause.unknown),
        );

        expect((item as Compaction).cause, isNull);
      },
    );

    test(
      "when a newer server's compaction comes with a cause the app never heard of, "
      'then it is a compaction with no cause.',
      () {
        final json =
            itemOfKind(
                wire.ChatItemKind.compaction,
                text: 'manual',
              ).copyWith(compactionCause: wire.CompactionCause.pause).toJson()
              ..['compactionCause'] = 'tidying';

        final item = itemOf(wire.ChatItem.fromJson(json));

        expect((item as Compaction).cause, isNull);
      },
    );

    test('when the app maps a compaction from 212,000 tokens to 31,200, '
        'then it is a compaction from 212,000 to 31,200.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.compaction).copyWith(
          compactionCause: wire.CompactionCause.idle,
          contextBefore: 212000,
          contextAfter: 31200,
        ),
      );

      expect(((item as Compaction).before, item.after), (212000, 31200));
    });

    test('when the app maps an artifact, '
        'then it is the artifact, by its title.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.artifact,
          artifactTitle: 'Projects view',
          artifactUrl: 'https://claude.ai/artifact/projects-view',
        ),
      );

      expect((item as Artifact).title, 'Projects view');
    });

    test('when the app maps an artifact, '
        'then it keeps its address, which its line opens.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.artifact,
          artifactTitle: 'Projects view',
          artifactUrl: 'https://claude.ai/artifact/projects-view',
        ),
      );

      expect(
        (item as Artifact).url,
        Uri.parse('https://claude.ai/artifact/projects-view'),
      );
    });

    test('when the app maps an artifact with no title, '
        'then it is the artifact, by its link.', () {
      final item = itemOf(
        itemOfKind(
          wire.ChatItemKind.artifact,
          artifactUrl: 'https://claude.ai/artifact/projects-view',
        ),
      );

      expect(
        (item as Artifact).title,
        'https://claude.ai/artifact/projects-view',
      );
    });

    test('when the app maps a notice, '
        'then it is a notice with its words.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.notice, text: 'Interrupted by you'),
      );

      expect((item as Notice).text, 'Interrupted by you');
    });

    test('when the app maps a line too large to read, '
        'then it is one.', () {
      final item = itemOf(itemOfKind(wire.ChatItemKind.tooLarge));

      expect(item, isA<TooLarge>());
    });

    test('when the app maps a thinking block, '
        'then it is the agent\'s thinking.', () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.thinking, text: 'The branch is ready.'),
      );

      expect((item as Thinking).text, 'The branch is ready.');
    });
  });

  test(
    'Given a wire message from an agent the app started, '
    'when the app maps it, '
    'then it is that agent\'s message, with its terminal, its name and its chat.',
    () {
      final source = itemOfKind(
        wire.ChatItemKind.fromAgent,
        text: 'A and B, captured at both widths in light and dark.',
        fromTerminal: 't11',
        fromName: 'prototyper',
        fromChatId: 3,
      );

      final item = itemOf(source);

      expect(item, isA<FromAgent>());
      item as FromAgent;
      expect(
        (item.text, item.terminal, item.name, item.chat),
        (
          'A and B, captured at both widths in light and dark.',
          't11',
          'prototyper',
          const ChatId(3),
        ),
      );
    },
  );

  test(
    'Given a wire message from an agent the app didn\'t start and hc doesn\'t name, '
    'when the app maps it, '
    'then it is the message of that agent\'s terminal alone.',
    () {
      final source = itemOfKind(
        wire.ChatItemKind.fromAgent,
        text: 'B: recent searches sit under the thumb.',
        fromTerminal: 't12',
      );

      final item = itemOf(source);

      expect(item, isA<FromAgent>());
      item as FromAgent;
      expect((item.terminal, item.name, item.chat), ('t12', null, null));
    },
  );
}
