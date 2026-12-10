import 'dart:convert';

import 'package:test/test.dart';

import 'support/ask_hook.dart';

/// The input of Claude's AskUserQuestion call asking "Should the button be
/// red or blue?".
const buttonColor = {
  'questions': [
    {
      'question': 'Should the button be red or blue?',
      'header': 'Button color',
      'options': [
        {
          'label': 'Red',
          'description': 'Warm, and it stands out.',
          'preview': '+-----+\n| Red |\n+-----+',
        },
        {'label': 'Blue', 'description': 'Calm.'},
      ],
      'multiSelect': false,
    },
  ],
};

/// The words the server gives the hook once it opened button-color/p1.
const opened =
    'The owner answers in Ruddr: your question is the decision '
    'button-color/p1, waiting in Needs you. Its answer comes typed into '
    'your chat, a line of a `<ruddr-watch>` message. Ask nothing again, '
    'neither in prose nor with AskUserQuestion.';

/// The CLI's denial of the call with [opened], as `ruddr hook ask` prints
/// it (S268).
final denial = jsonEncode({
  'hookSpecificOutput': {
    'hookEventName': 'PreToolUse',
    'permissionDecision': 'deny',
    'permissionDecisionReason': opened,
  },
});

/// Claude's PreToolUse hook on AskUserQuestion (S66; hooks/README.md), the
/// real `on-ask.sh` run through its settings entry, under a Mac's PATH, with
/// neither GNU's `date` nor jq: in an agent the server launched, with its
/// token, it sends its input, whole, as it came, to `ruddr hook ask`
/// (S268), and denies the call with what the CLI prints; with no token, or
/// a refusal, Claude shows its own dialog.
void main() {
  test(
    'Given Claude\'s settings for the agents the server launches, '
    'when their PreToolUse hooks are read, '
    'then AskUserQuestion\'s runs on-ask.sh from the launch\'s hooks folder, within a minute, beside the one on Artifact and the claude.ai Docs connector alone (L227, L376).',
    () async {
      final hook = await AskHook.withFakeCli(answer: denial);

      final entries = hook.preToolUseIn();

      expect(
        [for (final entry in entries) entry['matcher']],
        [
          'AskUserQuestion',
          'Artifact|mcp__claude_ai_Claude_Docs__.*',
        ],
      );
      expect(entries.where((entry) => entry['matcher'] == 'AskUserQuestion'), [
        {
          'matcher': 'AskUserQuestion',
          'hooks': [
            {
              'type': 'command',
              'command': r'"${RUDDR_HOOKS:-$COMMAND_HOOKS}"/on-ask.sh',
              'timeout': 60,
            },
          ],
        },
      ]);
    },
  );

  group(
    'Given the real AskUserQuestion hook in an agent the server launched with the token "tok-1", '
    'and a CLI that denies the call with the server\'s words, which open button-color/p1 for its question,',
    () {
      late AskHook hook;

      setUpAll(() async {
        hook = await AskHook.withFakeCli(answer: denial);
      });

      group(
        'when Claude runs it on a call asking "Should the button be red or blue?",',
        () {
          late AskHookRun run;

          setUpAll(() async {
            run = await hook.run(
              buttonColor,
              environment: {
                'RUDDR_AGENT': '1',
                'RUDDR_HOOKS': hook.hooks,
                'RUDDR_TOKEN': 'tok-1',
              },
            );
          });

          test(
            'then it sends its input, whole, as it came, to `ruddr hook ask`, once, with the chat\'s token.',
            () {
              expect(
                [
                  for (final call in run.calls)
                    [call.args, jsonDecode(call.input), call.token],
                ],
                [
                  [
                    ['hook', 'ask'],
                    {
                      'session_id': 's-1',
                      'hook_event_name': 'PreToolUse',
                      'tool_name': 'AskUserQuestion',
                      'tool_input': buttonColor,
                      'tool_use_id': 'toolu_1',
                    },
                    'tok-1',
                  ],
                ],
              );
            },
          );

          test(
            'then it denies the call with the server\'s words, as the CLI printed them, so Claude shows no dialog.',
            () {
              expect(run.exitCode, 0);
              expect(jsonDecode(run.stdout), {
                'hookSpecificOutput': {
                  'hookEventName': 'PreToolUse',
                  'permissionDecision': 'deny',
                  'permissionDecisionReason': opened,
                },
              });
            },
          );
        },
      );
    },
  );

  group(
    'Given the real AskUserQuestion hook in an agent the server launched with the token "tok-1", '
    'and a server that refuses its question, as it refuses a member\'s,',
    () {
      late AskHook hook;

      setUpAll(() async {
        hook = await AskHook.withFakeCli(
          answer:
              'refused: a member opens no decisions: ask your coordinator '
              '(ruddr agent send coordinator)',
          exitCode: 1,
        );
      });

      group(
        'when Claude runs it on a call asking "Should the button be red or blue?",',
        () {
          late AskHookRun run;

          setUpAll(() async {
            run = await hook.run(
              buttonColor,
              environment: {
                'RUDDR_AGENT': '1',
                'RUDDR_HOOKS': hook.hooks,
                'RUDDR_TOKEN': 'tok-1',
              },
            );
          });

          test(
            'then it prints no decision and exits 0, so Claude shows its own dialog.',
            () {
              expect(run.exitCode, 0);
              expect(run.stdout, isEmpty);
            },
          );

          test('then the refusal goes to its stderr.', () {
            expect(
              run.stderr,
              'refused: a member opens no decisions: ask your coordinator '
              '(ruddr agent send coordinator)',
            );
          });
        },
      );
    },
  );

  group(
    'Given the real AskUserQuestion hook in an agent the server launched with no token,',
    () {
      late AskHook hook;

      setUpAll(() async {
        hook = await AskHook.withFakeCli(answer: denial);
      });

      group(
        'when Claude runs it on a call asking "Should the button be red or blue?",',
        () {
          late AskHookRun run;

          setUpAll(() async {
            run = await hook.run(
              buttonColor,
              environment: {'RUDDR_AGENT': '1', 'RUDDR_HOOKS': hook.hooks},
            );
          });

          test('then it sends nothing to the server.', () {
            expect(run.calls, isEmpty);
          });

          test(
            'then it prints no decision and exits 0, so Claude shows its own dialog.',
            () {
              expect(run.exitCode, 0);
              expect(run.stdout, isEmpty);
            },
          );
        },
      );
    },
  );

  group(
    'Given the real AskUserQuestion hook in a Claude session the server didn\'t launch, '
    'which carries a token but no RUDDR_AGENT,',
    () {
      late AskHook hook;

      setUpAll(() async {
        hook = await AskHook.withFakeCli(answer: denial);
      });

      test(
        'when Claude runs it on a call asking "Should the button be red or blue?", '
        'then it sends nothing and prints no decision.',
        () async {
          final run = await hook.run(
            buttonColor,
            environment: {'RUDDR_HOOKS': hook.hooks, 'RUDDR_TOKEN': 'tok-1'},
          );

          expect([run.calls, run.stdout, run.exitCode], [isEmpty, isEmpty, 0]);
        },
      );
    },
  );
}
