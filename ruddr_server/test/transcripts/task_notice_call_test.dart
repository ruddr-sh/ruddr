import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// A finished job's notice carries its job's call (S69; quiet.md, Whose
/// turn it is): Claude's `<task-notification>` names the call that left it
/// running in its `<tool-use-id>`, and the notice keeps that id as its
/// `toolCallId`, as a tool call's item does, so the turn that call was made
/// in tells whose the notice's turn is.
void main() {
  const claude = ClaudeAdapter();

  /// Claude's notification of a background command's end, naming its call
  /// [call] when given.
  String notification({String? call}) =>
      '<task-notification>\n'
      '<task-id>b4vxvosu8</task-id>\n'
      '${call == null ? '' : '<tool-use-id>$call</tool-use-id>\n'}'
      '<output-file>/tmp/claude-1000/-scratch-probe/'
      '0b0e5d9c-1919-4a1a-8a1a-000000000001/tasks/b4vxvosu8.output'
      '</output-file>\n'
      '<status>completed</status>\n'
      '<summary>Background command "Sleep 4 seconds then echo finished" '
      'completed (exit code 0)</summary>\n'
      '</task-notification>';

  /// Claude's user line for a notice whose message is [text], as when it
  /// takes one at rest.
  String noticeLine(String text) => jsonEncode({
    'type': 'user',
    'uuid': 'e8d14472-0000-4000-8000-000000000001',
    'timestamp': '2026-11-08T01:50:04.000Z',
    'message': {'role': 'user', 'content': text},
    'origin': {'kind': 'task-notification', 'producer': 'session-task'},
  });

  /// Claude's line where the agent read a notice whose message is [text]
  /// mid-turn.
  String queuedNotice(String text) => jsonEncode({
    'type': 'attachment',
    'uuid': '4f28132b-0000-4000-8000-000000000001',
    'timestamp': '2026-11-08T01:50:14.000Z',
    'attachment': {
      'type': 'queued_command',
      'prompt': text,
      'delivery_id': '42cd2c82-0000-4000-8000-000000000001',
      'commandMode': 'task-notification',
    },
  });

  test(
    'Given a job that ended while the agent rested, its notification naming its call toolu_01AAAAAAAAAAAAAAAAAAAAAA, '
    'when Claude\'s user line for its notice is read, '
    'then the notice carries that call\'s id.',
    () {
      final entry = claude.parse(
        noticeLine(notification(call: 'toolu_01AAAAAAAAAAAAAAAAAAAAAA')),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.kind, item.toolCallId),
        (ChatItemKind.notice, 'toolu_01AAAAAAAAAAAAAAAAAAAAAA'),
      );
    },
  );

  test(
    'Given a job that ended while the agent worked, its notification naming its call toolu_01AAAAAAAAAAAAAAAAAAAAAA, '
    'when the queued command where the agent read its notice is read, '
    'then the notice carries that call\'s id.',
    () {
      final entry = claude.parse(
        queuedNotice(notification(call: 'toolu_01AAAAAAAAAAAAAAAAAAAAAA')),
      );
      final item = (entry as ItemEntry).item;

      expect(
        (item.kind, item.toolCallId),
        (ChatItemKind.notice, 'toolu_01AAAAAAAAAAAAAAAAAAAAAA'),
      );
    },
  );

  test(
    'Given a job\'s notification that names no call, '
    'when Claude\'s user line for its notice is read, '
    'then the notice carries none, as before.',
    () {
      final entry = claude.parse(noticeLine(notification()));
      final item = (entry as ItemEntry).item;

      expect((item.kind, item.toolCallId), (ChatItemKind.notice, null));
    },
  );

  group(
    'Given the S58 probe\'s transcript, where two background commands ended, one while the agent rested and one while it worked,',
    () {
      late List<String> lines;

      setUpAll(() {
        lines = fixtureLines('claude/background_tasks.jsonl');
      });

      test(
        'when its notices are read, '
        'then each carries the id of the Bash call that left its command running, in order.',
        () {
          final started = [
            for (final line in lines)
              if (jsonDecode(line) case {
                'type': 'assistant',
                'message': {'content': final List<Object?> blocks},
              })
                for (final block in blocks)
                  if (block case {
                    'type': 'tool_use',
                    'name': 'Bash',
                    'id': final String id,
                    'input': {'run_in_background': true},
                  })
                    id,
          ];

          final noticed = [
            for (final line in lines)
              if (claude.parse(line) case ItemEntry(
                :final item,
              ) when item.kind == ChatItemKind.notice)
                item.toolCallId,
          ];

          expect([started, noticed], [hasLength(2), started]);
        },
      );
    },
  );
}
