import 'package:test/test.dart';

import '../cursor/support/hook_run.dart';

/// The hooks call hc and the agents' CLI by the full paths each launch
/// gives them, `RUDDR_HC` and `RUDDR_CLI` (S267; platform.md, What every
/// machine needs), never through PATH: here neither is on the hooks' PATH,
/// so only the path given reaches each.
void main() {
  group(
    'Given a Claude agent Ruddr launched with the token "tok-s267", in hc terminal t8, its launch giving hc\'s and the CLI\'s full paths, neither of them on its PATH,',
    () {
      late HookRun hooks;
      late Map<String, String> claude;

      setUp(() async {
        hooks = await HookRun.create(commandsOnPath: false);
        claude = {
          'RUDDR_AGENT': '1',
          'RUDDR_TOKEN': 'tok-s267',
          'HC_TERMINAL_ID': 't8',
          'RUDDR_HC': hooks.hc,
          'RUDDR_CLI': hooks.cli,
        };
      });

      test(
        'when its SessionStart hook runs for session "s267", its transcript /work/s267.jsonl, at 1795827990941, '
        'then its terminal is labelled with that session through the hc given.',
        () async {
          await hooks.run(
            'on-session-start.sh',
            environment: claude,
            now: 1795827990941,
            input: {
              'session_id': 's267',
              'transcript_path': '/work/s267.jsonl',
              'cwd': '/work',
              'hook_event_name': 'SessionStart',
              'source': 'startup',
            },
          );

          expect(await hooks.calls(), [
            [
              'hc',
              'label',
              't8',
              'ruddr.session=s267',
              'ruddr.transcript=/work/s267.jsonl',
              'ruddr.source=startup',
              'ruddr.s.s267='
                  '{"path":"/work/s267.jsonl","source":"startup","at":1795827990941}',
            ],
          ]);
        },
      );

      test(
        'when its AskUserQuestion hook runs, '
        'then it asks Ruddr for a decision through the CLI given.',
        () async {
          await hooks.run(
            'on-ask.sh',
            environment: claude,
            input: {
              'hook_event_name': 'PreToolUse',
              'tool_name': 'AskUserQuestion',
              'tool_input': {
                'questions': [
                  {
                    'question': 'Which way?',
                    'header': 'Way',
                    'options': [
                      {'label': 'Left', 'description': 'The left one.'},
                      {'label': 'Right', 'description': 'The right one.'},
                    ],
                    'multiSelect': false,
                  },
                ],
              },
            },
          );

          expect(await hooks.calls(), [
            ['ruddr', 'decision', 'ask'],
          ]);
        },
      );
    },
  );
}
