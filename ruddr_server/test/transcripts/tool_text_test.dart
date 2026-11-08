import 'dart:convert';

import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:command_server/src/transcripts/codex_adapter.dart';
import 'package:command_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

/// A tool's text in a chat item is cut at 4 KB, with a truncated mark.
void main() {
  ChatItem? itemOf(TranscriptEntry entry) => switch (entry) {
    ItemEntry(:final item) => item,
    _ => null,
  };

  String claudeResult(String output) => jsonEncode({
    'type': 'user',
    'uuid': 'u-1',
    'timestamp': '2026-11-07T08:00:00.000Z',
    'message': {
      'role': 'user',
      'content': [
        {'type': 'tool_result', 'tool_use_id': 'toolu_1', 'content': output},
      ],
    },
  });

  test(
    'Given a Claude tool result of 10,000 bytes, '
    'when its line is read, '
    'then its text is its first 4,096 bytes, marked truncated.',
    () {
      final item = itemOf(
        const ClaudeAdapter().parse(claudeResult('a' * 10000)),
      )!;

      expect((item.text, item.truncated), ('a' * 4096, true));
    },
  );

  test(
    'Given a Claude tool result of 4,096 bytes, '
    'when its line is read, '
    'then its text is whole, not marked truncated.',
    () {
      final item = itemOf(
        const ClaudeAdapter().parse(claudeResult('a' * 4096)),
      )!;

      expect((item.text!.length, item.truncated), (4096, false));
    },
  );

  test(
    'Given a Claude tool result whose 4,096th byte falls inside a three-byte character, '
    'when its line is read, '
    'then the text stops before that character.',
    () {
      final item = itemOf(
        const ClaudeAdapter().parse(claudeResult('${'a' * 4095}€ and more')),
      )!;

      expect((item.text, item.truncated), ('a' * 4095, true));
    },
  );

  test(
    'Given a Codex command whose output is 10,000 bytes, '
    'when its line is read, '
    'then its output is its first 4,096 bytes, marked truncated.',
    () {
      final item = itemOf(
        const CodexAdapter().parse(
          jsonEncode({
            'timestamp': '2026-11-07T08:00:00.000Z',
            'type': 'event_msg',
            'payload': {
              'type': 'item_completed',
              'item': {
                'type': 'CommandExecution',
                'id': 'exec-1',
                'command': ['/bin/bash', '-lc', 'cat big.log'],
                'aggregated_output': 'b' * 10000,
              },
            },
          }),
        ),
      )!;

      expect((item.text, item.truncated), ('b' * 4096, true));
    },
  );

  test(
    'Given your message of 10,000 bytes, '
    'when its line is read, '
    'then it is whole: only tools\' text is cut.',
    () {
      final item = itemOf(
        const ClaudeAdapter().parse(
          jsonEncode({
            'type': 'user',
            'uuid': 'u-2',
            'timestamp': '2026-11-07T08:00:00.000Z',
            'message': {'role': 'user', 'content': 'c' * 10000},
          }),
        ),
      )!;

      expect((item.text!.length, item.truncated), (10000, false));
    },
  );
}
