import 'dart:convert';

import 'package:test/test.dart';

import '../cursor/support/hook_run.dart';

/// The SessionStart hook labels its terminal with the session its agent
/// runs (SPEC §9.1), its input as it came, under that session's own label,
/// for the server to read and stamp (S268), under a PATH with neither GNU's
/// `date` nor jq, as a Mac's. A session with no transcript is none Ruddr
/// can read or resume, so it labels nothing (S225): Codex starts its memory
/// agent's session in the agent's own process, with no transcript, and its
/// labels left the chat following nothing.
void main() {
  group(
    'Given a Codex agent Ruddr launched, in hc terminal t8, its hooks under a PATH with neither GNU date nor jq, as on a Mac,',
    () {
      late HookRun hooks;
      late Map<String, String> codex;

      setUp(() async {
        hooks = await HookRun.create(asOnAMac: true);
        codex = {'RUDDR_AGENT': '1', 'HC_TERMINAL_ID': 't8'};
      });

      test(
        'when its SessionStart hook runs for session "s225-memory", which has no transcript, as Codex\'s memory agent\'s does, '
        'then its terminal is labelled with nothing.',
        () async {
          await hooks.run(
            'on-session-start.sh',
            environment: codex,
            input: {
              'session_id': 's225-memory',
              'transcript_path': null,
              'cwd': '/work',
              'hook_event_name': 'SessionStart',
              'model': 'gpt-6-luna',
              'permission_mode': 'default',
              'source': 'startup',
            },
          );

          expect(await hooks.calls(), isEmpty);
        },
      );

      test(
        'when its SessionStart hook runs for session "s225-own", its transcript /work/s225-own.jsonl, '
        'then its terminal is labelled with its input as it came, under that session\'s own label, and with that session as the one started last.',
        () async {
          final input = {
            'session_id': 's225-own',
            'transcript_path': '/work/s225-own.jsonl',
            'cwd': '/work',
            'hook_event_name': 'SessionStart',
            'model': 'gpt-6-luna',
            'permission_mode': 'default',
            'source': 'startup',
          };

          await hooks.run(
            'on-session-start.sh',
            environment: codex,
            input: input,
          );

          expect(await hooks.calls(), [
            [
              'hc',
              'label',
              't8',
              'ruddr.s.s225-own=${jsonEncode(input)}',
              'ruddr.started=s225-own',
            ],
          ]);
        },
      );

      test(
        'when its SessionStart hook runs for session "s268-line" on its input ending in two newlines, '
        'then its session\'s label holds that input whole, its newlines too.',
        () async {
          final json = jsonEncode({
            'session_id': 's268-line',
            'transcript_path': '/work/s268-line.jsonl',
            'cwd': '/work',
            'hook_event_name': 'SessionStart',
            'source': 'startup',
          });
          final input = '$json\n\n';

          await hooks.run(
            'on-session-start.sh',
            environment: codex,
            text: input,
          );

          expect(
            (await hooks.calls()).single[3],
            'ruddr.s.s268-line=$input',
          );
        },
      );
    },
  );
}
