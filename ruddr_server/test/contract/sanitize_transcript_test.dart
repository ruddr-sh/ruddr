import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../tool/recordings_hold.dart';
import '../../tool/sanitize_transcript.dart' as sanitizer;

/// What the transcripts' sanitizer keeps of a live run's transcript for the
/// kits' readers (S189, S246; tool/sanitize_transcript.dart,
/// tool/recordings_hold.dart): whether a call's result is an error, which
/// tells a command you denied never ran.
void main() {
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
