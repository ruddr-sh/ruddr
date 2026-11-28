import 'package:test/test.dart';

import '../cursor/support/hook_run.dart';

/// The SessionStart hook labels its terminal with the session its agent
/// runs (SPEC §9.1): the session, its transcript and its source, and a
/// label of that session's own. A session with no transcript is none Ruddr
/// can read or resume, so it labels nothing (S225): Codex starts its memory
/// agent's session in the agent's own process, with no transcript, and its
/// labels left the chat following nothing.
void main() {
  group('Given a Codex agent Ruddr launched, in hc terminal t8,', () {
    late HookRun hooks;
    late Map<String, String> codex;

    setUp(() async {
      hooks = await HookRun.create();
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
      'when its SessionStart hook runs for session "s225-own", its transcript /work/s225-own.jsonl, at 1795827990941, '
      'then its terminal is labelled with that session, its transcript, its source and that session\'s own label.',
      () async {
        await hooks.run(
          'on-session-start.sh',
          environment: codex,
          now: 1795827990941,
          input: {
            'session_id': 's225-own',
            'transcript_path': '/work/s225-own.jsonl',
            'cwd': '/work',
            'hook_event_name': 'SessionStart',
            'model': 'gpt-6-luna',
            'permission_mode': 'default',
            'source': 'startup',
          },
        );

        expect(await hooks.calls(), [
          [
            'hc',
            'label',
            't8',
            'ruddr.session=s225-own',
            'ruddr.transcript=/work/s225-own.jsonl',
            'ruddr.source=startup',
            'ruddr.s.s225-own='
                '{"path":"/work/s225-own.jsonl","source":"startup","at":1795827990941}',
          ],
        ]);
      },
    );
  });
}
