import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  const adapter = CodexAdapter();

  group('Given the Codex probe transcript (fixtures/README.md),', () {
    group('when its lines are read,', () {
      late List<TranscriptEntry> entries;
      late List<ChatItem> items;

      setUpAll(() {
        entries = entriesOf(adapter, 'codex/main.jsonl');
        items = itemsOf(entries);
      });

      test(
        'then your messages are the real prompts only, the one sent mid-turn right after its turn\'s prompt.',
        () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.userText) item.text,
            ],
            [
              'Run `ls /home/someone/code/herdr/command_server/hooks`, '
                  'then reply with how many files it lists.',
              'Run `ls /home/someone/code/herdr/command_server/hooks`, '
                  'then `wc -l` on each file there, one command at a time, '
                  'then reply with the line counts.',
              'Also end your reply with the word blue.',
              'Write a 120-word paragraph about ocean tides.',
              'Reply with one word: second.',
              'Reply with one word: after.',
            ],
          );
        },
      );

      test(
        'then the first turn draws its prompt, the empty reasoning, the commentary, the running call, the command and the answer, with their item ids.',
        () {
          expect(
            [for (final item in items.take(6)) (item.kind, item.id)],
            [
              (ChatItemKind.userText, '01a1b4d3-8249-7ac1-8557-d99b2131f004'),
              (
                ChatItemKind.thinking,
                'rs_0eaa69937df5f78b016aeecdb5131087d29250650c7b5c4472',
              ),
              (
                ChatItemKind.assistantText,
                'msg_0eaa69937df5f78b016aeecdb53c9087d28ad7be1600e6ae19',
              ),
              (ChatItemKind.toolCall, 'call_828082383cd042b5911e45c067835a7f'),
              (
                ChatItemKind.toolCall,
                'exec-538ed2ee-63a0-4f54-be5f-697a9a095947',
              ),
              (
                ChatItemKind.assistantText,
                'msg_0eaa69937df5f78b016aeecdb7706c87d2a33a6496e9b78f37',
              ),
            ],
          );
        },
      );

      test(
        'then a call line is a running card for its command until its output, which ends it.',
        () {
          final call = entries.whereType<ItemEntry>().firstWhere(
            (entry) => entry.item.id == 'call_828082383cd042b5911e45c067835a7f',
          );
          final ended = entries.whereType<CallEnded>().first;

          expect(
            (
              call.transient,
              call.item.running,
              call.item.toolName,
              call.item.toolSummary,
              ended.callId,
            ),
            (
              true,
              true,
              'exec',
              'ls /home/someone/code/herdr/command_server/hooks',
              'call_828082383cd042b5911e45c067835a7f',
            ),
          );
        },
      );

      test(
        'then a command execution is a finished call with its command and output.',
        () {
          final command = items.firstWhere(
            (item) => item.id == 'exec-538ed2ee-63a0-4f54-be5f-697a9a095947',
          );

          expect(
            (
              command.toolName,
              command.toolSummary,
              command.text,
              command.running,
            ),
            (
              'command',
              'ls /home/someone/code/herdr/command_server/hooks',
              'README.md\nclaude-settings.json\non-session-start.sh\n',
              false,
            ),
          );
        },
      );

      test('then /compact draws one compaction line.', () {
        expect(
          [
            for (final item in items)
              if (item.kind == ChatItemKind.compaction) item.id,
          ],
          ['01a1b4d3-fbfd-73d3-b450-e6f66181fad1'],
        );
      });

      test('then each of its five turns finishes with its duration.', () {
        expect(
          [
            for (final entry in entries)
              if (entry is TurnFinished) entry.duration?.inMilliseconds,
          ],
          [5245, 12289, 2125, 1866, 1027],
        );
      });
    });
  });

  group(
    'Given L220\'s Codex probe transcript, a turn that says what it will do before each step (test/contract/kits/README.md),',
    () {
      group('when its lines are read,', () {
        late List<ChatItem> items;

        setUpAll(() {
          items = itemsOf(entriesOf(adapter, 'codex/progress_notes.jsonl'));
        });

        test('then each of its four notes is a progress note, in order.', () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.progressNote) item.text,
            ],
            [
              'I’ll call the probe server’s echo tool with `hello`.',
              'I’ll send `hello` to the probe echo tool now.',
              'I’ll apply a patch to create `notes.txt` containing the single '
                  'line `one line`.',
              'I’ll run `ls` in the workspace folder.',
            ],
          );
        });

        test('then its final answer is its one reply.', () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.assistantText) item.text,
            ],
            ['The folder holds **1 file**.'],
          );
        });

        test(
          'then its MCP call reads its server, its tool and its first argument.',
          () {
            final call = items.singleWhere(
              (item) => item.id == 'exec-a9e68e47-e3f5-4791-ae66-caadee864de6',
            );

            expect(
              (call.kind, call.toolName, call.toolSummary, call.running),
              (ChatItemKind.toolCall, 'probe · echo', 'hello', false),
            );
          },
        );

        test(
          'then its file change is an Edit line naming its file, marked as its file.',
          () {
            final change = items.singleWhere(
              (item) => item.id == 'exec-58c84bfd-e616-45b1-9743-10725f553cd8',
            );

            expect(
              (
                change.kind,
                change.toolName,
                change.toolSummary,
                change.toolFiles?.join(', '),
              ),
              (
                ChatItemKind.toolCall,
                'Edit',
                '/dev/shm/l220-probe/work/notes.txt',
                '/dev/shm/l220-probe/work/notes.txt',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given S369\'s Codex probe transcript, a.txt added by a patch, then moved to b.txt by another, whose update has a Move to line (test/contract/kits/README.md),',
    () {
      group('when its lines are read,', () {
        late List<ChatItem> items;

        setUpAll(() {
          items = itemsOf(entriesOf(adapter, 'codex/patches.jsonl'));
        });

        test(
          'then its move\'s line reads "Moved a.txt to", marked as b.txt, where it went.',
          () {
            final move = items.singleWhere(
              (item) => item.id == 'exec-02fee985-386d-40d5-b1f8-3c9f955dc02a',
            );

            expect(
              (
                move.kind,
                move.toolName,
                move.toolSummary,
                move.toolFiles?.join(', '),
              ),
              (
                ChatItemKind.toolCall,
                'Moved a.txt to',
                '/tmp/hc.PQIOIA/work/b.txt',
                '/tmp/hc.PQIOIA/work/b.txt',
              ),
            );
          },
        );
      });
    },
  );

  group('Given single Codex lines,', () {
    String line(String type, Map<String, Object?> payload) => jsonEncode({
      'timestamp': '2026-11-07T08:00:00.000Z',
      'type': type,
      'payload': payload,
    });

    test(
      'when an agent message with no phase is read, '
      'then it is the agent\'s reply.',
      () {
        final entry = adapter.parse(
          line('event_msg', {
            'type': 'item_completed',
            'item': {
              'type': 'AgentMessage',
              'id': 'msg-1',
              'content': [
                {'type': 'Text', 'text': 'Done.'},
              ],
            },
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.text),
            _ => null,
          },
          (ChatItemKind.assistantText, 'Done.'),
        );
      },
    );

    test(
      'when an MCP call of an app is read, '
      'then it reads the app\'s name, its tool and its first string argument.',
      () {
        final entry = adapter.parse(
          line('event_msg', {
            'type': 'item_completed',
            'item': {
              'type': 'McpToolCall',
              'id': 'mcp-1',
              'server': 'apps',
              'appName': 'Tracker',
              'tool': 'tracker.fetch',
              'arguments': {'limit': 3, 'query': 'open items'},
            },
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.toolName, item.toolSummary),
            _ => null,
          },
          ('Tracker · tracker.fetch', 'open items'),
        );
      },
    );

    test(
      'when a file change of three files is read, '
      'then each file is an Edit line of its own, in order, marked as its file.',
      () {
        final entry = adapter.parse(
          line('event_msg', {
            'type': 'item_completed',
            'item': {
              'type': 'FileChange',
              'id': 'fc-1',
              'changes': {
                '/work/a.txt': {'type': 'add'},
                '/work/b.txt': {'type': 'update'},
                '/work/c.txt': {'type': 'delete'},
              },
            },
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item, :final after) => [
              for (final each in [item, ...after])
                (
                  each.id,
                  each.toolName,
                  each.toolSummary,
                  each.toolFiles?.join(', '),
                ),
            ],
            _ => null,
          },
          [
            ('fc-1', 'Edit', '/work/a.txt', '/work/a.txt'),
            ('fc-1:2', 'Edit', '/work/b.txt', '/work/b.txt'),
            ('fc-1:3', 'Edit', '/work/c.txt', '/work/c.txt'),
          ],
        );
      },
    );

    test(
      'when an item of a type the chat has no card for is read, '
      'then it is a generic card naming the type.',
      () {
        final entry = adapter.parse(
          line('event_msg', {
            'type': 'item_completed',
            'item': {'type': 'WebSearch', 'id': 'ws-1'},
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.toolName, item.running),
            _ => null,
          },
          (ChatItemKind.toolCall, 'WebSearch', false),
        );
      },
    );

    test(
      'when a response item holding a user message is read, '
      'then it is skipped, since such messages carry injected context.',
      () {
        final entry = adapter.parse(
          line('response_item', {
            'type': 'message',
            'role': 'user',
            'content': [
              {'type': 'input_text', 'text': '# AGENTS.md instructions'},
            ],
          }),
        );

        expect(entry, isA<Skipped>());
      },
    );

    test(
      'when a function call with JSON arguments is read, '
      'then its card shows the command.',
      () {
        final entry = adapter.parse(
          line('response_item', {
            'type': 'function_call',
            'call_id': 'call_1',
            'name': 'shell',
            'arguments': jsonEncode({
              'command': ['bash', '-lc', 'git status'],
            }),
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => item.toolSummary,
            _ => null,
          },
          'git status',
        );
      },
    );

    test(
      'when an exec call whose script names its cmd in single quotes is read, '
      'then its card shows the command.',
      () {
        final entry = adapter.parse(
          line('response_item', {
            'type': 'custom_tool_call',
            'call_id': 'call_1',
            'name': 'exec',
            'input':
                "const r = await tools.exec_command({cmd: 'sleep 10', yield_time_ms: 1000});",
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => item.toolSummary,
            _ => null,
          },
          'sleep 10',
        );
      },
    );

    test(
      'when an exec call whose script names its cmd in backticks is read, '
      'then its card shows the command.',
      () {
        final entry = adapter.parse(
          line('response_item', {
            'type': 'custom_tool_call',
            'call_id': 'call_1',
            'name': 'exec',
            'input':
                r'''const r = await tools.exec_command({cmd: `echo "it\'s done"`});''',
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => item.toolSummary,
            _ => null,
          },
          'echo "it\'s done"',
        );
      },
    );

    test(
      'when an exec call whose script fills its cmd in from a template is read, '
      'then its card shows the script\'s first line.',
      () {
        final entry = adapter.parse(
          line('response_item', {
            'type': 'custom_tool_call',
            'call_id': 'call_1',
            'name': 'exec',
            'input':
                r'const r = await tools.exec_command({cmd: `sleep ${n}`});',
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => item.toolSummary,
            _ => null,
          },
          r'const r = await tools.exec_command({cmd: `sleep ${n}`});',
        );
      },
    );

    test(
      'when an exec call whose script names its cmd through a variable is read, '
      'then its card shows the script\'s first line.',
      () {
        final entry = adapter.parse(
          line('response_item', {
            'type': 'custom_tool_call',
            'call_id': 'call_1',
            'name': 'exec',
            'input':
                'const command = "sleep 10";\n'
                'await tools.exec_command({cmd: command});',
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => item.toolSummary,
            _ => null,
          },
          'const command = "sleep 10";',
        );
      },
    );
  });
}
