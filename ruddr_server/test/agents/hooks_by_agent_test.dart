import 'package:test/test.dart';

import '../support/hook_run.dart';

/// Each of Ruddr's hooks acts only in the agent it is for (S187): a hook
/// in an agent it isn't for reads its input and does nothing. Claude and
/// Codex name no agent in RUDDR_AGENT_KIND, so the agents launched before
/// it came run their hooks as before; Antigravity's launch names it
/// `antigravity` (S259).
void main() {
  group(
    'Given an Antigravity agent Ruddr launched, with its chat\'s token, in hc terminal t7,',
    () {
      late HookRun hooks;
      late Map<String, String> antigravity;

      setUp(() async {
        hooks = await HookRun.create();
        antigravity = {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'antigravity',
          'RUDDR_TOKEN': 'token-of-chat-31',
          'RUDDR_HOOKS': '${hooks.root}/hooks',
          'RUDDR_APPROVAL_TIMEOUT': '0',
          'HC_TERMINAL_ID': 't7',
        };
      });

      test(
        'when Claude\'s session-start hook runs as a session starts, '
        'then its terminal is labelled with nothing.',
        () async {
          await hooks.run(
            'on-session-start.sh',
            environment: antigravity,
            input: {
              'session_id': 'c0ffee00-0000-4000-8000-000000000004',
              'transcript_path':
                  '/home/u/.gemini/antigravity-cli/brain/c0ffee00.jsonl',
              'source': 'startup',
            },
          );

          expect(await hooks.calls(), isEmpty);
        },
      );

      test(
        'when Claude\'s permission hook runs as ls asks to run, '
        'then it asks the chat nothing.',
        () async {
          await hooks.run(
            'on-permission.sh',
            environment: antigravity,
            input: {
              'tool_name': 'Bash',
              'tool_input': {'command': 'ls'},
            },
          );

          expect(await hooks.calls(), isEmpty);
        },
      );

      group('when Claude\'s question hook runs as it asks you a question,', () {
        late String answer;

        setUp(() async {
          answer = await hooks.run(
            'on-ask.sh',
            environment: antigravity,
            input: {
              'tool_name': 'AskUserQuestion',
              'tool_input': {
                'questions': [
                  {'question': 'Which parser?'},
                ],
              },
            },
          );
        });

        test('then it opens no decision.', () async {
          expect(await hooks.calls(), isEmpty);
        });

        test('then it answers nothing.', () {
          expect(answer, isEmpty);
        });
      });

      test(
        'when Claude\'s artifact hook runs as its session publishes its first artifact, '
        'then it answers nothing.',
        () async {
          final answer = await hooks.run(
            'on-artifact.sh',
            environment: antigravity,
            input: {
              'tool_name': 'Artifact',
              'session_id': 'c0ffee00-0000-4000-8000-000000000004',
              'tool_input': {'action': 'publish'},
            },
          );

          expect(answer, isEmpty);
        },
      );

      test(
        'when Claude\'s artifact hook runs as its session makes its first doc through the claude.ai Docs connector, '
        'then it answers nothing (L376).',
        () async {
          final answer = await hooks.run(
            'on-artifact.sh',
            environment: antigravity,
            input: {
              'tool_name': 'mcp__claude_ai_Claude_Docs__batch',
              'session_id': 'c0ffee00-0000-4000-8000-000000000004',
              'tool_input': {
                'batch': <Object?>[],
                'container': {
                  'kind': 'project',
                  'create': {'name': 'Made-up article'},
                },
              },
            },
          );

          expect(answer, isEmpty);
        },
      );

      test(
        'when Claude\'s status line runs on a reading of its model, '
        'then it labels nothing itself, and hands the line to the CLI\'s status line.',
        () async {
          await hooks.run(
            'statusline.sh',
            environment: antigravity,
            input: {
              'model': {'id': 'claude-opus-5-5'},
              'effort': {'level': 'high'},
            },
            now: 1795764626,
          );

          expect(await hooks.calls(), [
            ['ruddr', 'hook', 'statusline'],
          ]);
        },
      );
    },
  );
}
