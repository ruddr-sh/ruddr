import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/hook_run.dart';

/// Claude's Stop hook (S749; hooks/README.md), the real `on-stop.sh`: what
/// Claude tells it as a turn ends, its last words among it, goes whole to
/// `ruddr hook stop`, for a turn its own record can't take as your PC's disk
/// takes no writes.
void main() {
  test(
    'Given Claude\'s settings for the agents the server launches, '
    'when their Stop hooks are read, '
    'then on-stop.sh alone runs, beside Claude, so no turn waits for it.',
    () {
      final settings =
          jsonDecode(File('hooks/claude-settings.json').readAsStringSync())
              as Map<String, Object?>;

      expect((settings['hooks'] as Map)['Stop'], [
        {
          'hooks': [
            {
              'type': 'command',
              'command': r'"${RUDDR_HOOKS:-$COMMAND_HOOKS}"/on-stop.sh',
              'async': true,
              'timeout': 60,
            },
          ],
        },
      ]);
    },
  );

  group('Given a Claude agent Ruddr launched, with its chat\'s token,', () {
    late HookRun hooks;

    setUp(() async {
      hooks = await HookRun.create();
    });

    group(
      'when its Stop hook runs as its turn ends with the words "It\'s \\"full\\", not broken.",',
      () {
        const input = {
          'hook_event_name': 'Stop',
          'stop_hook_active': false,
          'last_assistant_message': 'It\'s "full",\nnot broken.',
        };
        late String answer;

        setUp(() async {
          answer = await hooks.run(
            'on-stop.sh',
            environment: {
              'RUDDR_AGENT': '1',
              'RUDDR_TOKEN': 'token-of-chat-31',
              'RUDDR_HOOKS': '${hooks.root}/hooks',
            },
            input: input,
          );
        });

        test('then ruddr hook stop is called once.', () async {
          expect(await hooks.calls(), [
            ['ruddr', 'hook', 'stop'],
          ]);
        });

        test('then it reads what Claude told, whole.', () async {
          expect(jsonDecode(await hooks.hooked()), input);
        });

        test('then Claude is answered nothing.', () {
          expect(answer, isEmpty);
        });
      },
    );
  });

  test(
    'Given a session of yours, which Ruddr didn\'t launch, '
    'when the Stop hook runs in it, '
    'then it calls nothing.',
    () async {
      final hooks = await HookRun.create();

      await hooks.run(
        'on-stop.sh',
        environment: {'RUDDR_HOOKS': '${hooks.root}/hooks'},
        input: {'last_assistant_message': 'Done.'},
      );

      expect(await hooks.calls(), isEmpty);
    },
  );
}
