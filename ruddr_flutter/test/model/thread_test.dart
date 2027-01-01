import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

/// What [entry] draws, by the ids of its items: a bubble, yours or the
/// agent's, a run of information lines, a pause or pick's line,
/// a move to another agent's line, a disk's outage, a routine's, an Allow? or a stop, a
/// decision's card, a page's, an issue's, or where the line of what the agent
/// does now stands.
String shapeOf(ThreadEntry entry) => switch (entry) {
  Bubble(yours: true, :final blocks) => 'yours: ${idsOf(blocks)}',
  Bubble(:final blocks) => 'agent: ${idsOf(blocks)}',
  Run(:final lines) => 'run: ${idsOf(lines)}',
  PauseLine(:final item) => 'pause: ${item.id}',
  RunsOnLine(:final item) => 'runs on: ${item.id}',
  NewVersionLine(:final item) => 'new version: ${item.id}',
  LostConnectionPiece(:final item) => 'lost connection: ${item.id}',
  SwitchLine(:final item) => 'switch: ${item.id}',
  AgentSwitchLine(:final item) => 'agent switch: ${item.id}',
  DiskOutageLine(:final item) => 'disk outage: ${item.id}',
  RoutinePiece(:final item) => 'routine: ${item.id}',
  Attention(:final item) => 'attention: ${item.id}',
  DecisionCardPiece(:final item) => 'card: ${item.id}',
  PageCardPiece(:final item) => 'page card: ${item.id}',
  IssueCardPiece(:final item) => 'issue card: ${item.id}',
  ThreadLinePiece(:final item) => 'thread line: ${item.id}',
  NowLine() => 'now',
};

String idsOf(List<ThreadItem> items) => items.map((item) => item.id).join(' ');

void main() {
  test('Given your message and the agent\'s reply in two blocks, '
      'when the thread is drawn, '
      'then your message is a bubble and both blocks share one bubble.', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final items = [
      YourMessage(id: 'ask', at: at, text: 'Next: the empty state for Search.'),
      AgentMessage(
        id: 'reply-1',
        at: at,
        messageId: 'reply',
        text: 'Two layouts are ready.',
      ),
      AgentMessage(
        id: 'reply-2',
        at: at,
        messageId: 'reply',
        text: 'Your call.',
      ),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['yours: ask', 'agent: reply-1 reply-2']);
  });

  test('Given two replies of the agent in a row, '
      'when the thread is drawn, '
      'then each reply is a bubble of its own.', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final items = [
      AgentMessage(id: 'a', at: at, messageId: 'first', text: 'Done.'),
      AgentMessage(id: 'b', at: at, messageId: 'second', text: 'Also done.'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['agent: a', 'agent: b']);
  });

  test('Given blocks of the agent that name no message, as Codex\'s, '
      'when the thread is drawn, '
      'then each block is a bubble of its own.', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final items = [
      AgentMessage(id: 'a', at: at, text: 'Reading the tests.'),
      AgentMessage(id: 'b', at: at, text: 'They pass.'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['agent: a', 'agent: b']);
  });

  test('Given two of your messages in a row, '
      'when the thread is drawn, '
      'then each is a bubble of its own.', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final items = [
      YourMessage(id: 'a', at: at, text: 'Next: Search.'),
      YourMessage(id: 'b', at: at, text: 'Both widths, please.'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['yours: a', 'yours: b']);
  });

  test(
    'Given calls, thinking, a notice, a line too large and an artifact between two messages, '
    'when the thread is drawn, '
    'then all but the thinking are one run between the two bubbles.',
    () {
      final at = DateTime(2026, 11, 6, 14, 10);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Next: Search.'),
        Thinking(id: 'think', at: at, text: 'Two layouts, then.'),
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
        Notice(id: 'notice', at: at, text: 'Interrupted'),
        TooLarge(id: 'large', at: at),
        Artifact(id: 'page', at: at, title: 'Search: empty state'),
        AgentMessage(id: 'reply', at: at, messageId: 'reply', text: 'Ready.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'run: ls notice large page',
        'agent: reply',
      ]);
    },
  );

  test('Given an agent at work whose thinking ends the thread, '
      'when the thread is drawn, '
      'then its run holds the call alone, and the thread ends on what the '
      'agent does now, thinking.', () {
    final at = DateTime(2026, 11, 6, 14, 10);
    final items = [
      YourMessage(id: 'ask', at: at, text: 'Next: Search.'),
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Thinking(id: 'think', at: at, text: 'Two layouts, then.'),
    ];

    final entries = entriesOf(items, working: true);

    expect(entries.map(shapeOf), ['yours: ask', 'run: ls', 'now']);
    expect(liveSaysOf(items).thinking, isTrue);
  });

  test('Given an agent at work whose thinking a call follows, '
      'when the thread is drawn, '
      'then its run holds the calls alone, and the agent thinks no more.', () {
    final at = DateTime(2026, 11, 6, 14, 10);
    final items = [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Thinking(id: 'think', at: at, text: 'Two layouts, then.'),
      ToolCall(id: 'send', at: at, name: 'Bash', summary: 'cmdr agent send'),
    ];

    final entries = entriesOf(items, working: true);

    expect(entries.map(shapeOf), ['run: ls send', 'now']);
    expect(liveSaysOf(items).thinking, isFalse);
  });

  test('Given an agent at work whose thinking its reply follows, '
      'when the thread is drawn, '
      'then no run is left between your message and the reply.', () {
    final at = DateTime(2026, 11, 6, 14, 10);
    final items = [
      YourMessage(id: 'ask', at: at, text: 'Next: Search.'),
      Thinking(id: 'think', at: at, text: 'Two layouts, then.'),
      AgentMessage(id: 'reply', at: at, messageId: 'reply', text: 'Ready.'),
    ];

    final entries = entriesOf(items, working: true);

    expect(entries.map(shapeOf), ['yours: ask', 'agent: reply', 'now']);
  });

  test('Given an agent at work whose thinking only your queued and held '
      'messages follow, '
      'when the thread is drawn, '
      'then what the agent does now, thinking, ends the rest, above them.', () {
    final at = DateTime(2026, 11, 6, 14, 10);
    final items = [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Thinking(id: 'think', at: at, text: 'Two layouts, then.'),
      YourMessage(id: 'later', at: at, text: 'And B.', queued: true),
      YourMessage(
        id: 'held',
        at: at,
        text: '@reviewer look too.',
        queued: true,
        held: true,
      ),
    ];

    final entries = entriesOf(items, working: true);

    expect(entries.map(shapeOf), [
      'run: ls',
      'now',
      'yours: later',
      'yours: held',
    ]);
    expect(liveSaysOf(items).thinking, isTrue);
  });

  test('Given an idle agent whose thinking ends the thread, '
      'when the thread is drawn, '
      'then the thinking is gone, and nothing says what the agent does.', () {
    final at = DateTime(2026, 11, 6, 14, 10);
    final items = [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Thinking(id: 'think', at: at, text: 'Two layouts, then.'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['run: ls']);
  });

  test(
    'Given a block of the agent\'s reply, a call, and another block of the same reply, '
    'when the thread is drawn, '
    'then the call parts them into a bubble, a run and a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 10);

      final items = [
        AgentMessage(id: 'a', at: at, messageId: 'reply', text: 'Checking.'),
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
        AgentMessage(id: 'b', at: at, messageId: 'reply', text: 'Both run.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['agent: a', 'run: ls', 'agent: b']);
    },
  );

  test(
    "Given a chat that begins with a member's mail and a call, then your note on a page, a call, words the server says are to you in two blocks of one message, and another mail with the agent's words, "
    'when the thread is drawn, '
    'then the words to you are one bubble between two runs, all else in them (S941).',
    () {
      final at = DateTime(2026, 12, 29, 1, 5);

      final entries = entriesOf([
        FromAgent(id: 'mail', at: at, text: 'S1 is ready.', terminal: 't12'),
        ToolCall(id: 'look', at: at, name: 'Bash', summary: 'git log -1'),
        AgentMessage(id: 'words', at: at, text: 'S1 lands.'),
        ToolCall(id: 'read', at: at, name: 'Bash', summary: 'ruddr note'),
        AgentMessage(
          id: 'warning',
          at: at,
          text: 'Two drafts still have the old wording.',
          messageId: 'msg-2',
          toYou: true,
        ),
        AgentMessage(
          id: 'question',
          at: at,
          text: 'Shall I fix them?',
          messageId: 'msg-2',
          toYou: true,
        ),
        FromAgent(id: 'mail-2', at: at, text: 'S2 is ready.', terminal: 't12'),
        AgentMessage(id: 'words-2', at: at, text: 'S2 lands.'),
      ], fromStart: true);

      expect(entries.map(shapeOf), [
        'run: mail look words read',
        'agent: warning question',
        'run: mail-2 words-2',
      ]);
    },
  );

  test(
    "Given your message, a call and the agent's lone `·`, then a member's mail, a call and the agent's answer to it, "
    'when the thread is drawn, '
    'then your message is the only bubble, and the rest one run, which the `·` neither ends nor is a line of (S966).',
    () {
      final at = DateTime(2026, 12, 29, 10);

      final entries = entriesOf([
        YourMessage(id: 'ask', at: at, text: 'Publish the plan.'),
        ToolCall(id: 'publish', at: at, name: 'Bash', summary: 'ruddr page'),
        QuietEnd(id: 'dot', at: at),
        FromAgent(id: 'mail', at: at, text: 'S1 is ready.', terminal: 't12'),
        ToolCall(id: 'look', at: at, name: 'Bash', summary: 'git log -1'),
        AgentMessage(id: 'words', at: at, text: 'S1 lands.'),
      ], fromStart: true);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'run: publish mail look words',
      ]);
    },
  );

  test(
    "Given your message, a call and the agent's answer, then a unit's step that Ruddr typed in, a call and the agent's words on it, "
    'when the thread is drawn, '
    'then your message and its answer are the only bubbles, and the words on the step are in its run (S966).',
    () {
      final at = DateTime(2026, 12, 29, 10);

      final entries = entriesOf([
        YourMessage(id: 'ask', at: at, text: 'Publish the plan.'),
        ToolCall(id: 'publish', at: at, name: 'Bash', summary: 'ruddr page'),
        AgentMessage(id: 'answer', at: at, text: 'The plan is up.'),
        QuietStart(id: 'step', at: at),
        ToolCall(id: 'look', at: at, name: 'Bash', summary: 'git log -1'),
        AgentMessage(id: 'words', at: at, text: 'S1 lands.'),
      ], fromStart: true);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'run: publish',
        'agent: answer',
        'run: look words',
      ]);
    },
  );

  test(
    "Given a chat whose first page leaves out the unit's step it began with, says the turn isn't yours, and holds the agent's words on it, then your message and its answer, "
    'when the thread is drawn, '
    'then the words on the step are a line of a run, and your message and its answer bubbles (S966).',
    () {
      final at = DateTime(2026, 12, 29, 10);

      final entries = entriesOf(
        [
          AgentMessage(id: 'words', at: at, text: 'S1 lands.'),
          YourMessage(id: 'ask', at: at, text: 'Publish the plan.'),
          AgentMessage(id: 'answer', at: at, text: 'The plan is up.'),
        ],
        fromStart: true,
        lead: const PageLead(yours: false, turnEnded: false),
      );

      expect(entries.map(shapeOf), [
        'run: words',
        'yours: ask',
        'agent: answer',
      ]);
    },
  );

  test(
    "Given a chat that begins with a member's mail, a call and the agent's words, then an ask you sent as its box came, a call and the agent's plan, "
    'when the thread is drawn, '
    'then the ask draws nothing, the call after it is a run of its own, and the plan a bubble (S900).',
    () {
      final at = DateTime(2026, 12, 28, 14, 10);

      final entries = entriesOf([
        FromAgent(id: 'mail', at: at, text: 'S1 is ready.', terminal: 't12'),
        ToolCall(id: 'look', at: at, name: 'Bash', summary: 'git log -1'),
        AgentMessage(id: 'words', at: at, text: 'S1 lands.'),
        YourAsk(id: 'ask', at: at),
        ToolCall(id: 'read', at: at, name: 'Bash', summary: 'cat README.md'),
        AgentMessage(id: 'plan', at: at, text: "Here's my plan."),
      ], fromStart: true);

      expect(entries.map(shapeOf), [
        'run: mail look words',
        'run: read',
        'agent: plan',
      ]);
    },
  );

  test(
    "Given a chat that begins with a member's mail and a call, then an ask you sent as its box came that went in as its agent worked, and the agent's plan, "
    'when the thread is drawn, '
    'then the plan is a bubble (S900).',
    () {
      final at = DateTime(2026, 12, 28, 14, 10);

      final entries = entriesOf([
        FromAgent(id: 'mail', at: at, text: 'S1 is ready.', terminal: 't12'),
        ToolCall(id: 'look', at: at, name: 'Bash', summary: 'git log -1'),
        YourAsk(id: 'ask', at: at),
        AgentMessage(id: 'plan', at: at, text: "Here's my plan."),
      ], fromStart: true);

      expect(entries.map(shapeOf), ['run: mail look', 'agent: plan']);
    },
  );

  test('Given a compaction between calls, '
      'when the thread is drawn, '
      'then it is a step of the one run they are (A797).', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final items = [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Compaction(id: 'compact', at: at, cause: CompactionCause.fullWindow),
      ToolCall(id: 'send', at: at, name: 'Bash', summary: 'cmdr agent send'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['run: ls compact send']);
  });

  test('Given two compactions among an agent\'s calls, '
      'when the thread is drawn, '
      'then the calls and both compactions are one run (A797).', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final items = [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Compaction(id: 'first', at: at, cause: CompactionCause.fullWindow),
      ToolCall(id: 'send', at: at, name: 'Bash', summary: 'cmdr agent send'),
      Compaction(id: 'second', at: at, cause: CompactionCause.fullWindow),
      ToolCall(
        id: 'status',
        at: at,
        name: 'Bash',
        summary: 'cmdr agent status',
      ),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['run: ls first send second status']);
  });

  test(
    'Given a compaction at rest between the agent\'s reply and your message, '
    'when the thread is drawn, '
    'then it is a run of its own between the two bubbles (A797).',
    () {
      final at = DateTime(2026, 11, 6, 14, 10);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        Compaction(id: 'compact', at: at, cause: CompactionCause.idle),
        YourMessage(id: 'next', at: at, text: 'And A25?'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'agent: reply',
        'run: compact',
        'yours: next',
      ]);
    },
  );

  test(
    'Given a chat that moved to another agent as the first one compacted, '
    'and its compaction, over after the move, and a call, '
    'when the thread is drawn, '
    'then the move stands alone, and the compaction is a step of the run after it (A797).',
    () {
      final at = DateTime(2026, 11, 6, 14, 10);

      final items = [
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
        AgentSwitch(
          id: 'move',
          at: at,
          from: AgentKind.claude,
          to: AgentKind.codex,
        ),
        Compaction(id: 'compact', at: at, cause: CompactionCause.you),
        ToolCall(id: 'send', at: at, name: 'shell', summary: 'cmdr agent send'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'run: ls',
        'agent switch: move',
        'run: compact send',
      ]);
    },
  );

  test(
    'Given a compaction at rest that resumes the agent, and after it Ruddr\'s resume and a call, '
    'when the thread is drawn, '
    'then the three are one run (A797).',
    () {
      final at = DateTime(2026, 11, 6, 14, 10);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        Compaction(id: 'compact', at: at, cause: CompactionCause.resume),
        Notice(
          id: 'resume',
          at: at,
          text: 'Continue where you stopped.',
          resume: true,
        ),
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['agent: reply', 'run: compact resume ls']);
    },
  );

  test(
    'Given a call cut short, and after it a compaction that resumes the agent, Ruddr\'s resume and a call, '
    'when the thread is drawn, '
    'then the resume starts a run of its own after the cut one (A165).',
    () {
      final at = DateTime(2026, 11, 6, 14, 10);

      final items = [
        ToolCall(id: 'cut', at: at, name: 'Bash', summary: 'cmdr agent start'),
        Compaction(id: 'compact', at: at, cause: CompactionCause.resume),
        Notice(
          id: 'resume',
          at: at,
          text: 'Continue where you stopped.',
          resume: true,
        ),
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['run: cut compact', 'run: resume ls']);
    },
  );

  test('Given a run of a rest of six lines, two compactions and two calls, '
      'when its steps are counted, '
      'then they are ten (A797).', () {
    final at = DateTime(2026, 11, 6, 14, 10);
    final run = Run([
      RunRest(id: 'rest:first', at: at, count: 6, firstId: 'first'),
      Compaction(id: 'compact', at: at, cause: CompactionCause.fullWindow),
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Compaction(id: 'again', at: at, cause: CompactionCause.fullWindow),
      ToolCall(id: 'send', at: at, name: 'Bash', summary: 'cmdr agent send'),
    ]);

    final steps = run.count;

    expect(steps, 10);
  });

  test(
    "Given a lost connection's line where its agent's turn stopped, between two calls, "
    'when the thread is drawn, '
    'then it is a line of its own between two runs.',
    () {
      final at = DateTime(2026, 11, 6, 3, 31);

      final items = [
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'ruddr agent ls'),
        LostConnection(
          id: 'lost:1',
          at: at,
          cause: InterruptionCause.connection,
          since: at,
          tries: 3,
        ),
        ToolCall(id: 'send', at: at, name: 'Bash', summary: 'ruddr agent send'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'run: ls',
        'lost connection: lost:1',
        'run: send',
      ]);
    },
  );

  test("Given its agent's pause between calls, "
      'when the thread is drawn, '
      'then it is a line of its own between two runs.', () {
    final at = DateTime(2026, 11, 6, 15, 10);

    final items = [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Pause(id: 'paused-1', at: at),
      ToolCall(id: 'send', at: at, name: 'Bash', summary: 'cmdr agent send'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['run: ls', 'pause: paused-1', 'run: send']);
  });

  test(
    'Given your message the server keeps for a paused agent, and a line after it, '
    'when the thread is drawn, '
    'then the message waits at the end, after the line.',
    () {
      final at = DateTime(2026, 11, 6, 15, 11);

      final items = [
        YourMessage(
          id: 'held:1',
          at: at,
          text: 'Ask @reviewer for a second pass.',
          queued: true,
          held: true,
          heldFor: const ChatId(23),
        ),
        Pause(id: 'paused-1', at: at),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['pause: paused-1', 'yours: held:1']);
    },
  );

  test('Given your message the server keeps until an agent is up, '
      'when its bubble is drawn, '
      'then it holds that message as the one kept.', () {
    final held = YourMessage(
      id: 'held:1',
      at: DateTime(2026, 11, 6, 15, 11),
      text: 'Ask @reviewer for a second pass.',
      queued: true,
      held: true,
    );

    final bubble = entriesOf([held]).single as Bubble;

    expect(bubble.held, held);
  });

  test("Given your message queued in Claude's own queue, "
      'when its bubble is drawn, '
      'then it holds no message the server keeps.', () {
    final queued = YourMessage(
      id: 'live:q:1',
      at: DateTime(2026, 11, 6, 15, 11),
      text: 'And the same in dark theme.',
      queued: true,
    );

    final bubble = entriesOf([queued]).single as Bubble;

    expect(bubble.held, isNull);
  });

  test('Given an Allow? between calls, '
      'when the thread is drawn, '
      'then it is a piece of its own between two runs.', () {
    final at = DateTime(2026, 11, 6, 14, 30);

    final items = [
      ToolCall(id: 'test', at: at, name: 'Bash', summary: 'dart test'),
      Asked(
        Approval(
          id: 'push',
          summary: 'git push origin fix/sync-retry',
          requestedAt: at,
        ),
      ),
      ToolCall(id: 'log', at: at, name: 'Bash', summary: 'git log'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), [
      'run: test',
      'attention: ask:push',
      'run: log',
    ]);
  });

  test(
    "Given your message, then a run's rest of six lines after which the turn isn't yours, a call and the agent's words, "
    'when the thread is drawn, '
    "then the words are a line of the rest's run, not a bubble.",
    () {
      final at = DateTime(2026, 11, 27, 22, 30);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Review the parser.'),
        RunRest(
          id: 'rest:mail',
          at: at,
          count: 6,
          firstId: 'mail',
          wholeAt: '11',
          lead: const PageLead(yours: false, turnEnded: false),
        ),
        ToolCall(id: 'check', at: at, name: 'Bash', summary: 'make test'),
        AgentMessage(id: 'said', at: at, text: 'Reviewed: two findings.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['yours: ask', 'run: rest:mail check said']);
    },
  );

  test("Given your message, then a run's rest of six lines, and four calls, "
      'when the thread is drawn, '
      'then their run counts ten lines.', () {
    final at = DateTime(2026, 11, 27, 22, 30);

    final items = [
      YourMessage(id: 'ask', at: at, text: 'Review the parser.'),
      RunRest(id: 'rest:c1', at: at, count: 6, firstId: 'c1', wholeAt: '11'),
      for (var n = 7; n <= 10; n++)
        ToolCall(id: 'c$n', at: at, name: 'Bash', summary: 'make test'),
    ];

    final run = entriesOf(items).whereType<Run>().single;

    expect(run.count, 10);
  });

  test('Given a call, a message from another agent and another call, '
      'when the thread is drawn, '
      'then the message is a line of their run.', () {
    final at = DateTime(2026, 11, 6, 14, 12);

    final items = [
      ToolCall(
        id: 'send',
        at: at,
        name: 'Bash',
        summary: 'cmdr agent send prototyper',
      ),
      FromAgent(
        id: 'report',
        at: at,
        text: 'A and B, captured at both widths in light and dark.',
        terminal: 't11',
        name: 'prototyper',
      ),
      ToolCall(
        id: 'start',
        at: at,
        name: 'Bash',
        summary: 'cmdr agent start reviewer',
      ),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['run: send report start']);
  });

  test(
    'Given your message, then Codex\'s progress note, its call, a second note, a second call and its reply, '
    'when the thread is drawn, '
    'then the notes and calls are one run between your bubble and its reply\'s.',
    () {
      final at = DateTime(2026, 11, 25, 14, 45);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Count the files.'),
        AgentMessage(
          id: 'note-1',
          at: at,
          text: 'I’ll call the probe server’s echo tool.',
          progress: true,
        ),
        ToolCall(id: 'echo', at: at, name: 'probe · echo', summary: 'hello'),
        AgentMessage(
          id: 'note-2',
          at: at,
          text: 'I’ll run `ls` in the workspace folder.',
          progress: true,
        ),
        ToolCall(id: 'ls', at: at, name: 'command', summary: 'ls'),
        AgentMessage(
          id: 'reply',
          at: at,
          text: 'The folder holds **1 file**.',
          messageId: 'reply',
        ),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'run: note-1 echo note-2 ls',
        'agent: reply',
      ]);
    },
  );

  test(
    'Given your message, Codex\'s progress note, another agent\'s mail it took then, and its reply, '
    'when the thread is drawn, '
    'then its reply is still a bubble: the note never ended your turn.',
    () {
      final at = DateTime(2026, 11, 25, 14, 45);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Count the files.'),
        AgentMessage(
          id: 'note',
          at: at,
          text: 'I’ll run `ls` in the workspace folder.',
          progress: true,
        ),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Also count the folders.',
          terminal: 't11',
          name: 'reviewer',
        ),
        AgentMessage(
          id: 'reply',
          at: at,
          text: 'One file, no folders.',
          messageId: 'reply',
        ),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'run: note mail',
        'agent: reply',
      ]);
    },
  );

  test('Given your message and a message from another agent after it, '
      'when the thread is drawn, '
      'then yours is a bubble and the other agent\'s a run of its own.', () {
    final at = DateTime(2026, 11, 6, 14, 12);

    final items = [
      YourMessage(id: 'ask', at: at, text: 'Next: the empty state for Search.'),
      FromAgent(
        id: 'report',
        at: at,
        text: 'B: recent searches sit under the thumb.',
        terminal: 't12',
        name: 'reviewer',
      ),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['yours: ask', 'run: report']);
  });

  test('Given a run, '
      'when a line joins it, '
      'then the run keeps its id.', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final first = ToolCall(id: 'ls', at: at, name: 'Bash');
    final before = entriesOf([first]).single;

    final after = entriesOf([
      first,
      ToolCall(id: 'send', at: at, name: 'Bash'),
    ]).single;

    expect(after.id, before.id);
  });

  test('Given the agent\'s bubble, '
      'when another block of its message joins it, '
      'then the bubble keeps its id.', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final first = AgentMessage(id: 'a', at: at, messageId: 'm', text: 'One.');
    final before = entriesOf([first]).single;

    final after = entriesOf([
      first,
      AgentMessage(id: 'b', at: at, messageId: 'm', text: 'Two.'),
    ]).single;

    expect(after.id, before.id);
  });

  test(
    'Given the agent\'s reply to you, and after it a member\'s mail, the agent\'s words and a call, '
    'when the thread is drawn, '
    'then the mail, the words and the call are one run after the reply.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Land S24 first, then S25.'),
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
          name: 'app-reviewer',
        ),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
        ToolCall(id: 'send', at: at, name: 'Bash', summary: 'ruddr agent send'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'agent: reply',
        'run: mail words send',
      ]);
    },
  );

  test(
    'Given the agent\'s reply to you, and after it a member\'s mail and two blocks of one message of the agent\'s, '
    'when the thread is drawn, '
    'then each block is a line of the mail\'s run.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, messageId: 'm', text: 'A24 is in.'),
        AgentMessage(id: 'b', at: at, messageId: 'm', text: 'S24 is next.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['agent: reply', 'run: mail a b']);
    },
  );

  test(
    'Given the agent\'s reply to you, and after it a finished job\'s notice and the agent\'s words, '
    'when the thread is drawn, '
    'then the notice and the words are one run after the reply.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'The tests run.'),
        Notice(
          id: 'job',
          at: at,
          text: 'Background command "flutter test" completed (exit code 0)',
        ),
        AgentMessage(id: 'words', at: at, text: 'They pass.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['agent: reply', 'run: job words']);
    },
  );

  test(
    "Given your message, Second's week running out before any answer, the chat back on Main, Ruddr's resume and the agent's reply ending its turn, "
    'when the thread is drawn, '
    "then the resume is a run of its own and the reply the agent's bubble, in your turn.",
    () {
      final at = DateTime(2026, 12, 1, 9, 23);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Is the parser merged?'),
        SubscriptionChange(
          id: 'limit',
          at: at,
          ranOut: true,
          subscription: 'Second',
          window: UsageWindowKind.week,
        ),
        SubscriptionChange(
          id: 'main',
          at: at,
          ranOut: false,
          subscription: 'Main',
        ),
        Notice(
          id: 'resume',
          at: at,
          text: 'Continue where you stopped.',
          resume: true,
        ),
        AgentMessage(id: 'reply', at: at, text: 'Yes, at 2ab2ed0.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'switch: limit',
        'switch: main',
        'run: resume',
        'agent: reply',
      ]);
    },
  );

  test(
    "Given the agent's reply to you, then a member's mail, a call cut short by Second's 5 hours, the chat back on Main, Ruddr's resume and the agent's words ending its turn, "
    'when the thread is drawn, '
    "then the words are a line of the resume's run, in the mail's turn.",
    () {
      final at = DateTime(2026, 12, 1, 9, 23);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Land S24 first, then S25.'),
        AgentMessage(id: 'answer', at: at, text: 'Will do.'),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
          name: 'app-reviewer',
        ),
        ToolCall(id: 'cut', at: at, name: 'Bash', summary: 'ruddr unit land'),
        SubscriptionChange(
          id: 'limit',
          at: at,
          ranOut: true,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
        ),
        SubscriptionChange(
          id: 'main',
          at: at,
          ranOut: false,
          subscription: 'Main',
        ),
        Notice(
          id: 'resume',
          at: at,
          text: 'Continue where you stopped.',
          resume: true,
        ),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'agent: answer',
        'run: mail cut',
        'switch: limit',
        'switch: main',
        'run: resume words',
      ]);
    },
  );

  test(
    'Given the agent\'s reply to you, and after it a line only the live tail brings, as the server\'s that a second agent was stopped, and the agent\'s words, '
    'when the thread is drawn, '
    'then the words are a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        Notice(
          id: 'live:second:1',
          at: at,
          text: LiveLines.secondStopped,
          live: true,
        ),
        AgentMessage(id: 'words', at: at, text: 'Still at it, as you asked.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'agent: reply',
        'run: live:second:1',
        'agent: words',
      ]);
    },
  );

  test(
    'Given your message, the agent\'s words and a call, a member\'s mail the agent read before its next call, and its reply, '
    'when the thread is drawn, '
    'then the reply is a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Land S24 first, then S25.'),
        AgentMessage(
          id: 'checking',
          at: at,
          messageId: 'm',
          text: 'Checking the reviews.',
        ),
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'ruddr agent ls'),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        ToolCall(id: 'send', at: at, name: 'Bash', summary: 'ruddr agent send'),
        AgentMessage(id: 'reply', at: at, text: 'S24 is in its last review.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'agent: checking',
        'run: ls mail send',
        'agent: reply',
      ]);
    },
  );

  test(
    'Given your message, the agent\'s words and its message to a member, the member\'s answer, and the agent\'s reply, '
    'when the thread is drawn, '
    'then the reply is a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Ask the reviewer about S24.'),
        AgentMessage(
          id: 'asking',
          at: at,
          messageId: 'm',
          text: 'Asking the reviewer.',
        ),
        TeamCall(
          id: 'send',
          at: at,
          kind: TeamCallKind.sent,
          text: 'Where does S24 stand?',
          toName: 'server-reviewer',
        ),
        FromAgent(
          id: 'answer',
          at: at,
          text: 'S24: round 3, one finding left.',
          terminal: 't6',
        ),
        AgentMessage(id: 'reply', at: at, text: 'One finding is left.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'agent: asking',
        'run: send answer',
        'agent: reply',
      ]);
    },
  );

  test(
    'Given the agent\'s reply, your message, a member\'s mail right after it, and the agent\'s words, '
    'when the thread is drawn, '
    'then the words are a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        YourMessage(id: 'ask', at: at, text: 'And A25?'),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'words', at: at, text: 'A25 waits for the reset.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'agent: reply',
        'yours: ask',
        'run: mail',
        'agent: words',
      ]);
    },
  );

  test(
    'Given a turn a member\'s mail started, in which the agent took your message as it worked and wrote words after it, '
    'when the thread is drawn, '
    'then the words after your message are a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'own', at: at, text: 'A24 lands with S24.'),
        ToolCall(id: 'send', at: at, name: 'Bash', summary: 'ruddr agent send'),
        YourMessage(id: 'ask', at: at, text: 'And A25?'),
        AgentMessage(id: 'answer', at: at, text: 'A25 waits for the reset.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'agent: reply',
        'run: mail own send',
        'yours: ask',
        'agent: answer',
      ]);
    },
  );

  test(
    'Given a turn a member\'s mail started, and your message queued in it before the agent\'s words, '
    'when the thread is drawn, '
    'then the words are a line of the mail\'s run.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        YourMessage(id: 'later', at: at, text: 'And A25?', queued: true),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'agent: reply',
        'run: mail words',
        'yours: later',
      ]);
    },
  );

  test(
    'Given the agent\'s reply, and after it an idle compaction, a member\'s mail and the agent\'s words, '
    'when the thread is drawn, '
    'then the compaction, the mail and the words are one run (A797).',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        Compaction(id: 'compact', at: at, cause: CompactionCause.idle),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['agent: reply', 'run: compact mail words']);
    },
  );

  test(
    'Given a call, and after it a compaction as the context filled, a member\'s mail and the agent\'s words, '
    'when the thread is drawn, '
    'then the words are a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Land S24 first, then S25.'),
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'ruddr agent ls'),
        Compaction(id: 'compact', at: at, cause: CompactionCause.fullWindow),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'words', at: at, text: 'S24 is in its last review.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'run: ls compact mail',
        'agent: words',
      ]);
    },
  );

  test(
    'Given the agent\'s reply, and after it its pause and resume, a member\'s mail and the agent\'s words, '
    'when the thread is drawn, '
    'then the words are a line of the mail\'s run.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'reply', at: at, text: 'Will do.'),
        Pause(id: 'paused', at: at),
        Pause(id: 'resumed', at: at, resumed: true),
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), [
        'agent: reply',
        'pause: paused',
        'pause: resumed',
        'run: mail words',
      ]);
    },
  );

  test(
    'Given a member\'s mail first among the items read, the chat\'s start on a page not read yet, and the agent\'s words, '
    'when the thread is drawn, '
    'then the words are a bubble.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(items);

      expect(entries.map(shapeOf), ['run: mail', 'agent: words']);
    },
  );

  test('Given a member\'s mail that opens the chat, and the agent\'s words, '
      'when the thread is drawn from the chat\'s start, '
      'then the words are a line of the mail\'s run.', () {
    final at = DateTime(2026, 11, 6, 14, 40);

    final items = [
      FromAgent(
        id: 'mail',
        at: at,
        text: 'approved: A24 at 2ab2ed0300c8',
        terminal: 't5',
      ),
      AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
    ];

    final entries = entriesOf(items, fromStart: true);

    expect(entries.map(shapeOf), ['run: mail words']);
  });

  test(
    'Given a member\'s mail that starts a turn, the agent\'s words, the line for your note on P8 and the agent\'s words after it, '
    'when the thread is drawn from the chat\'s start, '
    'then your note\'s line and the words after it are lines of the mail\'s run, as your note starts a turn you didn\'t start.',
    () {
      final at = DateTime(2026, 11, 6, 14, 36);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Both presets are captured.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'Two places for the window.'),
        noteLineOn(at),
        AgentMessage(id: 'b', at: at, text: 'Expand covers it.'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), ['run: mail a decision:8:n1 b']);
    },
  );

  test(
    'Given a member\'s mail that starts a turn, the agent\'s words, the line for your answer on P8 and the agent\'s words after it, '
    'when the thread is drawn from the chat\'s start, '
    'then your answer\'s line and the words after it are lines of the mail\'s run, as your answer starts a turn you didn\'t start.',
    () {
      final at = DateTime(2026, 11, 6, 14, 43);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Both presets are captured.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'Two places for the window.'),
        answerLineOn(at),
        AgentMessage(id: 'b', at: at, text: 'Settled P8 on A.'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), ['run: mail a decision:8:n3 b']);
    },
  );

  test(
    'Given your message, the agent\'s call that waits for notes, the line for your note on P8 it waited for and the agent\'s words after it, '
    'when the thread is drawn from the chat\'s start, '
    'then your note\'s line joins the call\'s run and the words are the agent\'s bubble, as the turn stays yours.',
    () {
      final at = DateTime(2026, 11, 6, 14, 36);

      final items = [
        YourMessage(id: 'ask', at: at, text: 'Wait for my notes on P8.'),
        ToolCall(
          id: 'watch',
          at: at,
          name: 'Bash',
          summary: 'ruddr decision watch shell/p8',
        ),
        noteLineOn(at),
        AgentMessage(id: 'b', at: at, text: 'Expand covers it.'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), [
        'yours: ask',
        'run: watch decision:8:n1',
        'agent: b',
      ]);
    },
  );

  test(
    'Given a member\'s mail that starts a turn and the agent\'s words, the line for your note on P8, the agent\'s reply in its thread and its words, a second member\'s mail and the agent\'s words, and after them your message and the agent\'s reply, '
    'when the thread is drawn from the chat\'s start, '
    'then everything before your message is one run, and your message and the reply to it are bubbles.',
    () {
      final at = DateTime(2026, 11, 6, 14, 36);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Both presets are captured.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'Two places for the window.'),
        noteLineOn(at),
        ToolCall(
          id: 'reply',
          at: at,
          name: 'Bash',
          summary: 'ruddr note reply shell/p8 n1',
        ),
        AgentMessage(id: 'b', at: at, text: 'I replied in P8\'s thread.'),
        FromAgent(id: 'mail-2', at: at, text: 'Expand is in.', terminal: 't6'),
        AgentMessage(id: 'c', at: at, text: 'Expand is in.'),
        YourMessage(id: 'next', at: at, text: 'Then A21.'),
        AgentMessage(id: 'd', at: at, text: 'A21 goes next.'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), [
        'run: mail a decision:8:n1 reply b mail-2 c',
        'yours: next',
        'agent: d',
      ]);
    },
  );

  test(
    'Given a member\'s mail that starts a turn, the agent\'s words, the line for P8\'s patch and the agent\'s words after it, '
    'when the thread is drawn from the chat\'s start, '
    'then the patch\'s line and the words after it are lines of the turn\'s run.',
    () {
      final at = DateTime(2026, 11, 6, 14, 38);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Both presets are captured.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'Two places for the window.'),
        patchLineOn(at),
        AgentMessage(id: 'b', at: at, text: 'A drops Pop out.'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), ['run: mail a decision:8:v2 b']);
    },
  );

  test(
    'Given a member\'s mail that starts a turn, a call, P8\'s card and another call, '
    'when the thread is drawn from the chat\'s start, '
    'then the card stands alone between two runs.',
    () {
      final at = DateTime(2026, 11, 6, 14, 31);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Both presets are captured.',
          terminal: 't5',
        ),
        ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'ls captures'),
        DecisionCard(id: 'decision:8', at: at, decision: const DecisionId(8)),
        ToolCall(id: 'send', at: at, name: 'Bash', summary: 'ruddr agent send'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), [
        'run: mail ls',
        'card: decision:8',
        'run: send',
      ]);
    },
  );

  test(
    'Given a member\'s mail that starts a turn, the agent\'s words, and then what the agent opens: P8\'s card, a check\'s card, its page\'s card and a thread\'s line, '
    'when the thread is drawn from the chat\'s start, '
    'then each of them stands on its own after the turn\'s run, none folding into it.',
    () {
      final at = DateTime(2026, 11, 6, 14, 31);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Both presets are captured.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'Two places for the window.'),
        DecisionCard(id: 'decision:8', at: at, decision: const DecisionId(8)),
        DecisionCard(id: 'decision:31', at: at, decision: const DecisionId(31)),
        PageCard(id: 'page-card:1', at: at, page: const PageId(1)),
        ThreadLine(id: 'thread:4', at: at, thread: const ChatThreadId(4)),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), [
        'run: mail a',
        'card: decision:8',
        'card: decision:31',
        'page card: page-card:1',
        'thread line: thread:4',
      ]);
    },
  );

  test(
    'Given a member\'s mail that starts a turn and the agent\'s words, and then, typed in at one moment, the line for your answer on P8 and P9\'s card the agent opened, '
    'when the thread is drawn from the chat\'s start, '
    'then your answer is a line of the turn\'s run, and P9\'s card stands on its own after it.',
    () {
      final at = DateTime(2026, 11, 6, 14, 43);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'Both presets are captured.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'Two places for the window.'),
        answerLineOn(at),
        DecisionCard(id: 'decision:9', at: at, decision: const DecisionId(9)),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), [
        'run: mail a decision:8:n3',
        'card: decision:9',
      ]);
    },
  );

  test(
    'Given a member\'s mail that starts a turn, the agent\'s words, the line for your note on its page and the agent\'s words after it, '
    'when the thread is drawn from the chat\'s start, '
    'then your note\'s line and the words after it are lines of the mail\'s run, as your note starts a turn you didn\'t start.',
    () {
      final at = DateTime(2026, 11, 6, 14, 2);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'The rules are drawn.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'The page is open.'),
        pageNoteLineOn(at),
        AgentMessage(id: 'b', at: at, text: 'An overlay keeps the App tab.'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), ['run: mail a page:1:n1:0 b']);
    },
  );

  test(
    'Given a member\'s mail that starts a turn and the agent\'s words, then the card of the issue you started there, your ask as its box came, and the agent\'s plan, '
    'when the thread is drawn from the chat\'s start, '
    'then the card stands on its own after the run, and the plan is a bubble under it (A688).',
    () {
      final at = DateTime(2026, 11, 6, 14, 2);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'The rules are drawn.',
          terminal: 't5',
        ),
        AgentMessage(id: 'a', at: at, text: 'Both are in.'),
        IssueCard(
          id: 'issue:21',
          at: at,
          project: const ProjectId(4),
          repository: 'harbor-dev/harbor',
          number: 6021,
          title: 'The CLI forgets --berth on restart',
        ),
        YourAsk(id: 'ask', at: at),
        AgentMessage(id: 'plan', at: at, text: 'Here is my plan.'),
      ];

      final entries = entriesOf(items, fromStart: true);

      expect(entries.map(shapeOf), [
        'run: mail a',
        'issue card: issue:21',
        'agent: plan',
      ]);
    },
  );

  test('Given the agent\'s words and its page\'s card after them, '
      'when the thread is drawn, '
      'then the card is drawn on its own, after the words\' bubble.', () {
    final at = DateTime(2026, 11, 6, 13, 58);

    final items = [
      AgentMessage(id: 'a', at: at, text: 'The page is open.'),
      PageCard(id: 'page-card:1', at: at, page: const PageId(1)),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), ['agent: a', 'page card: page-card:1']);
  });

  test(
    'Given a page that begins with a member\'s mail and the agent\'s words, its lead saying the agent\'s words came last before it, in a turn of yours, '
    'when the thread is drawn, '
    'then the mail and the words are one run, as the mail starts a turn you didn\'t start.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(
        items,
        lead: const PageLead(yours: true, turnEnded: true),
      );

      expect(entries.map(shapeOf), ['run: mail words']);
    },
  );

  test(
    'Given a page that begins with a member\'s mail and the agent\'s words, its lead saying a call came last before it, in a turn of yours, '
    'when the thread is drawn, '
    'then the words are a bubble after the mail\'s line, as the agent read the mail within your turn.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        FromAgent(
          id: 'mail',
          at: at,
          text: 'approved: A24 at 2ab2ed0300c8',
          terminal: 't5',
        ),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(
        items,
        lead: const PageLead(yours: true, turnEnded: false),
      );

      expect(entries.map(shapeOf), ['run: mail', 'agent: words']);
    },
  );

  test(
    'Given the agent\'s words on a page that doesn\'t say where its turns stand, then its call and words from a page whose lead says they are in a turn you didn\'t start, '
    'when the thread is drawn, '
    'then the words before that page are a bubble, and that page\'s call and words one run.',
    () {
      final at = DateTime(2026, 11, 6, 14, 40);

      final items = [
        AgentMessage(id: 'planned', at: at, text: 'A24 goes after S24.'),
        ToolCall(id: 'land', at: at, name: 'Bash', summary: 'git log -1'),
        AgentMessage(id: 'words', at: at, text: 'A24 lands with S24.'),
      ];

      final entries = entriesOf(
        items,
        lead: const PageLead(yours: false, turnEnded: false),
        untold: const {'planned'},
      );

      expect(entries.map(shapeOf), ['agent: planned', 'run: land words']);
    },
  );

  test(
    "Given Claude's message to its reviewer, which the window holds cut to its first line, "
    "when the agents' CLI's answer to it comes, "
    'then the message keeps where its whole text is.',
    () {
      final cut = TeamCall(
        id: 'send',
        at: DateTime(2026, 11, 6, 14, 13),
        kind: TeamCallKind.sent,
        text: 'Compare A and B for one-handed use.',
        callId: 'call-send',
        toName: 'reviewer',
        wholeAt: 'search-send-whole',
      );

      final told = answeredBy(cut, {
        'call-send': (
          refusal: 'not sent: reviewer is blocked',
          path: null,
          ran: null,
        ),
      });

      expect(told.wholeAt, 'search-send-whole');
    },
  );

  test(
    "Given the agent's command still running, which the window holds cut to its first line, "
    'when its result comes, '
    'then the command keeps where its whole text is.',
    () {
      final cut = ToolCall(
        id: 'run',
        at: DateTime(2026, 11, 6, 14, 13),
        name: 'Bash',
        summary: 'dart test',
        callId: 'call-run',
        running: true,
        wholeAt: 'search-run-whole',
      );

      final ended = answeredBy(cut, {
        'call-run': (refusal: null, path: null, ran: null),
      });

      expect(ended.wholeAt, 'search-run-whole');
    },
  );
}

/// The line for your note n1 on page 1's Try it rule, at [at].
PageLine pageNoteLineOn(DateTime at) => PageLine(
  id: 'page:1:n1:0',
  at: at,
  page: const PageId(1),
  entry: PageEntry(
    kind: PageEntryKind.note,
    at: at,
    note: 'n1',
    words: 'Too hard for real projects?',
    version: 1,
    path: '#rules > li:nth-child(3)',
    text: 'Try it opens that option in the App tab.',
    address: '#d-card',
  ),
);

/// The line for your note on P8's A, n1, at [at].
DecisionLine noteLineOn(DateTime at) => DecisionLine(
  id: 'decision:8:n1',
  at: at,
  decision: const DecisionId(8),
  entry: DecisionEntry(
    id: 'n1',
    kind: DecisionEntryKind.note,
    at: at,
    pin: 'A',
    version: 1,
    text: 'Pop-out or the expand button that we have already added',
  ),
);

/// The line for your answer of A on P8, n3, at [at].
DecisionLine answerLineOn(DateTime at) => DecisionLine(
  id: 'decision:8:n3',
  at: at,
  decision: const DecisionId(8),
  entry: DecisionEntry(
    id: 'n3',
    kind: DecisionEntryKind.answer,
    at: at,
    version: 2,
    options: const ['A'],
  ),
);

/// The line for P8's patch of A, v2, at [at].
DecisionLine patchLineOn(DateTime at) => DecisionLine(
  id: 'decision:8:v2',
  at: at,
  decision: const DecisionId(8),
  entry: DecisionEntry(
    kind: DecisionEntryKind.patch,
    at: at,
    version: 2,
    block: 'A',
  ),
);
