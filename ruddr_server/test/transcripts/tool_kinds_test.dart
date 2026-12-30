import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// A call as its line carries it: its name, its tool as its agent called
/// it, its words and its kind.
typedef Call = ({String? name, String? called, String? words, ToolKind? kind});

/// Each call carries its kind (S424; tool-icons/p1 A, design page 76;
/// other-agents.md, *A call's kind*), as its agent's adapter reads it from
/// its kit: the icon its line leads with, read from its tool as its agent
/// called it, which rides with it for the icon's tip, its name and words
/// kept; a tool its agent's cell doesn't name is Other, by its name.
void main() {
  /// Each call [entries] draw, each line's in order.
  List<Call> callsOf(Iterable<TranscriptEntry> entries) => [
    for (final entry in entries)
      if (entry case ItemEntry(:final item, :final after))
        for (final each in [item, ...after])
          if (each.kind == ChatItemKind.toolCall)
            (
              name: each.toolName,
              called: each.toolAsCalled,
              words: each.toolSummary,
              kind: each.toolKind,
            ),
  ];

  /// [calls] by their names, their tools as called and their kinds.
  List<(String?, String?, ToolKind?)> kindsOf(List<Call> calls) => [
    for (final call in calls) (call.name, call.called, call.kind),
  ];

  group(
    'Given Claude\'s recorded session that stopped a background task (task_stop.jsonl), whose calls are a Bash, a Read, a ToolSearch and a TaskStop,',
    () {
      group('when its lines are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(
            entriesOf(const ClaudeAdapter(), 'claude/task_stop.jsonl'),
          );
        });

        test(
          'then its Bash is run and its Read is read, '
          'and its ToolSearch and TaskStop, which Claude\'s cell doesn\'t name, are other, by their names (tool-icons/p1 A).',
          () {
            expect(kindsOf(calls), [
              ('Bash', 'Bash', ToolKind.run),
              ('Read', 'Read', ToolKind.read),
              ('ToolSearch', 'ToolSearch', ToolKind.other),
              ('TaskStop', 'TaskStop', ToolKind.other),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given Claude\'s recorded probe session (kinds.jsonl, S424) on Claude Code 2.1.341, which sought its Grep and Glob tools, found none, read its folder and took up the probe-lemon skill,',
    () {
      group('when its lines are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(
            entriesOf(const ClaudeAdapter(), 'claude/kinds.jsonl'),
          );
        });

        test(
          'then its ToolSearch is other and its Read is read, '
          'and its Skill is a skill, its words the skill it took up (tool-icons/p1 A).',
          () {
            expect(
              [for (final call in calls) (call.name, call.words, call.kind)],
              [
                ('ToolSearch', 'select:Grep,Glob', ToolKind.other),
                ('Read', '/tmp/hc.AGJMQH/work', ToolKind.read),
                ('Skill', 'probe-lemon', ToolKind.skill),
              ],
            );
          },
        );
      });
    },
  );

  group('Given single Claude lines of calls no recording holds,', () {
    /// The item Claude's adapter makes of an assistant line holding
    /// [block], its one call (mechanics only).
    ChatItem callIn(Map<String, Object?> block) =>
        (const ClaudeAdapter().parse(
                  jsonEncode({
                    'type': 'assistant',
                    'uuid': 'u-1',
                    'timestamp': '2026-12-10T08:00:00.000Z',
                    'message': {
                      'id': 'm-1',
                      'content': [block],
                    },
                  }),
                )
                as ItemEntry)
            .item;

    test(
      'when a Grep call is read, '
      'then it is a search, by its name and its pattern (tool-icons/p1 A).',
      () {
        final item = callIn({
          'type': 'tool_use',
          'id': 'toolu_1',
          'name': 'Grep',
          'input': {'pattern': 'kiwi', 'path': '/tmp/work'},
        });

        expect(
          (item.toolName, item.toolSummary, item.toolKind),
          ('Grep', 'kiwi', ToolKind.search),
        );
      },
    );

    test(
      'when a Glob call is read, '
      'then it is a search, by its name and its pattern (tool-icons/p1 A).',
      () {
        final item = callIn({
          'type': 'tool_use',
          'id': 'toolu_2',
          'name': 'Glob',
          'input': {'pattern': '**/plum.txt'},
        });

        expect(
          (item.toolName, item.toolSummary, item.toolKind),
          ('Glob', '**/plum.txt', ToolKind.search),
        );
      },
    );

    test(
      'when a call of its API\'s own web search (server_tool_use) is read, '
      'then it is web, by its name and its query (tool-icons/p1 A).',
      () {
        final item = callIn({
          'type': 'server_tool_use',
          'id': 'srvtoolu_1',
          'name': 'web_search',
          'input': {'query': 'kiwi season'},
        });

        expect(
          (item.toolName, item.toolSummary, item.toolKind),
          ('web_search', 'kiwi season', ToolKind.web),
        );
      },
    );
  });

  group(
    'Given Codex\'s recorded first turn (turn.jsonl), whose one exec script ran ls,',
    () {
      group('when its lines are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(entriesOf(const CodexAdapter(), 'codex/turn.jsonl'));
        });

        test(
          'then its exec call and the command its item ran are both run, '
          'and the command\'s line is named command, its tool CommandExecution (tool-icons/p1 A).',
          () {
            expect(kindsOf(calls), [
              ('exec', 'exec', ToolKind.run),
              ('command', 'CommandExecution', ToolKind.run),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given Codex\'s recorded exec cell, left running and polled with wait until it completed (cell_completed.jsonl, S360),',
    () {
      group('when its lines are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(
            entriesOf(const CodexAdapter(), 'codex/cell_completed.jsonl'),
          );
        });

        test(
          'then its exec call, each wait that polled it and the command its item ran are run (tool-icons/p1 A).',
          () {
            expect(kindsOf(calls), [
              ('exec', 'exec', ToolKind.run),
              ('wait', 'wait', ToolKind.run),
              ('wait', 'wait', ToolKind.run),
              ('wait', 'wait', ToolKind.run),
              ('command', 'CommandExecution', ToolKind.run),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given Codex\'s recorded session with its subagent count_txt (subagent_again.jsonl, S975), which it started, gave a task, sent a message, gave a task again and interrupted,',
    () {
      group('when its lines are read,', () {
        late List<TranscriptEntry> entries;

        setUpAll(() {
          entries = entriesOf(
            const CodexAdapter(),
            'codex/subagent_again.jsonl',
          );
        });

        test(
          'then each is a call of kind Agent by the subagent\'s short name, its start\'s once as it\'s called and once as it\'s started.',
          () {
            expect(
              [
                for (final call in callsOf(entries))
                  if (call.kind == ToolKind.agent) (call.called, call.words),
              ],
              [
                ('spawn_agent', 'count_txt'),
                ('spawn_agent', 'count_txt'),
                ('followup_task', 'count_txt'),
                ('send_message', 'count_txt'),
                ('followup_task', 'count_txt'),
                ('interrupt_agent', 'count_txt'),
              ],
            );
          },
        );

        test(
          'then its two ends are notices, and no call is a SubAgentActivity.',
          () {
            expect(
              (
                [
                  for (final item in itemsOf(entries))
                    if (item.kind == ChatItemKind.notice) item.text,
                ].join(' | '),
                callsOf(
                  entries,
                ).where((call) => call.name == 'SubAgentActivity').length,
              ),
              (
                'Background agent "count_txt" completed | '
                    'Background agent "count_txt" completed',
                0,
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given Codex\'s recorded patches (patches.jsonl), which added, edited and moved files,',
    () {
      group('when its lines are read,', () {
        late List<ChatItem> files;

        setUpAll(() {
          files = [
            for (final entry in entriesOf(
              const CodexAdapter(),
              'codex/patches.jsonl',
            ))
              if (entry case ItemEntry(:final item, :final after))
                for (final each in [item, ...after])
                  if (each.toolFiles != null) each,
          ];
        });

        test(
          'then each file a FileChange changed is an edit, the one it moved too (tool-icons/p1 A).',
          () {
            expect(
              [
                for (final file in files)
                  (file.toolName, file.toolAsCalled, file.toolKind),
              ],
              [
                ('Edit', 'FileChange', ToolKind.edit),
                ('Edit', 'FileChange', ToolKind.edit),
                ('Moved a.txt to', 'FileChange', ToolKind.edit),
                ('Edit', 'FileChange', ToolKind.edit),
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given Codex\'s recorded progress notes (progress_notes.jsonl), whose MCP call echoed hello,',
    () {
      group('when its lines are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(
            entriesOf(const CodexAdapter(), 'codex/progress_notes.jsonl'),
          );
        });

        test(
          'then its McpToolCall is other, by its server and its tool, '
          'and its tool as Codex called it is echo (tool-icons/p1 A).',
          () {
            expect(
              [
                for (final call in calls)
                  if (call.name == 'probe · echo')
                    (call.called, call.words, call.kind),
              ],
              [('echo', 'hello', ToolKind.other)],
            );
          },
        );
      });
    },
  );

  group('Given single Codex lines of calls no recording holds,', () {
    /// The item Codex's adapter makes of a rollout line of [type] holding
    /// [payload] (mechanics only).
    ChatItem itemOf(String type, Map<String, Object?> payload) =>
        (const CodexAdapter().parse(
                  jsonEncode({
                    'timestamp': '2026-12-10T08:00:00.000Z',
                    'type': type,
                    'payload': payload,
                  }),
                )
                as ItemEntry)
            .item;

    test(
      'when an exec_command call, as Codex calls its shell outside an exec script, is read, '
      'then it is run, by its name (tool-icons/p1 A).',
      () {
        final item = itemOf('response_item', {
          'type': 'function_call',
          'name': 'exec_command',
          'call_id': 'call-1',
          'arguments': jsonEncode({'cmd': 'ls'}),
        });

        expect(
          (item.toolName, item.toolAsCalled, item.toolKind),
          ('exec_command', 'exec_command', ToolKind.run),
        );
      },
    );

    test(
      'when its hosted web search\'s completed WebSearch item is read, '
      'then it is web, by its type and its query (tool-icons/p1 A).',
      () {
        final item = itemOf('event_msg', {
          'type': 'item_completed',
          'item': {
            'type': 'WebSearch',
            'id': 'ws-1',
            'query': 'kiwi season',
            'action': {'type': 'search', 'query': 'kiwi season'},
          },
        });

        expect(
          (item.toolName, item.toolAsCalled, item.toolSummary, item.toolKind),
          ('WebSearch', 'WebSearch', 'kiwi season', ToolKind.web),
        );
      },
    );

    test(
      'when its standalone web search\'s completed Extension item of kind web.search is read, '
      'then it is web, named by its kind and its query (tool-icons/p1 A; L396).',
      () {
        final item = itemOf('event_msg', {
          'type': 'item_completed',
          'item': {
            'type': 'Extension',
            'kind': 'web.search',
            'id': 'ws-2',
            'query': 'kiwi season',
            'action': {'type': 'search', 'query': 'kiwi season'},
            'results': <Object?>[],
          },
        });

        expect(
          (item.toolName, item.toolAsCalled, item.toolSummary, item.toolKind),
          ('web.search', 'web.search', 'kiwi season', ToolKind.web),
        );
      },
    );

    test(
      'when a completed Extension item of kind clock.sleep, which Codex\'s cell doesn\'t name, is read, '
      'then it is other, named by its kind (tool-icons/p1 A; L396).',
      () {
        final item = itemOf('event_msg', {
          'type': 'item_completed',
          'item': {
            'type': 'Extension',
            'kind': 'clock.sleep',
            'id': 'sleep-1',
            'durationMs': 1000,
          },
        });

        expect(
          (item.toolName, item.toolAsCalled, item.toolKind),
          ('clock.sleep', 'clock.sleep', ToolKind.other),
        );
      },
    );
  });

  group(
    'Given Grok\'s recorded files turn (files.jsonl, S387), which asked for its Delete tool\'s schema and wrote, edited and deleted notes.txt with its file tools,',
    () {
      group('when its lines are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(entriesOf(const GrokAdapter(), 'grok/files.jsonl'));
        });

        test(
          'then its editToolCall and deleteToolCall are edits, '
          'and its getMcpToolsToolCall, which Grok\'s cell names Other, is other, by its name (tool-icons/p1 A).',
          () {
            expect(kindsOf(calls), [
              ('getMcpTools', 'getMcpToolsToolCall', ToolKind.other),
              ('edit', 'editToolCall', ToolKind.edit),
              ('edit', 'editToolCall', ToolKind.edit),
              ('delete', 'deleteToolCall', ToolKind.edit),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given S259\'s recorded probe conversation of Antigravity\'s (probe.jsonl), which started a subagent and ran a workflow,',
    () {
      group('when its steps are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(
            entriesOf(const AntigravityAdapter(), 'antigravity/probe.jsonl'),
          );
        });

        test(
          'then its invoke_subagent is an agent, '
          'and its run_workflow, which Antigravity\'s cell names Other, is other, by its name (tool-icons/p1 A).',
          () {
            expect(
              [
                for (final call in calls)
                  if (call.called == 'invoke_subagent' ||
                      call.called == 'run_workflow')
                    (call.name, call.kind),
              ],
              [
                ('invoke_subagent', ToolKind.agent),
                ('run_workflow', ToolKind.other),
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given Grok\'s recorded search turn (search.jsonl, S424) on Grok 2.0.15, which found a word with its grep tool and a file by name with its glob tool,',
    () {
      group('when its lines are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(entriesOf(const GrokAdapter(), 'grok/search.jsonl'));
        });

        test(
          'then its globToolCall and grepToolCall are searches (tool-icons/p1 A).',
          () {
            expect(kindsOf(calls), [
              ('glob', 'globToolCall', ToolKind.search),
              ('grep', 'grepToolCall', ToolKind.search),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given Antigravity\'s recorded search turn (search.jsonl, S424) on agy 1.5.28, which, having no search tool of its own, found a word and a file by name through its shell,',
    () {
      group('when its steps are read,', () {
        late List<Call> calls;

        setUpAll(() {
          calls = callsOf(
            entriesOf(const AntigravityAdapter(), 'antigravity/search.jsonl'),
          );
        });

        test(
          'then its run_command is run, by the command it ran, '
          'and its line is named command, its tool run_command, as agy called it (tool-icons/p1 A).',
          () {
            expect(calls, [
              (
                name: 'command',
                called: 'run_command',
                words:
                    'rg -l kiwi . /tmp/hc.LDPTQM/work 2>/dev/null; '
                    'find . /tmp/hc.LDPTQM/work -name plum.txt 2>/dev/null',
                kind: ToolKind.run,
              ),
            ]);
          },
        );
      });
    },
  );
}
