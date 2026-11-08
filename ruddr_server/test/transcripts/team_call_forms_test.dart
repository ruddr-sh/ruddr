import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

/// The item a Claude Bash call of [command] reads as.
ChatItem itemOf(String command) =>
    (const ClaudeAdapter().parse(
              jsonEncode({
                'type': 'assistant',
                'uuid': 'team-form',
                'timestamp': '2026-11-08T12:00:00.000Z',
                'message': {
                  'id': 'form-message',
                  'content': [
                    {
                      'type': 'tool_use',
                      'id': 'form-call',
                      'name': 'Bash',
                      'input': {'command': command},
                    },
                  ],
                },
              }),
            )
            as ItemEntry)
        .item;

void main() {
  test(
    'Given a worktree call for the valid branch fix/café, '
    'when the transcript line is read, '
    'then it is a worktree information line.',
    () {
      final item = itemOf('ruddr worktree add fix/café');

      expect((item.kind, item.text), (ChatItemKind.madeWorktree, 'fix/café'));
    },
  );

  test(
    'Given a Claude send to a name followed by another command, '
    'when the transcript line is read, '
    'then the whole script stays a tool call.',
    () {
      expect(
        itemOf("ruddr agent send parser;pwd <<'MD'\nReview it\nMD").kind,
        ChatItemKind.toolCall,
      );
    },
  );

  test(
    'Given a Claude start whose worktree is followed by another command, '
    'when the transcript line is read, '
    'then the whole script stays a tool call.',
    () {
      expect(
        itemOf(
          "ruddr agent start implementer --worktree fix;pwd <<'MD'\nFix it\nMD",
        ).kind,
        ChatItemKind.toolCall,
      );
    },
  );

  test(
    'Given a Claude send whose last line is its word with a space after it, which a shell does not read as the end, '
    'when the transcript line is read, '
    'then the whole script stays a tool call.',
    () {
      expect(
        itemOf("ruddr agent send reviewer <<'MD'\nReview it\nMD ").kind,
        ChatItemKind.toolCall,
      );
    },
  );

  test(
    'Given a Claude start with a name and a worktree, '
    'when the transcript line is read, '
    'then it is a start naming its member.',
    () {
      final item = itemOf(
        'ruddr agent start implementer --name parser_2 '
        "--worktree fix/parser-1.2 <<'MD'\nFix it\nMD",
      );

      expect(
        (item.kind, item.toName, item.text),
        (ChatItemKind.startedAgent, 'parser_2', 'Fix it'),
      );
    },
  );
}
