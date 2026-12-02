import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../cursor/support/hook_run.dart';

/// The hooks call hc and the agents' CLI by the full paths each launch
/// gives them, `RUDDR_HC` and `RUDDR_CLI` (S267; platform.md, What every
/// machine needs), never through PATH: here neither is on the hooks' PATH,
/// so only the path given reaches each. An agent launched before S267,
/// given no path, whose PATH has no CLI, reaches the one the install puts
/// in `~/.local/bin` (S268), which its status line needs.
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
        'when its SessionStart hook runs for session "s267", its transcript /work/s267.jsonl, '
        'then its terminal is labelled with that session through the hc given.',
        () async {
          final input = {
            'session_id': 's267',
            'transcript_path': '/work/s267.jsonl',
            'cwd': '/work',
            'hook_event_name': 'SessionStart',
            'source': 'startup',
          };

          await hooks.run(
            'on-session-start.sh',
            environment: claude,
            input: input,
          );

          expect(await hooks.calls(), [
            [
              'hc',
              'label',
              't8',
              'ruddr.s.s267=${jsonEncode(input)}',
              'ruddr.started=s267',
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
            ['ruddr', 'hook', 'ask'],
          ]);
        },
      );
    },
  );

  group(
    'Given a Claude agent Ruddr launched before S267 with the token "tok-s268", in hc terminal t8, its launch giving no CLI\'s path, no ruddr on its PATH, and the CLI where the install puts it, in ~/.local/bin,',
    () {
      late HookRun hooks;
      late Map<String, String> claude;

      setUp(() async {
        hooks = await HookRun.create(commandsOnPath: false);
        await Link(
          '${hooks.root}/home/.local/bin/ruddr',
        ).create(hooks.cli, recursive: true);
        claude = {
          'RUDDR_AGENT': '1',
          'RUDDR_TOKEN': 'tok-s268',
          'HC_TERMINAL_ID': 't8',
        };
      });

      test(
        'when Claude runs its status line, '
        'then it hands the line to the CLI in ~/.local/bin.',
        () async {
          await hooks.run(
            'statusline.sh',
            environment: claude,
            input: {
              'model': {'id': 'claude-haiku-5-5'},
            },
          );

          expect(await hooks.calls(), [
            ['ruddr', 'hook', 'statusline'],
          ]);
        },
      );

      test(
        'when its AskUserQuestion hook runs, '
        'then it asks Ruddr for a decision through the CLI in ~/.local/bin.',
        () async {
          await hooks.run(
            'on-ask.sh',
            environment: claude,
            input: {
              'hook_event_name': 'PreToolUse',
              'tool_name': 'AskUserQuestion',
              'tool_input': {
                'questions': [
                  {'question': 'Which way?'},
                ],
              },
            },
          );

          expect(await hooks.calls(), [
            ['ruddr', 'hook', 'ask'],
          ]);
        },
      );
    },
  );
}
