import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import 'support/hook_run.dart';

/// hc's record of a status, as its OSC 7501 carries it.
String record(String state) => '\x1b]7501;state=$state:app=cursor\x07';

/// Cursor's hook input [name], as Cursor's kit recorded it (S276): a
/// turn's stop, `stop.json`; a shell command's as it's about to run,
/// `shell.json`, and once it ran, `shell-ran.json`; and a summary's as it
/// starts, `compact.json`.
Map<String, Object?> recorded(String name) =>
    Kit.named('cursor').json('hooks/$name');

/// Cursor reports no status to hc, so its hooks tell hc what it does
/// (S187; other-agents.md, What each agent offers): an OSC 7501 record in
/// its terminal, which its launch gives them in RUDDR_TTY, working from
/// your message through each tool, idle once its turn stops; and before a
/// summary, the label that gives its chat's role again (other-agents/p8 B).
/// They need neither jq nor GNU's `date` (S276): their lines and their
/// times, to the millisecond, are Node's, the one Cursor's CLI carries,
/// which they run by the full path its launch names, else by the agent's
/// own process, never by PATH.
void main() {
  group(
    'Given a Cursor agent Ruddr launched where neither jq nor GNU\'s `date` is, its terminal, the file of its lines and Cursor\'s Node by its full path given to its hooks, Cursor off their PATH,',
    () {
      late HookRun hooks;
      late Map<String, String> launched;

      setUp(() async {
        hooks = await HookRun.create(asOnAMac: true, cursor: true);
        launched = {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'cursor',
          'RUDDR_TTY': hooks.terminal,
          'RUDDR_CURSOR_HOOK_LINES': '${hooks.root}/chat.hooks.jsonl',
          'RUDDR_CURSOR_NODE': hooks.node,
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
        'when its hook runs as its turn stops at 2026-11-27 10:00:00.713 UTC, its input as Cursor recorded it, its generation 026deb8b-a0e9-4146-a4dd-f39300a06a3e on gpt-5.6-luna-low, its tokens 19560 in, 92 out, 9672 read from the cache and 9882 written to it, and naming your email,',
        () {
          late String answer;

          setUp(() async {
            answer = await hooks.run(
              'cursor/on-event.sh',
              arguments: ['stop'],
              environment: launched,
              now: 1795773600713,
              input: {
                ...recorded('stop.json'),
                'user_email': 'owner@example.com',
              },
            );
          });

          test('then its terminal tells hc it\'s idle.', () async {
            expect(await hooks.written(), record('idle'));
          });

          test(
            'then its lines tell what the turn ran on, then that it ended, with its model and its tokens, both at 10:00:00.713, and nothing else of its input.',
            () async {
              expect(
                await File('${hooks.root}/chat.hooks.jsonl').readAsString(),
                '{"type":"runsOn","id":"runsOn:026deb8b-a0e9-4146-a4dd-f39300a06a3e",'
                '"at":"2026-11-27T10:00:00.713Z","model":"gpt-5.6-luna-low"}\n'
                '{"type":"turnEnded","id":"stop:026deb8b-a0e9-4146-a4dd-f39300a06a3e",'
                '"at":"2026-11-27T10:00:00.713Z","model":"gpt-5.6-luna-low",'
                '"tokens":{"input":19560,"output":92,"cacheRead":9672,"cacheWrite":9882}}\n',
              );
            },
          );

          test('then it answers nothing of its own.', () {
            expect(answer.trim(), '{}');
          });
        },
      );

      test(
        'when its hook runs as its turn stops at 2026-11-27 10:00:00.713 UTC, its input one it can\'t read, '
        'then its lines tell that the turn ended, by its time, 10:00:00.713.',
        () async {
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['stop'],
            environment: launched,
            now: 1795773600713,
            text: 'not JSON',
          );

          expect(
            await File('${hooks.root}/chat.hooks.jsonl').readAsString(),
            '{"type":"turnEnded","id":"stop:2026-11-27T10:00:00.713Z",'
            '"at":"2026-11-27T10:00:00.713Z"}\n',
          );
        },
      );

      group(
        'when its hook runs before a summary, at 1795773600713 ms, 2026-11-27 10:00:00.713 UTC, its input as Cursor recorded it,',
        () {
          setUp(() async {
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['preCompact'],
              environment: launched,
              now: 1795773600713,
              input: recorded('compact.json'),
            );
          });

          test(
            'then its terminal is labelled with when it was summarized, to the millisecond.',
            () async {
              expect(await hooks.calls(), [
                ['hc', 'label', 't7', 'ruddr.summarized=1795773600713'],
              ]);
            },
          );

          test(
            'then its lines tell of the summary, at 10:00:00.713.',
            () async {
              expect(
                await File('${hooks.root}/chat.hooks.jsonl').readAsString(),
                '{"type":"compacted","id":"compacted:2026-11-27T10:00:00.713Z",'
                '"at":"2026-11-27T10:00:00.713Z"}\n',
              );
            },
          );

          test('then its terminal tells hc it\'s working.', () async {
            expect(await hooks.written(), record('working'));
          });
        },
      );

      group(
        'when its hooks run before a summary, then as its turn stops, its input as Cursor recorded it, on the clock as it is,',
        () {
          late DateTime started;
          late DateTime ended;
          late List<Map<String, Object?>> lines;

          setUp(() async {
            // To the millisecond, as the lines' times are.
            started = DateTime.fromMillisecondsSinceEpoch(
              DateTime.now().millisecondsSinceEpoch,
            );
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['preCompact'],
              environment: launched,
              now: null,
              input: recorded('compact.json'),
            );
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['stop'],
              environment: launched,
              now: null,
              input: recorded('stop.json'),
            );
            ended = DateTime.now();
            lines = [
              for (final line in await File(
                '${hooks.root}/chat.hooks.jsonl',
              ).readAsLines())
                (jsonDecode(line) as Map).cast(),
            ];
          });

          test(
            'then its lines tell the summary, then what the turn ran on, then its end, in that order.',
            () {
              expect(
                [for (final line in lines) line['type']],
                [
                  'compacted',
                  'runsOn',
                  'turnEnded',
                ],
              );
            },
          );

          test(
            'then each line\'s time is in UTC, to the millisecond, as `date -u +%Y-%m-%dT%H:%M:%S.%3NZ` writes it.',
            () {
              expect(
                [for (final line in lines) line['at']],
                everyElement(
                  matches(RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$')),
                ),
              );
            },
          );

          test(
            'then their times fall between when they started and when they ended, each no earlier than the one above it.',
            () {
              final times = [
                for (final line in lines) DateTime.parse(line['at']! as String),
              ];

              expect(times, [...times]..sort());
              expect(
                (times.first.isBefore(started), times.last.isAfter(ended)),
                (false, false),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a Cursor agent Ruddr launched before its launch named Cursor\'s Node to its hooks, where neither jq nor GNU\'s `date` is, its process Cursor\'s Node on the CLI beside it, guarded from its own user as Cursor guards itself, its terminal and the file of its lines given to its hooks, Cursor off their PATH,',
    () {
      late HookRun hooks;
      late Map<String, String> launched;

      setUp(() async {
        hooks = await HookRun.create(asOnAMac: true, cursor: true);
        final cursor = await hooks.startCursor();
        launched = {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'cursor',
          'RUDDR_TTY': hooks.terminal,
          'RUDDR_CURSOR_HOOK_LINES': '${hooks.root}/chat.hooks.jsonl',
          'RUDDR_CURSOR_PID': '${cursor.pid}',
          'HC_TERMINAL_ID': 't7',
        };
      });

      test(
        'when its hook runs as its turn stops at 2026-11-27 10:00:00.713 UTC, its input as Cursor recorded it, its generation 026deb8b-a0e9-4146-a4dd-f39300a06a3e on gpt-5.6-luna-low, '
        'then its lines tell what the turn ran on, then that it ended, with its model and its tokens, both at 10:00:00.713.',
        () async {
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['stop'],
            environment: launched,
            now: 1795773600713,
            input: recorded('stop.json'),
          );

          expect(
            await File('${hooks.root}/chat.hooks.jsonl').readAsString(),
            '{"type":"runsOn","id":"runsOn:026deb8b-a0e9-4146-a4dd-f39300a06a3e",'
            '"at":"2026-11-27T10:00:00.713Z","model":"gpt-5.6-luna-low"}\n'
            '{"type":"turnEnded","id":"stop:026deb8b-a0e9-4146-a4dd-f39300a06a3e",'
            '"at":"2026-11-27T10:00:00.713Z","model":"gpt-5.6-luna-low",'
            '"tokens":{"input":19560,"output":92,"cacheRead":9672,"cacheWrite":9882}}\n',
          );
        },
      );

      group(
        'when its hook runs before a summary, at 1795773600713 ms, 2026-11-27 10:00:00.713 UTC, its input as Cursor recorded it,',
        () {
          setUp(() async {
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['preCompact'],
              environment: launched,
              now: 1795773600713,
              input: recorded('compact.json'),
            );
          });

          test(
            'then its terminal is labelled with when it was summarized, to the millisecond.',
            () async {
              expect(await hooks.calls(), [
                ['hc', 'label', 't7', 'ruddr.summarized=1795773600713'],
              ]);
            },
          );

          test(
            'then its lines tell of the summary, at 10:00:00.713.',
            () async {
              expect(
                await File('${hooks.root}/chat.hooks.jsonl').readAsString(),
                '{"type":"compacted","id":"compacted:2026-11-27T10:00:00.713Z",'
                '"at":"2026-11-27T10:00:00.713Z"}\n',
              );
            },
          );
        },
      );
    },
    testOn: 'linux',
  );

  group(
    'Given a Cursor agent Ruddr launched where neither jq nor GNU\'s `date` is, its process this one, its terminal t7,',
    () {
      late HookRun hooks;
      late Map<String, String> launched;
      late String folder;

      setUp(() async {
        hooks = await HookRun.create(asOnAMac: true);
        launched = {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'cursor',
          'RUDDR_TTY': hooks.terminal,
          'RUDDR_CURSOR_PID': '$pid',
          'HC_TERMINAL_ID': 't7',
          'RUDDR_ALLOW_EVERY': '0',
        };
        folder = '${hooks.root}/ruddr-cursor.$pid';
        // Its watcher, which a command's hook starts, ends once no command
        // is on its way (mechanics only).
        addTearDown(() async {
          final commands = Directory('$folder/commands');
          if (commands.existsSync()) await commands.delete(recursive: true);
          await until(
            () => !Directory('$folder/watching').existsSync(),
            what: 'its watcher to end',
          );
        });
      });

      test(
        'when its hook runs as a shell command is about to run, its input as Cursor recorded it, '
        'then the agent has that command on its way, by its tool call\'s id, de90473b-2a2f-4665-81a9-5e33a9d64b63.',
        () async {
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['beforeShellExecution'],
            environment: launched,
            input: recorded('shell.json'),
          );

          expect(
            [
              for (final mark in Directory('$folder/commands').listSync())
                mark.uri.pathSegments.last,
            ],
            ['de90473b-2a2f-4665-81a9-5e33a9d64b63'],
          );
        },
      );

      test(
        'when its hooks run as a shell command is about to run and as it ends, its input as Cursor recorded it each time, '
        'then the agent has no command on its way.',
        () async {
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['beforeShellExecution'],
            environment: launched,
            input: recorded('shell.json'),
          );
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['afterShellExecution'],
            environment: launched,
            input: recorded('shell-ran.json'),
          );

          expect(Directory('$folder/commands').listSync(), isEmpty);
        },
      );
    },
  );
}
