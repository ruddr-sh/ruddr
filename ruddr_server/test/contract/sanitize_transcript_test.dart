import 'dart:convert';

import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../../tool/recordings_hold.dart';
import '../../tool/sanitize_transcript.dart' as sanitizer;
import '../grok/support/grok_mirrors.dart' show grokRunsOn;

/// What the transcripts' sanitizer keeps of a live run's transcript for the
/// kits' readers (S189, S246; tool/sanitize_transcript.dart,
/// tool/recordings_hold.dart): whether a call's result is an error, which
/// tells a command you denied never ran; and the window a Grok session
/// runs with (S348).
void main() {
  test(
    'Given Grok\'s reader\'s line that its session runs gpt-6-luna with a 272k context, '
    'when the sanitizer keeps it for a kit, '
    'then the adapter reads a window of 272,000 tokens from what it kept.',
    () {
      final kept = sanitizer.sanitizeLine(
        AgentKind.grok,
        grokRunsOn('gpt-6-luna', context: '272k'),
      );

      final entry = adapterFor(AgentKind.grok).parse(kept) as WindowEntry;
      expect(entry.window, 272000);
    },
  );

  test(
    'Given Codex\'s line that its patch moved /work/a.txt to /work/b.txt and went in, with the patch\'s diff and its output, '
    'when the sanitizer keeps it for a kit, '
    'then it keeps the change\'s kind, where the file went and the item\'s status, and nothing of what the patch wrote (S369).',
    () {
      final kept = sanitizer.sanitizeLine(
        AgentKind.codex,
        jsonEncode({
          'timestamp': '2026-12-07T22:40:15.662Z',
          'type': 'event_msg',
          'payload': {
            'type': 'item_completed',
            'item': {
              'type': 'FileChange',
              'id': 'exec-1',
              'changes': {
                '/work/a.txt': {
                  'type': 'update',
                  'unified_diff': '@@ -1 +1 @@\n-one\n+one\n',
                  'move_path': '/work/b.txt',
                },
              },
              'status': 'completed',
              'stdout':
                  'Success. Updated the following files:\nM /work/b.txt\n',
              'stderr': '',
            },
          },
        }),
      );

      expect((jsonDecode(kept) as Map)['payload'], {
        'type': 'item_completed',
        'item': {
          'type': 'FileChange',
          'id': 'exec-1',
          'changes': {
            '/work/a.txt': {'type': 'update', 'move_path': '/work/b.txt'},
          },
          'status': 'completed',
        },
      });
    },
  );

  /// Claude's line asking its Bash tool to run [command], as its call [id].
  String bashCall(String id, String command) => jsonEncode({
    'type': 'assistant',
    'uuid': 'call-$id',
    'timestamp': '2026-11-30T12:00:00.000Z',
    'message': {
      'id': 'msg_$id',
      'role': 'assistant',
      'stop_reason': 'tool_use',
      'content': [
        {
          'type': 'tool_use',
          'id': id,
          'name': 'Bash',
          'input': {'command': command},
        },
      ],
    },
  });

  /// Claude's line giving its call [id] the result [text], an error as
  /// [error] says.
  String result(String id, String text, {required bool error}) => jsonEncode({
    'type': 'user',
    'uuid': 'result-$id',
    'timestamp': '2026-11-30T12:00:01.000Z',
    'message': {
      'role': 'user',
      'content': [
        {
          'type': 'tool_result',
          'tool_use_id': id,
          'content': text,
          'is_error': error,
        },
      ],
    },
  });

  group(
    'Given a Claude transcript whose Bash call ran "touch notes.txt", '
    'and whose next call, "touch denied.txt", you denied with "Leave that file alone.", its result an error,',
    () {
      late List<String> lines;

      setUpAll(() {
        lines = [
          bashCall('toolu_allowed', 'touch notes.txt'),
          result(
            'toolu_allowed',
            '(Bash completed with no output)',
            error: false,
          ),
          bashCall('toolu_denied', 'touch denied.txt'),
          result('toolu_denied', 'Leave that file alone.', error: true),
        ];
      });

      test(
        'when the sanitizer makes it a fixture and its commands are read, '
        'then it ran "touch notes.txt" alone.',
        () {
          final held = commandsHeld('claude-code', [
            for (final line in lines)
              sanitizer.sanitizeLine(AgentKind.claude, line),
          ]);

          expect(held.ran, ['touch notes.txt']);
        },
      );
    },
  );
}
