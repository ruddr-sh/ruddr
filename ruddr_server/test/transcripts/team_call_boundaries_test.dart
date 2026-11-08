import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

String claudeCall(String command) => jsonEncode({
  'type': 'assistant',
  'uuid': 'team-boundary',
  'timestamp': '2026-11-08T12:00:00.000Z',
  'message': {
    'id': 'boundary-message',
    'content': [
      {
        'type': 'tool_use',
        'id': 'boundary-call',
        'name': 'Bash',
        'input': {'command': command},
      },
    ],
  },
});

String codexCall(String command, String output) => jsonEncode({
  'type': 'event_msg',
  'timestamp': '2026-11-08T12:00:00.000Z',
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'CommandExecution',
      'id': 'boundary-command',
      'command': ['/bin/bash', '-lc', command],
      'aggregated_output': output,
    },
  },
});

void main() {
  test(
    'Given a Claude send followed by shell commands and another delimiter, '
    'when the transcript line is read, '
    'then the whole script stays a tool call.',
    () {
      final entry =
          const ClaudeAdapter().parse(
                claudeCall(
                  "ruddr agent send reviewer <<'MD'\nReview the parser\nMD\nprintf done\nMD",
                ),
              )
              as ItemEntry;

      expect(entry.item.kind, ChatItemKind.toolCall);
    },
  );

  test(
    'Given a Codex worktree command followed by a command with no spaces, '
    'when the transcript line is read, '
    'then the whole script stays a tool call.',
    () {
      final entry =
          const CodexAdapter().parse(
                codexCall(
                  'ruddr worktree add parser;pwd',
                  '/scratch/app-parser\n/scratch/app\n',
                ),
              )
              as ItemEntry;

      expect(entry.item.kind, ChatItemKind.toolCall);
    },
  );

  test(
    'Given a Codex team call whose output exceeds four kilobytes, '
    'when the transcript line is read, '
    'then its bounded result says it was truncated.',
    () {
      final entry =
          const CodexAdapter().parse(
                codexCall(
                  "ruddr agent send reviewer <<'MD'\nReview the parser\nMD",
                  'é' * 3000,
                ),
              )
              as ItemEntry;

      expect(utf8.encode(entry.item.result!).length, lessThanOrEqualTo(4096));
      expect(entry.item.truncated, isTrue);
    },
  );
}
