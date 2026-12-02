import 'dart:convert';

import 'package:test/test.dart';

import '../cursor/support/hook_run.dart';

/// The conversation agy's input names in these tests.
const _conversation = 'c0ffee00-0000-4000-8000-000000000259';

/// agy's status line input naming [conversation], as agy 1.5.15 gives it
/// (S259's probe): its conversation, its model by its name, and its state.
String _naming(String? conversation) => jsonEncode({
  'conversation_id': conversation ?? '',
  'model': {
    'id': 'Gemini 3.8 Flash (Low)',
    'display_name': 'Gemini 3.8 Flash (Low)',
    'effort': 'low',
  },
  'agent_state': 'idle',
});

/// The calls of [calls] to [command], `hc` or `ruddr`.
List<List<String>> _of(String command, List<List<String>> calls) => [
  for (final call in calls)
    if (call.first == command) call,
];

/// Antigravity's status line (S259; hooks/antigravity/statusline.sh), for
/// its session alone, as its launch's `--settings` names it: in an agent
/// the server launched, it tells the server of its conversation through
/// hc once agy names one, as Claude's SessionStart hook tells of Claude's
/// session, for the server to stamp (S268), and hands its input to
/// `ruddr hook statusline`, which runs your own status line, under a PATH
/// with neither GNU's `date` nor jq, as a Mac's.
void main() {
  group(
    'Given an Antigravity agent Ruddr launched on a new conversation, in hc terminal t8, its status line under a PATH with neither GNU date nor jq, as on a Mac,',
    () {
      late HookRun hooks;
      late Map<String, String> agy;

      setUp(() async {
        hooks = await HookRun.create(commandsOnPath: false, asOnAMac: true);
        agy = {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'antigravity',
          'HC_TERMINAL_ID': 't8',
          'RUDDR_HC': hooks.hc,
          'RUDDR_CLI': hooks.cli,
        };
      });

      group(
        'when its status line runs on agy\'s input naming its conversation, ending in a newline,',
        () {
          late String input;
          late List<List<String>> calls;
          late String hooked;

          setUp(() async {
            input = '${_naming(_conversation)}\n';
            await hooks.run(
              'antigravity/statusline.sh',
              environment: agy,
              text: input,
            );
            calls = await hooks.calls();
            hooked = await hooks.hooked();
          });

          test(
            'then hc labels its terminal with the conversation as a session its SessionStart hook tells, its steps in agy\'s brain, as a startup, and as the one started last.',
            () {
              final transcript =
                  '${hooks.root}/home/.gemini/antigravity-cli/brain/'
                  '$_conversation/.system_generated/logs/transcript_full.jsonl';
              final told = jsonEncode({
                'session_id': _conversation,
                'transcript_path': transcript,
                'source': 'startup',
              });

              expect(_of('hc', calls), [
                [
                  'hc',
                  'label',
                  't8',
                  'ruddr.s.$_conversation=$told',
                  'ruddr.started=$_conversation',
                ],
              ]);
            },
          );

          test(
            'then its input goes to `ruddr hook statusline` byte for byte, its newline included.',
            () {
              expect(
                [_of('ruddr', calls), hooked],
                [
                  [
                    ['ruddr', 'hook', 'statusline'],
                  ],
                  input,
                ],
              );
            },
          );
        },
      );

      test(
        'when its status line runs twice on agy\'s input naming its conversation, '
        'then hc labels its terminal the first time alone.',
        () async {
          await hooks.run(
            'antigravity/statusline.sh',
            environment: agy,
            text: _naming(_conversation),
          );

          await hooks.run(
            'antigravity/statusline.sh',
            environment: agy,
            text: _naming(_conversation),
          );

          expect(_of('hc', await hooks.calls()).length, 1);
        },
      );

      test(
        'when its status line runs on agy\'s input naming no conversation yet, '
        'then hc labels nothing.',
        () async {
          await hooks.run(
            'antigravity/statusline.sh',
            environment: agy,
            text: _naming(null),
          );

          expect(_of('hc', await hooks.calls()), isEmpty);
        },
      );

      test(
        'when hc refuses its labels, and its status line runs again on the same conversation once hc takes them, '
        'then hc is asked to label its terminal again.',
        () async {
          await hooks.hcRefuses(true);
          await hooks.run(
            'antigravity/statusline.sh',
            environment: agy,
            text: _naming(_conversation),
          );
          await hooks.hcRefuses(false);

          await hooks.run(
            'antigravity/statusline.sh',
            environment: agy,
            text: _naming(_conversation),
          );

          expect(
            [for (final call in _of('hc', await hooks.calls())) call.last],
            ['ruddr.started=$_conversation', 'ruddr.started=$_conversation'],
          );
        },
      );

      test(
        'when its status line runs on agy\'s input naming its conversation without RUDDR_AGENT, as in an agent the server didn\'t launch, '
        'then hc labels nothing.',
        () async {
          await hooks.run(
            'antigravity/statusline.sh',
            environment: {...agy}..remove('RUDDR_AGENT'),
            text: _naming(_conversation),
          );

          expect(_of('hc', await hooks.calls()), isEmpty);
        },
      );
    },
  );

  test(
    'Given an Antigravity agent Ruddr launched resuming its conversation, in hc terminal t8, '
    'when its status line runs on agy\'s input naming that conversation, '
    'then hc labels its terminal with it as a resume.',
    () async {
      final hooks = await HookRun.create(commandsOnPath: false, asOnAMac: true);

      await hooks.run(
        'antigravity/statusline.sh',
        arguments: [_conversation],
        environment: {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'antigravity',
          'HC_TERMINAL_ID': 't8',
          'RUDDR_HC': hooks.hc,
          'RUDDR_CLI': hooks.cli,
        },
        text: _naming(_conversation),
      );

      final [[_, _, _, told, _]] = _of('hc', await hooks.calls());
      expect(
        (jsonDecode(told.substring(told.indexOf('=') + 1)) as Map)['source'],
        'resume',
      );
    },
  );
}
