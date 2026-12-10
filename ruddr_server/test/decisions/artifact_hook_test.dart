import 'dart:convert';

import 'package:test/test.dart';

import 'support/ask_hook.dart';

/// A publish of a made-up report to claude.ai: an Artifact call with no
/// action.
const report = {'title': 'Made-up report', 'file': 'report.html'};

/// The claude.ai Docs connector's one tool these calls go through, as
/// Claude names an MCP tool of claude.ai's.
const docsBatch = 'mcp__claude_ai_Claude_Docs__batch';

/// A doc's birth through the Docs connector (L376), as its server's
/// instructions write one: a batch whose container, a project's, holds a
/// `create` with a made-up article's name and doc.
const docBirth = {
  'batch': <Object?>[],
  'container': {
    'kind': 'project',
    'create': {
      'name': 'Made-up article',
      'doc': {'text': 'Made-up opening line.'},
    },
  },
};

/// An edit of doc d1 through the Docs connector: a batch whose container
/// names it by its id.
const docEdit = {
  'batch': [
    {'insert': 'Made-up second line.'},
  ],
  'container': {'kind': 'project', 'id': 'd1'},
};

/// The ruddr skill's word a session's first publish is turned back with.
const onItsChat =
    'In Ruddr, a page goes on its chat: `ruddr page open <file> --topic <topic>`, '
    'Markdown for words and tables, HTML for anything drawn. '
    'Publish on claude.ai, as an artifact or a doc, only if the owner asked for one by name; '
    'if they did, call it again.';

/// The hook's output that denies the call with [onItsChat].
const turnedBack = {
  'hookSpecificOutput': {
    'hookEventName': 'PreToolUse',
    'permissionDecision': 'deny',
    'permissionDecisionReason': onItsChat,
  },
};

/// Claude's PreToolUse hook on Artifact and the claude.ai Docs connector
/// (L227, L376; pages.md, *Ruddr pages first*; hooks/README.md), the real
/// `on-artifact.sh` run through its settings entry: in an agent the server
/// launched, a session's first publish to claude.ai, an artifact's or a
/// doc's birth, is denied once with the skill's word, and every later call
/// of that session goes; any other call passes.
void main() {
  test(
    'Given Claude\'s settings for the agents the server launches, '
    'when their PreToolUse hooks are read for Artifact and for the Docs connector\'s batch, '
    'then each runs on-artifact.sh alone, from the launch\'s hooks folder (L227, L376).',
    () async {
      final hook = await AskHook.withNoCli();

      final routed = [
        hook.commandsFor('Artifact'),
        hook.commandsFor(docsBatch),
      ];

      expect(routed, [
        [r'"${RUDDR_HOOKS:-$COMMAND_HOOKS}"/on-artifact.sh'],
        [r'"${RUDDR_HOOKS:-$COMMAND_HOOKS}"/on-artifact.sh'],
      ]);
    },
  );

  group(
    'Given the real hook in an agent the server launched, in session "s-1", which never published (L227),',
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
            tool: 'Artifact',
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
            tool: 'Artifact',
          );

          expect(jsonDecode(run.stdout), turnedBack);
        },
      );

      test(
        'when Claude publishes the report, then calls Artifact again with it, '
        'then the second call passes, for when the owner asked for claude.ai by name.',
        () async {
          await hook.run(report, environment: agent, tool: 'Artifact');

          final again = await hook.run(
            report,
            environment: agent,
            tool: 'Artifact',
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
                tool: 'Artifact',
              )).stdout,
          ];
          final publish = await hook.run(
            report,
            environment: agent,
            tool: 'Artifact',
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
                tool: tool,
              )).stdout,
          ];
          final publish = await hook.run(
            report,
            environment: agent,
            tool: 'Artifact',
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
          await hook.run(report, environment: agent, tool: 'Artifact');

          final other = await hook.run(
            report,
            environment: agent,
            tool: 'Artifact',
            session: 's-2',
          );

          expect(jsonDecode(other.stdout), turnedBack);
        },
      );

      test(
        'when Claude publishes the report, then session "s-1" is resumed in a new process and publishes it again, '
        'then the resumed session\'s publish passes.',
        () async {
          await hook.run(report, environment: agent, tool: 'Artifact');

          final resumed = await hook.run(
            report,
            environment: agent,
            tool: 'Artifact',
            session: 's-1',
          );

          expect([resumed.exitCode, resumed.stdout], [0, isEmpty]);
        },
      );

      test(
        'when Claude makes a doc through the Docs connector, '
        'then it denies the call with the skill\'s word, so the page goes on its chat (L376).',
        () async {
          final run = await hook.run(
            docBirth,
            environment: agent,
            tool: docsBatch,
          );

          expect([run.exitCode, jsonDecode(run.stdout)], [0, turnedBack]);
        },
      );

      test(
        'when Claude makes a doc, then makes it again, '
        'then the second birth passes, for when the owner asked for a claude.ai doc by name (L376).',
        () async {
          await hook.run(docBirth, environment: agent, tool: docsBatch);

          final again = await hook.run(
            docBirth,
            environment: agent,
            tool: docsBatch,
          );

          expect([again.exitCode, again.stdout], [0, isEmpty]);
        },
      );

      test(
        'when Claude\'s doc is turned back, then it publishes the report, '
        'then the publish passes, the session\'s one nudge spent on the doc (L376).',
        () async {
          await hook.run(docBirth, environment: agent, tool: docsBatch);

          final publish = await hook.run(
            report,
            environment: agent,
            tool: 'Artifact',
          );

          expect([publish.exitCode, publish.stdout], [0, isEmpty]);
        },
      );

      test(
        'when Claude\'s publish of the report is turned back, then it makes a doc, '
        'then the birth passes, the session\'s one nudge spent on the artifact (L376).',
        () async {
          await hook.run(report, environment: agent, tool: 'Artifact');

          final birth = await hook.run(
            docBirth,
            environment: agent,
            tool: docsBatch,
          );

          expect([birth.exitCode, birth.stdout], [0, isEmpty]);
        },
      );

      test(
        'when Claude makes a doc whose container names its create before its kind, '
        'then it denies the call with the skill\'s word (L376).',
        () async {
          final run = await hook.run(
            {
              'batch': <Object?>[],
              'container': {
                'create': {
                  'name': 'Made-up article',
                  'doc': {'text': 'Made-up opening line.'},
                },
                'kind': 'project',
              },
            },
            environment: agent,
            tool: docsBatch,
          );

          expect(jsonDecode(run.stdout), turnedBack);
        },
      );

      test(
        'when Claude edits doc d1 by its id, then makes a doc, '
        'then the edit passes and the birth is turned back, the session\'s one nudge still its own (L376).',
        () async {
          final edit = await hook.run(
            docEdit,
            environment: agent,
            tool: docsBatch,
          );
          final birth = await hook.run(
            docBirth,
            environment: agent,
            tool: docsBatch,
          );

          expect([edit.stdout, jsonDecode(birth.stdout)], ['', turnedBack]);
        },
      );

      test(
        'when Claude edits doc d1 with text that quotes "container":{"create":, '
        'then the edit passes, a doc\'s words never its birth (L376).',
        () async {
          final run = await hook.run(
            {
              'batch': [
                {
                  'insert':
                      'A birth reads "container":{"create": in its input.',
                },
              ],
              'container': {'kind': 'project', 'id': 'd1'},
            },
            environment: agent,
            tool: docsBatch,
          );

          expect([run.exitCode, run.stdout], [0, isEmpty]);
        },
      );

      test(
        'when Claude\'s publish of the report is turned back, then it edits doc d1 by its id, '
        'then the edit passes (L376).',
        () async {
          await hook.run(report, environment: agent, tool: 'Artifact');

          final edit = await hook.run(
            docEdit,
            environment: agent,
            tool: docsBatch,
          );

          expect([edit.exitCode, edit.stdout], [0, isEmpty]);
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
        tool: 'Artifact',
      );

      expect([run.exitCode, run.stdout], [0, isEmpty]);
    },
  );

  test(
    'Given the real hook in a Claude the server didn\'t launch, '
    'when Claude makes a doc through the Docs connector, '
    'then it passes (L376).',
    () async {
      final hook = await AskHook.withNoCli();

      final run = await hook.run(
        docBirth,
        environment: {'RUDDR_HOOKS': hook.hooks},
        tool: docsBatch,
      );

      expect([run.exitCode, run.stdout], [0, isEmpty]);
    },
  );
}
