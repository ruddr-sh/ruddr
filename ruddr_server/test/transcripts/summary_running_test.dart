import 'dart:convert';

import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('Given two parallel tool calls whose newer call has finished,', () {
    late List<TranscriptFile> files;

    setUpAll(() async {
      final path = '${(await scratchFolder()).path}/parallel.jsonl';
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
      files = [TranscriptFile(key: 'parallel', path: path)];
    });

    test('when the rail rebuilds its summary, '
        'then the older unfinished command is still running.', () async {
      final summary = await summarize(files, const ClaudeAdapter());

      expect(summary.runningCall?.toolCallId, 'older');
    });
  });

  group(
    'Given a running command followed by a mid-turn message and a new title,',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final path = '${(await scratchFolder()).path}/title.jsonl';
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
        files = [TranscriptFile(key: 'title', path: path)];
      });

      test(
        'when the rail rebuilds its summary, '
        'then finding the title and message does not hide the running command.',
        () async {
          final summary = await summarize(files, const ClaudeAdapter());

          expect(summary.runningCall?.toolCallId, 'running');
        },
      );
    },
  );

  group(
    'Given S58\'s Codex probe up to its write_stdin poll of `sleep 10; echo waited`, in its turn (codex/background_commands.jsonl, lines 1 to 45),',
    () {
      late List<TranscriptFile> files;

      setUpAll(() async {
        final path = '${(await scratchFolder()).path}/polling.jsonl';
        await writeLines(
          path,
          fixtureLines('codex/background_commands.jsonl').sublist(0, 45),
        );
        files = [TranscriptFile(key: 'polling', path: path)];
      });

      test(
        'when the rail rebuilds its summary, '
        'then no call runs: the poll runs no command of its own.',
        () async {
          final summary = await summarize(files, const CodexAdapter());

          expect(summary.runningCall, isNull);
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
