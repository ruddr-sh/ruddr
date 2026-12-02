import 'dart:io';

import 'package:test/test.dart';

import 'support/hook_run.dart';

/// hc's record of a status, as its OSC 7501 carries it.
String record(String state) => '\x1b]7501;state=$state:app=cursor\x07';

/// When a launched Cursor is ready (S187; the coordinator's answer of
/// 2026-11-27): none of its hooks runs as its screen comes up on a
/// resume, so its watcher (`hooks/cursor/ready.sh`) follows hc's events
/// for its terminal, and Cursor's first title, set as its input is ready,
/// makes hc's status idle, as Node, the one Cursor's CLI carries, reads
/// them (S276). With no title, nothing is: the chat reads as not started,
/// and nothing is typed into it. It ends at hc's heartbeat once the agent
/// has gone, as the agent's reader asks whether it runs (`cursor/runs.mjs`).
void main() {
  group(
    'Given a Cursor agent\'s terminal t7 where neither jq nor GNU\'s `date` is, its launch running, hc\'s events telling Cursor in its foreground, then its title "Cursor Agent",',
    () {
      late HookRun hooks;

      setUpAll(() async {
        hooks = await HookRun.create(asOnAMac: true, cursor: true);
        await hooks.playEvents(
          hcEvents('t7', [
            ('foreground', null),
            ('title', {'title': 'Cursor Agent'}),
          ]),
        );
      });

      group('when its watcher runs,', () {
        setUpAll(() async {
          await hooks.run(
            'cursor/ready.sh',
            arguments: ['$pid', '${hooks.root}/signal'],
            environment: {
              'HC_TERMINAL_ID': 't7',
              'RUDDR_TTY': hooks.terminal,
              'RUDDR_CURSOR_NODE': hooks.node,
            },
          );
        });

        test('then its terminal tells hc it\'s idle.', () async {
          expect(await hooks.written(), record('idle'));
        });

        test('then it follows hc\'s events for its terminal alone.', () async {
          expect(await hooks.calls(), [
            ['hc', 'events', '--json', '--terminal', 't7'],
          ]);
        });

        test('then it told its launch it follows them.', () {
          expect(File('${hooks.root}/signal').existsSync(), isTrue);
        });
      });
    },
  );

  group(
    'Given a Cursor agent\'s terminal t7 where neither jq nor GNU\'s `date` is, its launch running, hc\'s events telling Cursor in its foreground and no title before they end,',
    () {
      late HookRun hooks;

      setUpAll(() async {
        hooks = await HookRun.create(asOnAMac: true, cursor: true);
        await hooks.playEvents(hcEvents('t7', [('foreground', null)]));
      });

      group('when its watcher runs,', () {
        setUpAll(() async {
          await hooks.run(
            'cursor/ready.sh',
            arguments: ['$pid', '${hooks.root}/signal'],
            environment: {
              'HC_TERMINAL_ID': 't7',
              'RUDDR_TTY': hooks.terminal,
              'RUDDR_CURSOR_NODE': hooks.node,
            },
          );
        });

        test('then its terminal tells hc nothing.', () async {
          expect(await hooks.written(), isEmpty);
        });

        test('then it told its launch it follows them.', () {
          expect(File('${hooks.root}/signal').existsSync(), isTrue);
        });
      });
    },
  );

  group(
    'Given a Cursor agent\'s terminal t7 where neither jq nor GNU\'s `date` is, its launch running, its agent\'s process one that runs as another user, pid 1, hc\'s events telling Cursor in its foreground, then a heartbeat, then its title "Cursor Agent",',
    () {
      late HookRun hooks;

      setUpAll(() async {
        hooks = await HookRun.create(asOnAMac: true, cursor: true);
        await hooks.playEvents(
          hcEvents(
            't7',
            [('foreground', null)],
            afterHeartbeat: [
              ('title', {'title': 'Cursor Agent'}),
            ],
          ),
        );
      });

      test(
        'when its watcher runs, '
        'then its terminal tells hc it\'s idle, as the agent still runs.',
        () async {
          await hooks.run(
            'cursor/ready.sh',
            arguments: ['1', '${hooks.root}/signal'],
            environment: {
              'HC_TERMINAL_ID': 't7',
              'RUDDR_TTY': hooks.terminal,
              'RUDDR_CURSOR_NODE': hooks.node,
            },
          );

          expect(await hooks.written(), record('idle'));
        },
      );
    },
  );
}
