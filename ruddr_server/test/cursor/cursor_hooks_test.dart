import 'dart:io';

import 'package:test/test.dart';

import 'support/hook_run.dart';

/// hc's record of a status, as its OSC 7501 carries it.
String record(String state) => '\x1b]7501;state=$state:app=cursor\x07';

/// Cursor reports no status to hc, so its hooks tell hc what it does
/// (S187; other-agents.md, What each agent offers): an OSC 7501 record in
/// its terminal, which its launch gives them in RUDDR_TTY, working from
/// your message through each tool, idle once its turn stops; and before a
/// summary, the label that gives its chat's role again (other-agents/p8 B).
void main() {
  group(
    'Given a Cursor agent Ruddr launched, its terminal and the file of its lines given to its hooks,',
    () {
      late HookRun hooks;
      late Map<String, String> launched;

      setUp(() async {
        hooks = await HookRun.create();
        launched = {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'cursor',
          'RUDDR_TTY': hooks.terminal,
          'RUDDR_CURSOR_HOOK_LINES': '${hooks.root}/chat.hooks.jsonl',
          'HC_TERMINAL_ID': 't7',
        };
      });

      group('when its hook runs as you send it a message,', () {
        late String answer;

        setUp(() async {
          answer = await hooks.run(
            'cursor/on-event.sh',
            arguments: ['beforeSubmitPrompt'],
            environment: launched,
          );
        });

        test('then its terminal tells hc it\'s working.', () async {
          expect(await hooks.written(), record('working'));
        });

        test('then it lets your message go on.', () {
          expect(answer.trim(), '{"continue":true}');
        });
      });

      test(
        'when its hook runs as a tool is called, '
        'then its terminal tells hc it\'s working.',
        () async {
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['preToolUse'],
            environment: launched,
          );

          expect(await hooks.written(), record('working'));
        },
      );

      group(
        'when its hook runs as its turn stops at 2026-11-27 10:00 UTC, its generation g1 on gpt-5.6-luna-low, its tokens 38417 in, 138 out, 37957 read from the cache and 448 written to it, its input naming your email,',
        () {
          late String answer;

          setUp(() async {
            answer = await hooks.run(
              'cursor/on-event.sh',
              arguments: ['stop'],
              environment: launched,
              at: '2026-11-27T10:00:00.000Z',
              input: {
                'conversation_id': 'c0ffee00-0000-4000-8000-000000000008',
                'generation_id': 'g1',
                'model': 'gpt-5.6-luna-low',
                'status': 'completed',
                'loop_count': 0,
                'input_tokens': 38417,
                'output_tokens': 138,
                'cache_read_tokens': 37957,
                'cache_write_tokens': 448,
                'user_email': 'owner@example.com',
              },
            );
          });

          test('then its terminal tells hc it\'s idle.', () async {
            expect(await hooks.written(), record('idle'));
          });

          test(
            'then its lines tell what the turn ran on, then that it ended, with its model and its tokens, both at 10:00, and nothing else of its input.',
            () async {
              expect(
                await File('${hooks.root}/chat.hooks.jsonl').readAsString(),
                '{"type":"runsOn","id":"runsOn:g1","at":"2026-11-27T10:00:00.000Z",'
                '"model":"gpt-5.6-luna-low"}\n'
                '{"type":"turnEnded","id":"stop:g1","at":"2026-11-27T10:00:00.000Z",'
                '"model":"gpt-5.6-luna-low","tokens":{"input":38417,"output":138,'
                '"cacheRead":37957,"cacheWrite":448}}\n',
              );
            },
          );

          test('then it answers nothing of its own.', () {
            expect(answer.trim(), '{}');
          });
        },
      );

      group(
        'when its hook runs before a summary, at 1795764626713 ms, 2026-11-27 10:00 UTC,',
        () {
          setUp(() async {
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['preCompact'],
              environment: launched,
              now: 1795764626713,
              at: '2026-11-27T10:00:00.000Z',
            );
          });

          test(
            'then its terminal is labelled with when it was summarized.',
            () async {
              expect(await hooks.calls(), [
                ['hc', 'label', 't7', 'ruddr.summarized=1795764626713'],
              ]);
            },
          );

          test(
            'then its lines tell of the summary, at 10:00.',
            () async {
              expect(
                await File('${hooks.root}/chat.hooks.jsonl').readAsString(),
                '{"type":"compacted","id":"compacted:2026-11-27T10:00:00.000Z",'
                '"at":"2026-11-27T10:00:00.000Z"}\n',
              );
            },
          );

          test('then its terminal tells hc it\'s working.', () async {
            expect(await hooks.written(), record('working'));
          });
        },
      );
    },
  );
}
