import 'dart:convert';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// What a chat runs as its tail starts on its transcript, as a chat
/// reopened reads it (S279; TailCallsRunning): its row's seed, by the one
/// rule its tail then follows.
void main() {
  group('Given two parallel tool calls whose newer call has finished,', () {
    late String path;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/parallel.jsonl';
      await writeLines(path, [
        call('older', 'First command'),
        call('newer', 'Second command'),
        jsonEncode({
          'type': 'user',
          'uuid': 'result',
          'message': {
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': 'newer',
                'content': 'Done',
              },
            ],
          },
        }),
      ]);
    });

    test('when a tail starts on it, '
        'then the older unfinished command is still running.', () async {
      final calls = await callsRunningAtStart(const ClaudeAdapter(), path);

      expect([for (final call in calls) call.toolCallId], ['older']);
    });
  });

  group(
    'Given a running command followed by a mid-turn message and a new title,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/title.jsonl';
        await writeLines(path, [
          call('running', 'Long command'),
          jsonEncode({
            'type': 'attachment',
            'attachment': {
              'type': 'queued_command',
              'delivery_id': 'message',
              'prompt': 'Please continue',
            },
          }),
          jsonEncode({'type': 'ai-title', 'aiTitle': 'Still working'}),
        ]);
      });

      test(
        'when a tail starts on it, '
        'then the message and the title after it don\'t hide the running command.',
        () async {
          final calls = await callsRunningAtStart(const ClaudeAdapter(), path);

          expect([for (final call in calls) call.toolCallId], ['running']);
        },
      );
    },
  );

  group(
    'Given S58\'s Codex probe up to its write_stdin poll of `sleep 10; echo waited`, in its turn (codex/background_commands.jsonl, lines 1 to 45),',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/polling.jsonl';
        await writeLines(
          path,
          fixtureLines('codex/background_commands.jsonl').sublist(0, 45),
        );
      });

      test(
        'when a tail starts on it, '
        'then no call runs: the poll runs no command of its own.',
        () async {
          final calls = await callsRunningAtStart(const CodexAdapter(), path);

          expect(calls, isEmpty);
        },
      );
    },
  );
}

String call(String id, String description) => jsonEncode({
  'type': 'assistant',
  'uuid': 'entry-$id',
  'timestamp': '2026-11-07T08:00:00Z',
  'message': {
    'id': 'm-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': id,
        'name': 'Bash',
        'input': {'command': 'sleep 10', 'description': description},
      },
    ],
  },
});
