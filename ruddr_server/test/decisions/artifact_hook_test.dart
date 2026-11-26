import 'dart:convert';

import 'package:test/test.dart';

import 'support/ask_hook.dart';

/// A publish of a made-up report to claude.ai: an Artifact call with no
/// action.
const report = {'title': 'Made-up report', 'file': 'report.html'};

/// The ruddr skill's word a session's first publish is turned back with.
const onItsChat =
    'In Ruddr, a page goes on its chat: `ruddr page open <file> --topic <topic>`, '
    'Markdown for words and tables, HTML for anything drawn. '
    'Publish on claude.ai only if the owner asked for a claude.ai artifact by name; '
    'if they did, call Artifact again.';

/// The hook's output that denies the call with [onItsChat].
const turnedBack = {
  'hookSpecificOutput': {
    'hookEventName': 'PreToolUse',
    'permissionDecision': 'deny',
    'permissionDecisionReason': onItsChat,
  },
};

/// Claude's PreToolUse hook on Artifact (L227; pages.md, *Ruddr pages
/// first*; hooks/README.md), the real `on-artifact.sh` run through its
/// settings entry: in an agent the server launched, a session's first
/// publish to claude.ai is denied once with the skill's word, and every
/// later call of that session goes; any other call passes.
void main() {
  test(
    'Given Claude\'s settings for the agents the server launches, '
    'when their PreToolUse hooks are read, '
    'then Artifact\'s alone, by its exact name, runs on-artifact.sh from the launch\'s hooks folder (L227).',
    () async {
      final hook = await AskHook.withNoCli();

      final entries = hook.preToolUseIn();

      expect(
        [
          for (final entry in entries)
            if (entry['matcher'] == 'Artifact')
              [
                for (final each in entry['hooks'] as List)
                  ((each as Map)['type'], each['command']),
              ],
        ],
        [
          [('command', r'"${RUDDR_HOOKS:-$COMMAND_HOOKS}"/on-artifact.sh')],
        ],
      );
    },
  );

  group(
    'Given the real Artifact hook in an agent the server launched, in session "s-1", which never published (L227),',
    () {
      late AskHook hook;
      late Map<String, String> agent;

      setUp(() async {
        hook = await AskHook.withNoCli();
        agent = {'RUDDR_AGENT': '1', 'RUDDR_HOOKS': hook.hooks};
      });

      test(
        'when Claude runs it on a publish of a report, with no action, '
        'then it denies the call with the skill\'s word, so the page goes on its chat.',
        () async {
          final run = await hook.run(
            report,
            environment: agent,
            matcher: 'Artifact',
          );

          expect([run.exitCode, jsonDecode(run.stdout)], [0, turnedBack]);
        },
      );

      test(
        'when Claude runs it on a call whose action is "publish", '
        'then it denies the call with the skill\'s word.',
        () async {
          final run = await hook.run(
            {...report, 'action': 'publish'},
            environment: agent,
            matcher: 'Artifact',
          );

          expect(jsonDecode(run.stdout), turnedBack);
        },
      );

      test(
        'when Claude publishes the report, then calls Artifact again with it, '
        'then the second call passes, for when the owner asked for claude.ai by name.',
        () async {
          await hook.run(report, environment: agent, matcher: 'Artifact');

          final again = await hook.run(
            report,
            environment: agent,
            matcher: 'Artifact',
          );

          expect([again.exitCode, again.stdout], [0, isEmpty]);
        },
      );

      test(
        'when Claude reads, lists, opens and deletes artifacts, then publishes the report, '
        'then each of the four passes and the publish is turned back, the session\'s one nudge still its own.',
        () async {
          final others = [
            for (final input in [
              {'action': 'read', 'id': 'a1'},
              {'action': 'list'},
              {'action': 'open', 'id': 'a1'},
              {'action': 'delete', 'id': 'a1'},
            ])
              (await hook.run(
                input,
                environment: agent,
                matcher: 'Artifact',
              )).stdout,
          ];
          final publish = await hook.run(
            report,
            environment: agent,
            matcher: 'Artifact',
          );

          expect(
            [others, jsonDecode(publish.stdout)],
            [
              ['', '', '', ''],
              turnedBack,
            ],
          );
        },
      );

      test(
        'when its hook runs on ArtifactComments and ArtifactData calls, then publishes the report, '
        'then both pass and the publish is turned back.',
        () async {
          final others = [
            for (final tool in ['ArtifactComments', 'ArtifactData'])
              (await hook.run(
                {'id': 'a1'},
                environment: agent,
                matcher: 'Artifact',
                tool: tool,
              )).stdout,
          ];
          final publish = await hook.run(
            report,
            environment: agent,
            matcher: 'Artifact',
          );

          expect(
            [others, jsonDecode(publish.stdout)],
            [
              ['', ''],
              turnedBack,
            ],
          );
        },
      );

      test(
        'when Claude publishes the report, then a new session "s-2" publishes it, '
        'then the new session is turned back too.',
        () async {
          await hook.run(report, environment: agent, matcher: 'Artifact');

          final other = await hook.run(
            report,
            environment: agent,
            matcher: 'Artifact',
            session: 's-2',
          );

          expect(jsonDecode(other.stdout), turnedBack);
        },
      );

      test(
        'when Claude publishes the report, then session "s-1" is resumed in a new process and publishes it again, '
        'then the resumed session\'s publish passes.',
        () async {
          await hook.run(report, environment: agent, matcher: 'Artifact');

          final resumed = await hook.run(
            report,
            environment: agent,
            matcher: 'Artifact',
            session: 's-1',
          );

          expect([resumed.exitCode, resumed.stdout], [0, isEmpty]);
        },
      );
    },
  );

  test(
    'Given the real Artifact hook in a Claude the server didn\'t launch, '
    'when Claude runs it on a publish of a report, '
    'then it passes (L227).',
    () async {
      final hook = await AskHook.withNoCli();

      final run = await hook.run(
        report,
        environment: {'RUDDR_HOOKS': hook.hooks},
        matcher: 'Artifact',
      );

      expect([run.exitCode, run.stdout], [0, isEmpty]);
    },
  );
}
