import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/hook_run.dart';

/// The SessionStart hook labels its terminal with the session its agent
/// runs (SPEC §9.1), its input as it came, under that session's own label,
/// for the server to read and stamp (S268), under a PATH with neither GNU's
/// `date` nor jq, as a Mac's. A session with no transcript is none Ruddr
/// can read or resume, so it labels nothing (S225): Codex starts its memory
/// agent's session in the agent's own process, with no transcript, and its
/// labels left the chat following nothing. A run its agent starts in its own
/// shell, as `claude -p` or `codex exec`, is no agent of the terminal's
/// either, and labels nothing (S778): its session took the chat's place, and
/// the chat's next resume went on in it.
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

  group(
    'Given a Claude agent Ruddr launched, in hc terminal t8,',
    () {
      const input = {
        'session_id': 's778-run',
        'transcript_path': '/home/you/.claude/projects/-work/s778-run.jsonl',
        'cwd': '/work',
        'hook_event_name': 'SessionStart',
        'source': 'startup',
      };
      late HookRun hooks;

      setUp(() async {
        hooks = await HookRun.create(asOnAMac: true);
      });

      test(
        'when the hook runs for its own session, in its terminal, '
        'then its terminal is labelled with that session as the one started last.',
        () async {
          await hooks.run(
            'on-session-start.sh',
            environment: {
              'RUDDR_AGENT': '1',
              'HC_TERMINAL_ID': 't8',
              'CLAUDECODE': '1',
              'CLAUDE_CODE_ENTRYPOINT': 'cli',
            },
            input: input,
          );

          expect(
            (await hooks.calls()).single.last,
            'ruddr.started=s778-run',
          );
        },
      );

      test(
        'when the hook runs for a `claude -p` it started in its own shell, '
        'then its terminal is labelled with nothing.',
        () async {
          await hooks.run(
            'on-session-start.sh',
            environment: {
              'RUDDR_AGENT': '1',
              'HC_TERMINAL_ID': 't8',
              'CLAUDECODE': '1',
              'CLAUDE_CODE_ENTRYPOINT': 'sdk-cli',
            },
            input: input,
          );

          expect(await hooks.calls(), isEmpty);
        },
      );
    },
  );

  group(
    'Given a Codex agent Ruddr launched, in hc terminal t8, and Codex\'s hook naming the rollout of the session it runs for,',
    () {
      late HookRun hooks;
      late File rollout;

      setUp(() async {
        hooks = await HookRun.create(asOnAMac: true);
        rollout = File('${hooks.root}/rollout-2026-12-25-s778-codex.jsonl');
      });

      /// Runs the hook as Codex does for the session of [rollout] (mechanics
      /// only).
      Future<void> hookRuns() => hooks.run(
        'on-session-start.sh',
        environment: {'RUDDR_AGENT': '1', 'HC_TERMINAL_ID': 't8'},
        input: {
          'session_id': 's778-codex',
          'transcript_path': rollout.path,
          'cwd': '/work',
          'hook_event_name': 'SessionStart',
          'model': 'gpt-6-luna',
          'permission_mode': 'default',
          'source': 'startup',
        },
      );

      test(
        'when the hook runs for its own session, whose rollout says it runs in a terminal, '
        'then its terminal is labelled with that session as the one started last.',
        () async {
          await rollout.writeAsString(_rolloutHead(source: 'cli'));
          await hookRuns();

          expect(
            (await hooks.calls()).single.last,
            'ruddr.started=s778-codex',
          );
        },
      );

      test(
        'when the hook runs for a `codex exec` it started in its own shell, whose rollout says so, '
        'then its terminal is labelled with nothing.',
        () async {
          await rollout.writeAsString(_rolloutHead(source: 'exec'));
          await hookRuns();

          expect(await hooks.calls(), isEmpty);
        },
      );
    },
  );
}

/// The first line of a rollout, as Codex 0.180 writes it before its
/// SessionStart hook runs (S778's probe): how it runs in its [source], its
/// instructions, which may quote any words, after it.
String _rolloutHead({required String source}) =>
    '${jsonEncode({
      'type': 'session_meta',
      'payload': {
        'id': 's778-codex',
        'cwd': '/work',
        'originator': 'codex',
        'source': source,
        'thread_source': 'user',
        'base_instructions': {'text': 'A line that says "source":"exec" or "source":"cli".'},
      },
    })}\n';
