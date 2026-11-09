import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

/// What [entry] draws, by the ids of its items: a bubble, yours or the
/// agent's, a run of information lines, a compaction or pause line, an
/// Allow? or a stop, or what the agent does now, and whether it thinks.
String shapeOf(ThreadEntry entry) => switch (entry) {
  Bubble(yours: true, :final blocks) => 'yours: ${idsOf(blocks)}',
  Bubble(:final blocks) => 'agent: ${idsOf(blocks)}',
  Run(:final lines) => 'run: ${idsOf(lines)}',
  CompactionLine(:final item) => 'compaction: ${item.id}',
  PauseLine(:final item) => 'pause: ${item.id}',
  Attention(:final item) => 'attention: ${item.id}',
  NowLine(thinking: true) => 'now: thinking',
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

    expect(entries.map(shapeOf), ['yours: ask', 'run: ls', 'now: thinking']);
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
      'now: thinking',
      'yours: later',
      'yours: held',
    ]);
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

  test('Given a compaction between calls, '
      'when the thread is drawn, '
      'then it is a line of its own between two runs.', () {
    final at = DateTime(2026, 11, 6, 14, 10);

    final items = [
      ToolCall(id: 'ls', at: at, name: 'Bash', summary: 'cmdr agent ls'),
      Compaction(id: 'compact', at: at, cause: CompactionCause.fullWindow),
      ToolCall(id: 'send', at: at, name: 'Bash', summary: 'cmdr agent send'),
    ];

    final entries = entriesOf(items);

    expect(entries.map(shapeOf), [
      'run: ls',
      'compaction: compact',
      'run: send',
    ]);
  });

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
}
