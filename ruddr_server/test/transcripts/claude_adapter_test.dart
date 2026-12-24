import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;
import 'support/fixtures.dart';

void main() {
  const adapter = ClaudeAdapter();

  group('Given the main Claude probe transcript (fixtures/README.md),', () {
    group('when its lines are read,', () {
      late List<TranscriptEntry> entries;
      late List<ChatItem> items;

      setUpAll(() {
        entries = entriesOf(adapter, 'claude/main.jsonl');
        items = itemsOf(entries);
      });

      test(
        'then it draws one item per drawn line, in the transcript\'s order.',
        () {
          expect(items.map((item) => item.kind), [
            ChatItemKind.userText,
            ChatItemKind.toolCall,
            ChatItemKind.toolResult,
            ChatItemKind.assistantText,
            ChatItemKind.userText,
            ChatItemKind.assistantText,
            ChatItemKind.userText,
            ChatItemKind.assistantText,
            ChatItemKind.userText,
            ChatItemKind.assistantText,
            ChatItemKind.userText,
            ChatItemKind.assistantText,
            ChatItemKind.notice,
            ChatItemKind.userText,
            ChatItemKind.thinking,
            ChatItemKind.assistantText,
            ChatItemKind.userText,
            ChatItemKind.compaction,
            ChatItemKind.userText,
            ChatItemKind.thinking,
            ChatItemKind.assistantText,
          ]);
        },
      );

      test(
        'then your messages are what you typed, the queued ones where they went in, and /compact, without the command\'s own echo and output.',
        () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.userText) item.text,
            ],
            [
              'Run `ls command_server/hooks` with the Bash tool, then reply '
                  'with how many files it lists.',
              'Also end your reply with the word blue.',
              'Write a 120-word paragraph about ocean tides.',
              'Reply with one word: second.',
              'Write a 400-word story about a lighthouse keeper.',
              'This one goes back to the input.',
              '/compact',
              'Reply with one word: after.',
            ],
          );
        },
      );

      test('then each item\'s id is its line\'s uuid, and its time.', () {
        final first = items.first;

        expect(
          (first.id, first.at),
          (
            'c38a6d7f-dc25-422e-bbc4-9ba3e6a3adc6',
            DateTime.utc(2026, 11, 7, 6, 58, 36, 561),
          ),
        );
      });

      test(
        'then the tool call names Bash and its description, and runs until its result.',
        () {
          final call = items[1];

          expect(
            (
              call.id,
              call.toolName,
              call.toolCallId,
              call.toolSummary,
              call.messageId,
              call.running,
            ),
            (
              '05694622-0ccf-4f35-95eb-01256a809c32',
              'Bash',
              'toolu_01MiN485AApzjL3CBB4ZhxCr',
              'List files in command_server/hooks',
              'msg_011Cgo8jfifVFBZA52n96Wa5',
              true,
            ),
          );
        },
      );

      test(
        'then the tool result pairs with the call and holds its output.',
        () {
          final result = items[2];

          expect(
            (result.id, result.toolCallId, result.text, result.running),
            (
              'd2295657-be62-42c0-a670-1890ebe02915',
              'toolu_01MiN485AApzjL3CBB4ZhxCr',
              'README.md\nclaude-settings.json\non-session-start.sh',
              false,
            ),
          );
        },
      );

      test(
        'then the compaction is one line saying manual, and its summary is not drawn.',
        () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.compaction) (item.id, item.text),
            ],
            [('56caf947-a3d0-416a-a5c2-f67632f0d1d3', 'manual')],
          );
          expect(
            items.where(
              (item) => item.id == '0f978da5-8dfc-4f43-82c8-0f73baed74c5',
            ),
            isEmpty,
          );
        },
      );

      test('then Esc\'s interruption is a notice.', () {
        expect(
          [
            for (final item in items)
              if (item.kind == ChatItemKind.notice) item.text,
          ],
          ['Request interrupted by user'],
        );
      });

      test('then the empty thinking blocks are drawn empty.', () {
        expect(
          [
            for (final item in items)
              if (item.kind == ChatItemKind.thinking) item.text,
          ],
          ['', ''],
        );
      });

      test(
        'then the two messages sent while it worked are queued, and the queue gives up each once.',
        () {
          expect(
            [
              for (final entry in entries)
                if (entry is Enqueued)
                  'enqueue ${entry.text}'
                else if (entry is Dequeued)
                  'dequeue',
            ],
            [
              'enqueue Reply with one word: second.',
              'dequeue',
              'enqueue This one goes back to the input.',
              'dequeue',
            ],
          );
        },
      );

      test('then each of its six turns finishes with its duration.', () {
        expect(
          [
            for (final entry in entries)
              if (entry is TurnFinished) entry.duration?.inMilliseconds,
          ],
          [3271, 992, 5387, 988, 1712, 1191],
        );
      });

      test('then its title is the agent\'s.', () {
        expect(
          entries.whereType<TitleEntry>().map((entry) => entry.title).toSet(),
          {'command_server/hooks directory listing'},
        );
      });
    });
  });

  test(
    'Given the transcript /clear started, '
    'when its lines are read, '
    'then it draws your next message and the reply, not the /clear echo.',
    () {
      final items = itemsOf(entriesOf(adapter, 'claude/cleared.jsonl'));

      expect(
        [for (final item in items) (item.kind, item.text)],
        [
          (ChatItemKind.userText, 'Reply with one word: cleared.'),
          (ChatItemKind.assistantText, 'cleared.'),
        ],
      );
    },
  );

  test(
    'Given Claude\'s line of your /compact, its tags message first, as Claude 2.1.353 writes them, '
    'when it is read, '
    'then it draws nothing: it is Claude\'s own record of a local command (L473).',
    () {
      final entry = adapter.parse(
        claudePrompt(
          'c1',
          '<command-message>compact</command-message>\n'
              '<command-name>/compact</command-name>\n'
              '<command-args></command-args>',
          DateTime.utc(2026, 12, 20, 9),
        ),
      );

      expect(entry, isA<Skipped>());
    },
  );

  group(
    'Given L233\'s Claude probe transcript, a line, a command, then the reply (test/contract/kits/README.md),',
    () {
      group('when its lines are read,', () {
        late List<ChatItem> items;

        setUpAll(() {
          items = itemsOf(entriesOf(adapter, 'claude/progress_notes.jsonl'));
        });

        test(
          'then the line before its call is a progress note, in the run before the call.',
          () {
            expect(
              [
                for (final item in items)
                  if (item.kind != ChatItemKind.userText) item.kind,
              ],
              [
                ChatItemKind.progressNote,
                ChatItemKind.toolCall,
                ChatItemKind.toolResult,
                ChatItemKind.assistantText,
              ],
            );
          },
        );

        test('then the note says what it will do.', () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.progressNote) item.text,
            ],
            ['I will count the lines of words.txt.'],
          );
        });

        test('then its reply, which ends the turn, is its one reply.', () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.assistantText) item.text,
            ],
            ['words.txt has 3 lines.'],
          );
        });
      });

      test(
        'when its note\'s line is read with no stop written, '
        'then it is a reply, as drawn.',
        () {
          final note =
              fixtureLines(
                'claude/progress_notes.jsonl',
              ).singleWhere(
                (line) =>
                    line.contains('"stop_reason":"tool_use"') &&
                    line.contains('"type":"text"'),
              );
          final json = jsonDecode(note) as Map<String, Object?>;
          (json['message']! as Map<String, Object?>).remove('stop_reason');

          final entry = adapter.parse(jsonEncode(json));

          expect(
            switch (entry) {
              ItemEntry(:final item) => (item.kind, item.text),
              _ => entry,
            },
            (
              ChatItemKind.assistantText,
              'I will count the lines of words.txt.',
            ),
          );
        },
      );
    },
  );

  group(
    'Given the Claude probe transcript with a message read mid-turn,',
    () {
      group('when its lines are read,', () {
        late List<TranscriptEntry> entries;
        late List<ChatItem> items;

        setUpAll(() {
          entries = entriesOf(adapter, 'claude/mid_turn.jsonl');
          items = itemsOf(entries);
        });

        test(
          'then the message is drawn once, after the result the agent read it with, with the attachment\'s delivery id.',
          () {
            final at = items.indexWhere(
              (item) => item.text == 'Also end your reply with the word blue.',
            );

            expect(
              (
                items[at].id,
                items[at].kind,
                items[at - 1].kind,
                items.where((item) => item.text == items[at].text).length,
              ),
              (
                'cef7f697-0688-4247-8fab-2bc7050fc69a',
                ChatItemKind.userText,
                ChatItemKind.toolResult,
                1,
              ),
            );
          },
        );

        test('then its queue takes it in and gives it up once.', () {
          expect(
            entries
                .where((entry) => entry is Enqueued || entry is Dequeued)
                .map((entry) => entry.runtimeType),
            [Enqueued, Dequeued],
          );
        });
      });
    },
  );

  group(
    'Given the Claude probe transcript that reads a background task\'s output with Read (task_stop.jsonl),',
    () {
      group('when its lines are read,', () {
        late List<ChatItem> calls;

        setUpAll(() {
          calls = [
            for (final item in itemsOf(
              entriesOf(adapter, 'claude/task_stop.jsonl'),
            ))
              if (item.kind == ChatItemKind.toolCall) item,
          ];
        });

        test(
          'then its Read call names the output\'s path as its summary, marked as its file.',
          () {
            final read = calls.singleWhere((call) => call.toolName == 'Read');

            expect(
              (read.toolSummary, read.toolFiles?.join(', ')),
              (
                '/tmp/claude-1000/-home-someone-code-herdr--fidelity-probe-s39b-claude/0e818e58-bf6a-4993-80c2-d9838d175df1/tasks/bmyj0p2i8.output',
                '/tmp/claude-1000/-home-someone-code-herdr--fidelity-probe-s39b-claude/0e818e58-bf6a-4993-80c2-d9838d175df1/tasks/bmyj0p2i8.output',
              ),
            );
          },
        );

        test('then its Bash call marks no file.', () {
          final bash = calls.singleWhere((call) => call.toolName == 'Bash');

          expect(bash.toolFiles, isNull);
        });
      });
    },
  );

  test(
    'Given an Artifact call that publishes /work/reports/weekly.html with file_path, '
    'when its files are read, '
    'then they are that one path.',
    () {
      final files = toolFilesOf('Artifact', {
        'file_path': '/work/reports/weekly.html',
      });

      expect(files.join(', '), '/work/reports/weekly.html');
    },
  );

  test(
    'Given an Artifact call that uploads /work/plan.png and /work/chart.png with file_paths, '
    'when its files are read, '
    'then they are both paths, in order.',
    () {
      final files = toolFilesOf('Artifact', {
        'file_paths': ['/work/plan.png', '/work/chart.png'],
        'url': 'https://claude.ai/code/artifact/weekly',
        'asset': true,
      });

      expect(files.join(', '), '/work/plan.png, /work/chart.png');
    },
  );

  group('Given single Claude lines,', () {
    String line(Map<String, Object?> json) => jsonEncode({
      'uuid': 'u-1',
      'timestamp': '2026-11-07T08:00:00.000Z',
      ...json,
    });

    test(
      'when a subagent\'s line is read, '
      'then it is skipped.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'assistant',
            'isSidechain': true,
            'message': {
              'id': 'm-1',
              'content': [
                {'type': 'text', 'text': 'From a subagent'},
              ],
            },
          }),
        );

        expect(entry, isA<Skipped>());
      },
    );

    test(
      'when its /autocompact\'s output, "set to 100k tokens", is read, '
      'then it is the window its session runs with from there, 100000 tokens, written at its line\'s time.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'message': {
              'role': 'user',
              'content':
                  '<local-command-stdout>Auto-compact window for Opus 5.6 '
                  'set to 100k tokens</local-command-stdout>',
            },
          }),
        );

        expect(
          switch (entry) {
            WindowEntry(:final window, :final at) => (window, at),
            _ => entry,
          },
          (100000, DateTime.utc(2026, 11, 7, 8)),
        );
      },
    );

    test(
      'when its /autocompact\'s output, "set to auto", is read, '
      'then it is the window its session runs with from there, Claude\'s auto, with no tokens named.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'message': {
              'role': 'user',
              'content':
                  '<local-command-stdout>Auto-compact window for Opus 5.6 '
                  'set to auto</local-command-stdout>',
            },
          }),
        );

        expect(
          switch (entry) {
            WindowEntry(:final window, :final auto) => (window, auto),
            _ => entry,
          },
          (null, true),
        );
      },
    );

    test(
      'when its /autocompact\'s output naming its window unchanged, "auto (200k tokens)", is read, '
      'then it is the window its session runs with, the 200000 tokens it names.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'message': {
              'role': 'user',
              'content':
                  '<local-command-stdout>Auto-compact window for Opus 4.6 '
                  'unchanged: auto (200k tokens)</local-command-stdout>',
            },
          }),
        );

        expect(
          switch (entry) {
            WindowEntry(:final window, :final auto) => (window, auto),
            _ => entry,
          },
          (200000, false),
        );
      },
    );

    test(
      'when its /autocompact\'s output naming its window unchanged, "100k tokens (from settings)", is read, '
      'then it is the window its session runs with, 100000 tokens.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'message': {
              'role': 'user',
              'content':
                  '<local-command-stdout>Auto-compact window for Opus 5.6 '
                  'unchanged: 100k tokens (from settings)'
                  '</local-command-stdout>',
            },
          }),
        );

        expect(switch (entry) {
          WindowEntry(:final window) => window,
          _ => entry,
        }, 100000);
      },
    );

    test(
      'when its /model\'s output is read, '
      'then it is skipped, as Claude\'s own record.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'message': {
              'role': 'user',
              'content':
                  '<local-command-stdout>Set model to Sonnet 5.6 and saved '
                  'as your default for new sessions</local-command-stdout>',
            },
          }),
        );

        expect(entry, isA<Skipped>());
      },
    );

    test(
      'when a meta user line is read, '
      'then it is skipped.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'isMeta': true,
            'message': {'role': 'user', 'content': 'Context for the agent'},
          }),
        );

        expect(entry, isA<Skipped>());
      },
    );

    test(
      'when a frame-link line is read, '
      'then it is an artifact chip with its URL and title.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'frame-link',
            'frameUrl': 'https://claude.ai/artifact/demo',
            'title': 'Demo page',
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (
              item.kind,
              item.artifactUrl,
              item.artifactTitle,
            ),
            _ => null,
          },
          (
            ChatItemKind.artifact,
            'https://claude.ai/artifact/demo',
            'Demo page',
          ),
        );
      },
    );

    test(
      'when a tool result with a URL in its structured data is read, '
      'then it carries the URL and title as its artifact.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'message': {
              'role': 'user',
              'content': [
                {
                  'type': 'tool_result',
                  'tool_use_id': 'toolu_1',
                  'content': 'Published.',
                },
              ],
            },
            'toolUseResult': {
              'url': 'https://claude.ai/artifact/demo',
              'title': 'Demo page',
            },
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (
              item.toolCallId,
              item.artifactUrl,
              item.artifactTitle,
            ),
            _ => null,
          },
          ('toolu_1', 'https://claude.ai/artifact/demo', 'Demo page'),
        );
      },
    );

    test(
      'when a system line of another subtype with content is read, '
      'then it is a notice without its colour codes.',
      () {
        final entry = adapter.parse(
          line({
            'type': 'system',
            'subtype': 'informational',
            'content': '\u001b[2mRetrying the request\u001b[22m',
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.text),
            _ => null,
          },
          (ChatItemKind.notice, 'Retrying the request'),
        );
      },
    );

    test(
      'when a prompt holding only an image is read, '
      'then it is your message saying [image].',
      () {
        final entry = adapter.parse(
          line({
            'type': 'user',
            'message': {
              'role': 'user',
              'content': [
                {'type': 'image', 'source': <String, Object?>{}},
              ],
            },
          }),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.text),
            _ => null,
          },
          (ChatItemKind.userText, '[image]'),
        );
      },
    );

    test(
      'when a line that is not JSON is read, '
      'then it is skipped.',
      () {
        expect(adapter.parse('{"type":"user",'), isA<Skipped>());
      },
    );
  });
}
