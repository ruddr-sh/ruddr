import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/hook_run.dart';

/// hc's record of a status, as its OSC 7501 carries it.
String record(String state) => '\x1b]7501;state=$state:app=cursor\x07';

/// hc's record of a permission Cursor is blocked on, its message
/// [message] in base64, as its OSC 7501 carries it.
String blockedOn(String message) =>
    '\x1b]7501;state=blocked:kind=permission:'
    'msg=${base64.encode(utf8.encode(message))}:app=cursor\x07';

/// Cursor's screen as it asks to run [command], its agent's [words] above,
/// laid out as S187's probes saw it (their commands and allowlist's line
/// made this test's).
String askingToRun(String command, {String words = 'Clean up.'}) =>
    '''
  $words

  \$ $command Waiting for approval...

────────────────────────────────────────────────
 \$  $command in .

 Run this command?
 Not in allowlist: ${command.split(' ').first}
  → Run (once) (y)
    Add Shell(${command.split(' ').first}) to allowlist? (tab)
    Run Everything (shift+tab)
    Skip & tell the agent what to do instead (esc or n)
''';

/// Cursor's screen once you answered it, the command run.
const answered = '''
  Clean up.

  \$ rm -rf build 12ms

────────────────────────────────────────────────
  → Add a follow-up
''';

/// The watcher of the agent whose folder is [folder], in [hooks], its
/// process this test's, its terminal t7, reading its screen with no wait
/// between reads; it ends as its commands do (mechanics only).
Future<String> watcherOf(HookRun hooks, String folder) => hooks.run(
  'cursor/allow.sh',
  arguments: ['$pid', folder],
  environment: {
    'HC_TERMINAL_ID': 't7',
    'RUDDR_TTY': hooks.terminal,
    'RUDDR_ALLOW_EVERY': '0',
  },
);

/// What Ruddr launches a Cursor agent with in [hooks], for its hooks: its
/// process this test's, its terminal t7, its watcher reading its screen
/// with no wait between reads (mechanics only).
Map<String, String> launchedIn(HookRun hooks) => {
  'RUDDR_AGENT': '1',
  'RUDDR_AGENT_KIND': 'cursor',
  'RUDDR_TTY': hooks.terminal,
  'RUDDR_CURSOR_PID': '$pid',
  'HC_TERMINAL_ID': 't7',
  'RUDDR_ALLOW_EVERY': '0',
};

/// The agent folder [folder] with a mark for each of [calls], its commands
/// on their way (mechanics only).
Future<void> markCalls(String folder, List<String> calls) async {
  for (final call in calls) {
    await File('$folder/commands/$call').create(recursive: true);
  }
}

/// How many times `hc read` was called in [hooks] (mechanics only).
int readsIn(HookRun hooks) {
  final reads = File('${hooks.root}/reads');
  return reads.existsSync() ? reads.lengthSync() : 0;
}

/// A command a Cursor agent runs asks on Cursor's own screen, for what
/// your allowlist doesn't let run, with no hook of its own as it asks
/// (S187; other-agents/p12 A): the agent's watcher (`hooks/cursor/
/// allow.sh`), which its shell's hook starts as a command is about to
/// run, one at a time, reads its terminal's screen while any command of
/// its hasn't ended, and Cursor's exact words, "Run this command?", make
/// hc's status blocked on a permission to run what the question shows,
/// so Ruddr's Allow? card shows it; once they've gone, working. Words
/// Cursor changes read as no question.
void main() {
  group(
    'Given a Cursor agent\'s terminal t7, its command `rm -rf build` on its way, its screen asking "Run this command?" about it for two reads, then the command run as you answered it,',
    () {
      late HookRun hooks;
      late String folder;

      setUpAll(() async {
        hooks = await HookRun.create();
        folder = '${hooks.root}/agent';
        await markCalls(folder, ['c1']);
        await hooks.playScreens([
          askingToRun('rm -rf build'),
          askingToRun('rm -rf build'),
          answered,
        ]);
      });

      group('when its watcher runs until the command ends,', () {
        setUpAll(() async {
          final watching = watcherOf(hooks, folder);
          await until(
            () =>
                File(hooks.terminal).existsSync() &&
                File(hooks.terminal).readAsStringSync().endsWith(
                  record('working'),
                ),
            what: 'the question and its answer',
          );
          await File('$folder/commands/c1').delete();
          await watching.timeout(hangAfter);
        });

        test(
          'then its terminal tells hc it\'s blocked on a permission to run what the question shows, `rm -rf build in .`, once, then working.',
          () async {
            expect(
              await hooks.written(),
              blockedOn('approve Shell: rm -rf build in .') + record('working'),
            );
          },
        );

        test('then it read its terminal\'s screen alone, each time.', () async {
          expect(await hooks.calls(), everyElement(['hc', 'read', 't7']));
        });
      });
    },
  );

  test(
    'Given a Cursor agent\'s terminal t7, its command `rm -rf build` on its way, its screen asking nothing, '
    'when its watcher runs until the command ends, '
    'then its terminal tells hc nothing.',
    () async {
      final hooks = await HookRun.create();
      final folder = '${hooks.root}/agent';
      await markCalls(folder, ['c1']);
      await hooks.playScreens([answered]);

      final watching = watcherOf(hooks, folder);
      await until(() => readsIn(hooks) >= 2, what: 'its reads');
      await File('$folder/commands/c1').delete();
      await watching.timeout(hangAfter);

      expect(await hooks.written(), isEmpty);
    },
  );

  test(
    'Given a Cursor agent\'s terminal t7, its command `rm -rf build` on its way, its screen asking in other words, "Run the command?", '
    'when its watcher runs until the command ends, '
    'then its terminal tells hc nothing, so the agent reads as working.',
    () async {
      final hooks = await HookRun.create();
      final folder = '${hooks.root}/agent';
      await markCalls(folder, ['c1']);
      await hooks.playScreens([
        askingToRun(
          'rm -rf build',
        ).replaceFirst('Run this command?', 'Run the command?'),
      ]);

      final watching = watcherOf(hooks, folder);
      await until(() => readsIn(hooks) >= 2, what: 'its reads');
      await File('$folder/commands/c1').delete();
      await watching.timeout(hangAfter);

      expect(await hooks.written(), isEmpty);
    },
  );

  group(
    'Given a Cursor agent\'s terminal t7, two commands on their way at once, `touch notes.txt` and `ls`, its screen asking "Run this command?" about `touch notes.txt` for two reads, then both run,',
    () {
      late HookRun hooks;
      late String folder;

      setUpAll(() async {
        hooks = await HookRun.create();
        folder = '${hooks.root}/agent';
        await markCalls(folder, ['c1', 'c2']);
        await hooks.playScreens([
          askingToRun('touch notes.txt'),
          askingToRun('touch notes.txt'),
          answered,
        ]);
      });

      group('when a watcher starts for each, until both commands end,', () {
        setUpAll(() async {
          final first = watcherOf(hooks, folder);
          await until(() => readsIn(hooks) >= 1, what: 'the first\'s read');
          await watcherOf(hooks, folder).timeout(hangAfter);
          await until(
            () => File(hooks.terminal).readAsStringSync().endsWith(
              record('working'),
            ),
            what: 'the question and its answer',
          );
          await File('$folder/commands/c1').delete();
          await File('$folder/commands/c2').delete();
          await first.timeout(hangAfter);
        });

        test(
          'then its terminal tells hc it\'s blocked on a permission to run `touch notes.txt in .`, once, then working.',
          () async {
            expect(
              await hooks.written(),
              blockedOn('approve Shell: touch notes.txt in .') +
                  record('working'),
            );
          },
        );
      });
    },
  );

  group(
    'Given a Cursor agent\'s terminal t7, two commands on their way at once, its screen asking "Run this command?" about `touch notes.txt`, then nothing, then about `rm -rf build`, then nothing,',
    () {
      late HookRun hooks;
      late String folder;

      setUpAll(() async {
        hooks = await HookRun.create();
        folder = '${hooks.root}/agent';
        await markCalls(folder, ['c1', 'c2']);
        await hooks.playScreens([
          askingToRun('touch notes.txt'),
          answered,
          askingToRun('rm -rf build'),
          answered,
        ]);
      });

      group('when its watcher runs until both commands end,', () {
        setUpAll(() async {
          final watching = watcherOf(hooks, folder);
          await until(
            () => readsIn(hooks) >= 4,
            what: 'both questions and their answers',
          );
          await File('$folder/commands/c1').delete();
          await File('$folder/commands/c2').delete();
          await watching.timeout(hangAfter);
        });

        test(
          'then its terminal tells hc of each question, `touch notes.txt in .` then `rm -rf build in .`, each followed by working.',
          () async {
            expect(
              await hooks.written(),
              blockedOn('approve Shell: touch notes.txt in .') +
                  record('working') +
                  blockedOn('approve Shell: rm -rf build in .') +
                  record('working'),
            );
          },
        );
      });
    },
  );

  group(
    'Given a Cursor agent\'s terminal t7, two commands on their way at once, its screen asking "Run this command?" about `touch notes.txt`, then at the next read about `ls` in its place, then nothing,',
    () {
      late HookRun hooks;
      late String folder;

      setUpAll(() async {
        hooks = await HookRun.create();
        folder = '${hooks.root}/agent';
        await markCalls(folder, ['c1', 'c2']);
        await hooks.playScreens([
          askingToRun('touch notes.txt'),
          askingToRun('ls'),
          answered,
        ]);
      });

      group('when its watcher runs until both commands end,', () {
        setUpAll(() async {
          final watching = watcherOf(hooks, folder);
          await until(
            () => readsIn(hooks) >= 3,
            what: 'both questions and the answer',
          );
          await File('$folder/commands/c1').delete();
          await File('$folder/commands/c2').delete();
          await watching.timeout(hangAfter);
        });

        test(
          'then its terminal tells hc of each question, `touch notes.txt in .`, working, then `ls in .`, then working.',
          () async {
            expect(
              await hooks.written(),
              blockedOn('approve Shell: touch notes.txt in .') +
                  record('working') +
                  blockedOn('approve Shell: ls in .') +
                  record('working'),
            );
          },
        );
      });
    },
  );

  group(
    'Given a Cursor agent Ruddr launched, its process this one, its terminal t7, its screen asking "Run this command?" about `rm -rf build`, then the command run as you answered it,',
    () {
      late HookRun hooks;
      late Map<String, String> launched;
      late String folder;

      setUpAll(() async {
        hooks = await HookRun.create();
        await hooks.playScreens([askingToRun('rm -rf build'), answered]);
        launched = {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'cursor',
          'RUDDR_TTY': hooks.terminal,
          'RUDDR_CURSOR_PID': '$pid',
          'HC_TERMINAL_ID': 't7',
          'RUDDR_ALLOW_EVERY': '0',
        };
        folder = '${hooks.root}/ruddr-cursor.$pid';
      });

      group(
        'when its hook runs as `rm -rf build`, call c1, is about to run, its input naming your email,',
        () {
          setUpAll(() async {
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['beforeShellExecution'],
              environment: launched,
              input: {
                'command': 'rm -rf build',
                'cwd': '/work',
                'tool_use_id': 'c1',
                'user_email': 'owner@example.com',
              },
            );
            await until(
              () =>
                  File(hooks.terminal).existsSync() &&
                  File(hooks.terminal).readAsStringSync().contains('blocked') &&
                  File(
                    hooks.terminal,
                  ).readAsStringSync().endsWith(record('working')),
              what: 'its watcher to tell the question and its answer',
            );
          });

          test(
            'then its terminal tells hc it\'s working, blocked on a permission to run `rm -rf build in .`, then working again.',
            () async {
              expect(
                await hooks.written(),
                record('working') +
                    blockedOn('approve Shell: rm -rf build in .') +
                    record('working'),
              );
            },
          );

          group('when its hook runs as that command ends,', () {
            setUpAll(() async {
              await hooks.run(
                'cursor/on-event.sh',
                arguments: ['afterShellExecution'],
                environment: launched,
                input: {
                  'command': 'rm -rf build',
                  'tool_use_id': 'c1',
                  'user_email': 'owner@example.com',
                },
              );
              await until(
                () => !Directory('$folder/watching').existsSync(),
                what: 'its watcher to end',
              );
            });

            test('then the agent has no command on its way.', () {
              expect(Directory('$folder/commands').listSync(), isEmpty);
            });
          });
        },
      );
    },
  );

  test(
    'Given a Cursor agent Ruddr launched, its process this one, two commands of its on their way, c1 and c2, '
    'when its hook runs as its turn stops, '
    'then the agent has no command on its way.',
    () async {
      final hooks = await HookRun.create();
      final folder = '${hooks.root}/ruddr-cursor.$pid';
      await markCalls(folder, ['c1', 'c2']);

      await hooks.run(
        'cursor/on-event.sh',
        arguments: ['stop'],
        environment: {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'cursor',
          'RUDDR_CURSOR_PID': '$pid',
        },
      );

      expect(Directory('$folder/commands').listSync(), isEmpty);
    },
  );

  group(
    'Given a Cursor agent Ruddr launched, its process this one, its terminal t7, two commands on their way at once, `touch notes.txt`, call c1, and `ls`, call c2, its screen asking "Run this command?" about `touch notes.txt`, which its watcher told,',
    () {
      late HookRun hooks;
      late String folder;

      setUpAll(() async {
        hooks = await HookRun.create();
        folder = '${hooks.root}/ruddr-cursor.$pid';
        await markCalls(folder, ['c1', 'c2']);
        await hooks.playScreens([askingToRun('touch notes.txt')]);
        final watching = watcherOf(hooks, folder);
        addTearDown(() async {
          await hooks.playScreens([answered]);
          for (final mark in Directory('$folder/commands').listSync()) {
            await mark.delete();
          }
          await watching.timeout(hangAfter);
        });
        await until(
          () =>
              File(hooks.terminal).existsSync() &&
              File(
                hooks.terminal,
              ).readAsStringSync().endsWith(
                blockedOn('approve Shell: touch notes.txt in .'),
              ),
          what: 'the question',
        );
      });

      group('when `ls` ends while it asks, its hook running as it does,', () {
        setUpAll(() async {
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['afterShellExecution'],
            environment: launchedIn(hooks),
            input: {'command': 'ls', 'tool_use_id': 'c2'},
          );
          final reads = readsIn(hooks);
          await until(
            () => readsIn(hooks) >= reads + 2,
            what: 'its watcher\'s next reads',
          );
        });

        test(
          'then its terminal tells hc nothing after the question, so the agent stays blocked on it and its Allow? stays.',
          () async {
            expect(
              await hooks.written(),
              blockedOn('approve Shell: touch notes.txt in .'),
            );
          },
        );
      });
    },
  );

  group(
    'Given a Cursor agent Ruddr launched, its process this one, its terminal t7, its command `touch notes.txt` on its way, call c1, its screen asking "Run this command?" about it, which its watcher told,',
    () {
      late HookRun hooks;
      late String folder;

      setUpAll(() async {
        hooks = await HookRun.create();
        folder = '${hooks.root}/ruddr-cursor.$pid';
        await markCalls(folder, ['c1']);
        await hooks.playScreens([askingToRun('touch notes.txt')]);
        final watching = watcherOf(hooks, folder);
        addTearDown(() async {
          await hooks.playScreens([answered]);
          if (File('$folder/commands/c1').existsSync()) {
            await File('$folder/commands/c1').delete();
          }
          await watching.timeout(hangAfter);
        });
        await until(
          () =>
              File(hooks.terminal).existsSync() &&
              File(
                hooks.terminal,
              ).readAsStringSync().endsWith(
                blockedOn('approve Shell: touch notes.txt in .'),
              ),
          what: 'the question',
        );
      });

      group(
        'when its hook runs as it calls another tool while it asks, `read`, its input naming your email,',
        () {
          setUpAll(() async {
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['preToolUse'],
              environment: launchedIn(hooks),
              input: {
                'tool_name': 'read',
                'tool_use_id': 'c3',
                'user_email': 'owner@example.com',
              },
            );
            final reads = readsIn(hooks);
            await until(
              () => readsIn(hooks) >= reads + 2,
              what: 'its watcher\'s next reads',
            );
          });

          test(
            'then its terminal tells hc nothing after the question, so the agent stays blocked on it.',
            () async {
              expect(
                await hooks.written(),
                blockedOn('approve Shell: touch notes.txt in .'),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a Cursor agent Ruddr launched, its process this one, its terminal t7, its command `touch notes.txt` on its way, call c1, its screen asking "Run this command?" about it for two reads, then the command run as you answered it,',
    () {
      late HookRun hooks;

      setUpAll(() async {
        hooks = await HookRun.create();
        final folder = '${hooks.root}/ruddr-cursor.$pid';
        await markCalls(folder, ['c1']);
        await hooks.playScreens([
          askingToRun('touch notes.txt'),
          askingToRun('touch notes.txt'),
          answered,
        ]);
        final watching = watcherOf(hooks, folder);
        addTearDown(() => watching.timeout(hangAfter));
      });

      group(
        'when its watcher has told the question\'s end, and its turn then stops, its hook running as it does,',
        () {
          setUpAll(() async {
            await until(
              () =>
                  File(hooks.terminal).existsSync() &&
                  File(
                    hooks.terminal,
                  ).readAsStringSync().endsWith(record('working')),
              what: 'the question\'s end',
            );
            await hooks.run(
              'cursor/on-event.sh',
              arguments: ['stop'],
              environment: launchedIn(hooks),
            );
          });

          test(
            'then its terminal tells hc it\'s blocked on the question, working once it ended, then idle, as the stop\'s event stands.',
            () async {
              expect(
                await hooks.written(),
                blockedOn('approve Shell: touch notes.txt in .') +
                    record('working') +
                    record('idle'),
              );
            },
          );
        },
      );
    },
  );
}
