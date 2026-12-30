import 'package:test/test.dart';

import 'support/status_lines.dart';

/// The names a status line of Claude's holds that no reader knows are told
/// once (S848), however often it's drawn: its fields, its usage
/// windows, and the model's id where it names none.
void main() {
  group('Given the status lines the server takes, none yet from terminal t7,', () {
    late StatusLineWorld world;

    setUp(() {
      world = StatusLineWorld();
    });

    test(
      'when a line with the new field "mood" and the new usage window "thirty_day" is drawn twice, '
      'then each is told once.',
      () async {
        final line = {
          'session_id': 's-1',
          'model': {'id': 'claude-haiku-5-5'},
          'mood': 'calm',
          'rate_limits': {
            'five_hour': {'used_percentage': 12, 'resets_at': 1794830400},
            'thirty_day': {'used_percentage': 40, 'resets_at': 1795132800},
          },
        };
        await world.take(line, at: 1000, terminal: 't7');
        await world.take(line, at: 1001, terminal: 't7');

        expect(world.unread, [
          'claude 9.9.1: status line mood is new to Ruddr',
          'claude 9.9.1: usage window thirty_day is new to Ruddr',
        ]);
      },
    );

    test(
      'when a line names its model by "slug" alone, '
      'then the id it lacks is told.',
      () async {
        await world.take(
          {
            'session_id': 's-1',
            'model': {'slug': 'claude-haiku-5-5'},
          },
          at: 1000,
          terminal: 't7',
        );

        expect(world.unread, [
          'claude 9.9.1: status line without model.id is new to Ruddr',
        ]);
      },
    );

    test(
      'when a line with the fields Claude Code 2.1.358 is documented to send is drawn, '
      'then nothing is told.',
      () async {
        await world.take(
          {
            'cwd': '/work',
            'session_id': 's-1',
            'session_name': 'Atlas',
            'prompt_id': 'p-1',
            'transcript_path': '/work/s-1.jsonl',
            'model': {'id': 'claude-haiku-5-5', 'display_name': 'Haiku 5.5'},
            'workspace': {'current_dir': '/work'},
            'version': '2.1.358',
            'output_style': {'name': 'default'},
            'cost': {'total_duration_ms': 45000},
            'context_window': {'used_percentage': 8},
            'exceeds_200k_tokens': false,
            'prompt_cache': {'warm': true},
            'fast_mode': false,
            'effort': {'level': 'high'},
            'thinking': {'enabled': true},
            'rate_limits': {
              'five_hour': {'used_percentage': 12, 'resets_at': 1794830400},
              'seven_day': {'used_percentage': 36, 'resets_at': 1795132800},
              'spend_limit': {'used_percentage': 6, 'resets_at': 1795132800},
            },
            'vim': {'mode': 'NORMAL'},
            'agent': {'name': 'reviewer'},
            'pr': {'number': 7},
            'worktree': {'name': 'harbor'},
          },
          at: 1000,
          terminal: 't7',
        );

        expect(world.unread, isEmpty);
      },
    );
  });
}
