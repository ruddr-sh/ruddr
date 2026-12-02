import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/cursor/cursor_reader.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/cursor_kit.dart';
import 'support/cursor_launch.dart';
import 'support/hook_run.dart';

/// hc's record of a status, as its OSC 7501 carries it.
String record(String state) => '\x1b]7501;state=$state:app=cursor\x07';

/// Cursor's launch (S187; `hooks/cursor/launch.sh`): a new chat is one
/// whose id the launch makes and Cursor resumes, so its id is known before
/// it starts; its terminal is labelled with the chat's transcript, the
/// file its reader follows its store into, as a Claude session's hook
/// labels its own; its hooks get its terminal, where they report its
/// status, and the file of their lines, which its reader puts into the
/// transcript; before Cursor starts, a resume's transcript is caught up
/// and the model its launch names is written there; its first title makes
/// it ready; and a logged-out Cursor ends its turn on the login and starts
/// once its login's file changes.
void main() {
  group(
    'Given Cursor launched for a new chat where neither jq nor GNU\'s `date` is, its title coming as it starts,',
    () {
      late CursorLaunch launch;

      setUpAll(() async {
        launch = await CursorLaunch.create();
        await launch.playEvents(
          hcEvents('t7', [
            ('foreground', null),
            ('title', {'title': 'Cursor Agent'}),
          ]),
        );
      });

      group(
        'when its launch runs on the model gpt-5.6-luna-low, at 1795764626713 ms, 2026-11-27 07:30:26.713 UTC,',
        () {
          late String chat;

          setUpAll(() async {
            await launch.run([
              '--trust',
              '--model',
              'gpt-5.6-luna-low',
            ], now: 1795764626713);
            chat = launch.labels()['ruddr.session']!;
            await until(() => launch.written().isNotEmpty);
            await until(() => launch.follower().isNotEmpty);
          });

          test('then its chat\'s id is a new UUID.', () {
            expect(
              chat,
              matches(
                RegExp(
                  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
                ),
              ),
            );
          });

          test(
            'then Cursor runs its arguments, resuming the chat by that id.',
            () async {
              expect(await launch.argv(), [
                '--trust',
                '--model',
                'gpt-5.6-luna-low',
                '--resume',
                chat,
              ]);
            },
          );

          test(
            'then its terminal is labelled with the chat\'s transcript, under its state folder, as a new session.',
            () {
              final transcript = '${launch.state}/ruddr/cursor/$chat.jsonl';
              final labels = launch.labels();

              expect(
                {
                  'ruddr.session': labels['ruddr.session'],
                  'ruddr.transcript': labels['ruddr.transcript'],
                  'ruddr.source': labels['ruddr.source'],
                  'ruddr.s.$chat': jsonDecode(labels['ruddr.s.$chat']!),
                },
                {
                  'ruddr.session': chat,
                  'ruddr.transcript': transcript,
                  'ruddr.source': 'startup',
                  'ruddr.s.$chat': {
                    'path': transcript,
                    'source': 'startup',
                    'at': 1795764626713,
                  },
                },
              );
            },
          );

          test('then its terminal tells hc it\'s idle, once.', () {
            expect(launch.written(), record('idle'));
          });

          test(
            'then its reader follows the chat, in the chats Cursor keeps under your config folder, into its transcript, with its hooks\' lines, while Cursor runs.',
            () {
              final follower = launch.follower();

              expect(follower.first, '--no-warnings');
              expect(follower[1], endsWith('/cursor/reader.mjs'));
              expect(follower.sublist(2, 11), [
                chat,
                '--chats',
                '${launch.root}/config/cursor/chats',
                '--follow',
                '--into',
                '${launch.state}/ruddr/cursor/$chat.jsonl',
                '--hook-lines',
                '${launch.state}/ruddr/cursor/$chat.hooks.jsonl',
                '--while',
              ]);
              expect(follower.sublist(11), [matches(RegExp(r'^\d+$'))]);
            },
          );

          test(
            'then its transcript tells it runs on gpt-5.6-luna-low from its launch, at 07:30:26.713, as Cursor starts.',
            () {
              expect(launch.linesOf(launch.startedWith), [
                {
                  'type': 'runsOn',
                  'id': 'launch:2026-11-27T07:30:26.713Z',
                  'at': '2026-11-27T07:30:26.713Z',
                  'model': 'gpt-5.6-luna-low',
                },
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given Cursor launched to resume chat c0ffee00-0000-4000-8000-000000000002,',
    () {
      late CursorLaunch launch;

      setUpAll(() async {
        launch = await CursorLaunch.create();
      });

      group('when its launch runs,', () {
        setUpAll(() async {
          await launch.run([
            '--resume',
            'c0ffee00-0000-4000-8000-000000000002',
          ]);
        });

        test('then Cursor resumes it.', () async {
          expect(await launch.argv(), [
            '--resume',
            'c0ffee00-0000-4000-8000-000000000002',
          ]);
        });

        test(
          'then its terminal is labelled with its transcript, as a resume.',
          () {
            final labels = launch.labels();

            expect(
              (labels['ruddr.session'], labels['ruddr.source']),
              (
                'c0ffee00-0000-4000-8000-000000000002',
                'resume',
              ),
            );
          },
        );

        test('then its hooks get its terminal.', () async {
          expect(await launch.hooksTerminal(), launch.terminal);
        });

        test(
          'then its hooks get the file of their lines, beside its transcript.',
          () async {
            expect(
              await launch.hooksLines(),
              '${launch.state}/ruddr/cursor/c0ffee00-0000-4000-8000-000000000002.hooks.jsonl',
            );
          },
        );

        test(
          'then its hooks get the Node beside Cursor\'s CLI, by its full path.',
          () async {
            expect(await launch.hooksNode(), '${launch.root}/bin/node');
          },
        );

        test(
          'then its transcript names no model as Cursor starts, as its launch names none.',
          () {
            expect(launch.linesOf(launch.startedWith), isEmpty);
          },
        );
      });
    },
  );

  group(
    'Given chat c0ffee00-0000-4000-8000-000000000009 whose transcript ends on its last turn\'s stop on gpt-5.6-luna-low, and a follower that reads nothing,',
    () {
      const chat = 'c0ffee00-0000-4000-8000-000000000009';
      late CursorLaunch launch;

      setUpAll(() async {
        launch = await CursorLaunch.create();
        final transcript = File('${launch.state}/ruddr/cursor/$chat.jsonl');
        await transcript.create(recursive: true);
        await transcript.writeAsString(
          '${jsonEncode({'type': 'runsOn', 'id': 'runsOn:g1', 'at': '2026-11-27T09:00:00.000Z', 'model': 'gpt-5.6-luna-low'})}\n'
          '${jsonEncode({'type': 'turnEnded', 'id': 'stop:g1', 'at': '2026-11-27T09:00:00.000Z'})}\n',
        );
      });

      group('when its relaunch on your pick of Sol at medium launches,', () {
        late LaunchChoices read;

        setUpAll(() async {
          await launch.run(['--model', 'gpt-5.6-sol-medium', '--resume', chat]);
          read = await launchNamedIn(AgentKind.cursor, launch.startedWith);
        });

        test(
          'then what its transcript names it runs on as Cursor starts, as a pause\'s handover reads it, is Sol at medium.',
          () {
            expect((read.model, read.effort), ('gpt-5.6-sol', 'medium'));
          },
        );
      });
    },
  );

  group(
    'Given chat 68a35624-2617-4e47-a035-4206b7f87302 as its first turn left it, its transcript holding that turn\'s lines alone, and its stop at 10:00 on gpt-5.6-luna-low told in its hooks\' lines alone, as its follower ended with its terminal before it gave it,',
    () {
      const chat = '68a35624-2617-4e47-a035-4206b7f87302';
      late CursorLaunch launch;

      setUpAll(() async {
        launch = await CursorLaunch.create(reads: true);
        final chats = await chatsAt('turn', chat);
        await Directory(launch.chats).create(recursive: true);
        await Process.run('cp', ['-r', '$chats/turn', launch.chats]);
        final transcript = '${launch.state}/ruddr/cursor/$chat.jsonl';
        await File(transcript).create(recursive: true);
        await Process.run(cursorNode(), [
          '--no-warnings',
          CursorReader.scriptHere(),
          chat,
          '--chats',
          launch.chats,
          '--into',
          transcript,
        ]);
        final hooks = await HookRun.create(cursor: true);
        await hooks.run(
          'cursor/on-event.sh',
          arguments: ['stop'],
          environment: {
            'RUDDR_AGENT': '1',
            'RUDDR_AGENT_KIND': 'cursor',
            'RUDDR_CURSOR_HOOK_LINES':
                '${launch.state}/ruddr/cursor/$chat.hooks.jsonl',
            'RUDDR_CURSOR_NODE': hooks.node,
          },
          input: {'generation_id': 'g1', 'model': 'gpt-5.6-luna-low'},
          // 2026-11-27 10:00 UTC.
          now: 1795773600000,
        );
      });

      group(
        'when its relaunch on your pick of Sol at medium launches, at 10:05,',
        () {
          setUpAll(() async {
            await launch.run([
              '--model',
              'gpt-5.6-sol-medium',
              '--resume',
              chat,
              // 2026-11-27 10:05 UTC.
            ], now: 1795773900000);
          });

          test(
            'then its transcript as Cursor starts holds the turn, its stop\'s lines, then the launch\'s model.',
            () {
              expect(
                [
                  for (final line in launch.linesOf(launch.startedWith))
                    switch (line) {
                      {'type': 'runsOn' || 'turnEnded', 'id': final id} =>
                        '${(line as Map)['type']} $id',
                      {'type': final type} => '$type',
                      _ => '$line',
                    },
                ],
                [
                  'title',
                  'runsOn runsOn',
                  'userText',
                  'toolCall',
                  'toolResult',
                  'assistantText',
                  'runsOn runsOn:g1',
                  'turnEnded stop:g1',
                  'runsOn launch:2026-11-27T10:05:00.000Z',
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given Cursor logged out, launched to resume chat c0ffee00-0000-4000-8000-000000000005, at 2026-11-27 10:00 UTC, where neither jq nor GNU\'s `date` is,',
    () {
      late CursorLaunch launch;

      setUpAll(() async {
        launch = await CursorLaunch.create();
        await launch.logOut();
      });

      group('when its launch runs,', () {
        setUpAll(() async {
          final process = await launch.start(
            ['--resume', 'c0ffee00-0000-4000-8000-000000000005'],
            // 2026-11-27 10:00 UTC.
            now: 1795773600000,
          );
          addTearDown(process.kill);
          await until(() => launch.written().isNotEmpty);
        });

        test('then its transcript ends its turn on the login, at 10:00.', () {
          expect(
            launch.linesOf(
              '${launch.state}/ruddr/cursor/c0ffee00-0000-4000-8000-000000000005.jsonl',
            ),
            [
              {
                'type': 'turnEnded',
                'id': 'login:2026-11-27T10:00:00.000Z',
                'at': '2026-11-27T10:00:00.000Z',
                'failure': 'login',
              },
            ],
          );
        });

        test('then its terminal tells hc it\'s in error.', () {
          expect(launch.written(), record('error'));
        });

        test('then Cursor hasn\'t started.', () {
          expect(launch.started, isFalse);
        });
      });
    },
  );

  group(
    'Given Cursor logged out, its launch to resume chat c0ffee00-0000-4000-8000-000000000006 waiting on the login,',
    () {
      late CursorLaunch launch;
      late Process process;

      setUpAll(() async {
        launch = await CursorLaunch.create();
        await launch.logOut();
        process = await launch.start([
          '--resume',
          'c0ffee00-0000-4000-8000-000000000006',
        ]);
        addTearDown(process.kill);
        await until(() => launch.written().isNotEmpty);
      });

      group('when its login\'s file is written as you log in,', () {
        setUpAll(() async {
          await launch.login.create(recursive: true);
          await launch.login.writeAsString('{"accessToken": "a-token"}');
          await process.exitCode.timeout(hangAfter);
        });

        test('then its terminal tells hc it\'s working, after its error.', () {
          expect(launch.written(), '${record('error')}${record('working')}');
        });

        test('then Cursor resumes the chat.', () async {
          expect(await launch.argv(), [
            '--resume',
            'c0ffee00-0000-4000-8000-000000000006',
          ]);
        });
      });
    },
  );
}
