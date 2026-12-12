import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// A call's words say whether they're code (S426; other-agents.md, *A
/// call's name*), as its agent's adapter reads its tool from its kit: a
/// command, a path's pattern, a URL or a patch is code, which its line sets
/// as code; anything else is words, set in Geist, Claude's description of a
/// Bash call among them, and so are the words of a tool its adapter doesn't
/// know.
void main() {
  /// Each call [entries] draw, each line's in order, by its name, its words
  /// and whether they're code.
  List<(String?, String?, bool?)> wordsOf(Iterable<TranscriptEntry> entries) =>
      [
        for (final entry in entries)
          if (entry case ItemEntry(:final item, :final after))
            for (final each in [item, ...after])
              if (each.kind == ChatItemKind.toolCall)
                (each.toolName, each.toolSummary, each.toolSummaryCode),
      ];

  test(
    'Given Claude\'s recorded session that ran four sleeps, each Bash call with its description (background_tasks.jsonl), '
    'when its lines are read, '
    'then each Bash call\'s words are its description, words, never code (S426).',
    () {
      final words = wordsOf(
        entriesOf(const ClaudeAdapter(), 'claude/background_tasks.jsonl'),
      );

      expect(words, [
        ('Bash', 'Run a 20-second background sleep probe', false),
        ('Bash', 'Run a 3-second background sleep', false),
        ('Bash', 'Run a 5-second sleep (first)', false),
        ('Bash', 'Run a 5-second sleep (second)', false),
      ]);
    },
  );

  test(
    'Given Claude\'s recorded session that stopped a background task (task_stop.jsonl), whose calls are a Bash, a Read, a ToolSearch and a TaskStop, '
    'when its lines are read, '
    'then its ToolSearch\'s and TaskStop\'s words, of tools Claude\'s adapter doesn\'t know, are words (S426).',
    () {
      final words = wordsOf(
        entriesOf(const ClaudeAdapter(), 'claude/task_stop.jsonl'),
      );

      expect(words.sublist(2), [
        ('ToolSearch', 'select:TaskStop', false),
        ('TaskStop', 'bmyj0p2i8', false),
      ]);
    },
  );

  test(
    'Given Claude\'s recorded session that took up the probe-lemon skill (kinds.jsonl), '
    'when its lines are read, '
    'then its Skill call\'s words are the skill\'s name, code, as its line\'s \$ leads it (tool-icons/p1 A).',
    () {
      final words = wordsOf(
        entriesOf(const ClaudeAdapter(), 'claude/kinds.jsonl'),
      );

      expect(words.where((call) => call.$1 == 'Skill'), [
        ('Skill', 'probe-lemon', true),
      ]);
    },
  );

  group('Given a Claude session,', () {
    /// The call [block] draws, in a Claude assistant line of its own.
    ChatItem callIn(Map<String, Object?> block) =>
        (const ClaudeAdapter().parse(
                  jsonEncode({
                    'type': 'assistant',
                    'uuid': 'u-1',
                    'timestamp': '2026-12-10T08:00:00.000Z',
                    'message': {
                      'id': 'm-1',
                      'content': [block],
                    },
                  }),
                )
                as ItemEntry)
            .item;

    test(
      'when a Bash call with no description is read, '
      'then its words are its command, code (S426).',
      () {
        final item = callIn({
          'type': 'tool_use',
          'id': 'toolu_1',
          'name': 'Bash',
          'input': {
            'command': 'sleep 20; echo probe-done',
            'run_in_background': true,
          },
        });

        expect(
          (item.toolSummary, item.toolSummaryCode),
          ('sleep 20; echo probe-done', true),
        );
      },
    );

    test(
      'when a Glob call is read, '
      'then its words are its pattern, code (S426).',
      () {
        final item = callIn({
          'type': 'tool_use',
          'id': 'toolu_2',
          'name': 'Glob',
          'input': {'pattern': '**/plum.txt'},
        });

        expect(
          (item.toolSummary, item.toolSummaryCode),
          ('**/plum.txt', true),
        );
      },
    );

    test(
      'when a WebFetch call is read, '
      'then its words are its URL, code (S426).',
      () {
        final item = callIn({
          'type': 'tool_use',
          'id': 'toolu_3',
          'name': 'WebFetch',
          'input': {
            'url': 'https://example.com/kiwi',
            'prompt': 'When are kiwis in season?',
          },
        });

        expect(
          (item.toolSummary, item.toolSummaryCode),
          ('https://example.com/kiwi', true),
        );
      },
    );

    test(
      'when a call of its API\'s own web fetch (server_tool_use) is read, '
      'then its words are its URL, code (S426).',
      () {
        final item = callIn({
          'type': 'server_tool_use',
          'id': 'srvtoolu_2',
          'name': 'web_fetch',
          'input': {
            'prompt': 'When are kiwis in season?',
            'url': 'https://example.com/kiwi',
          },
        });

        expect(
          (item.toolSummary, item.toolSummaryCode),
          ('https://example.com/kiwi', true),
        );
      },
    );
  });

  test(
    'Given Codex\'s recorded turn that listed its folder (turn.jsonl), with an exec call and its CommandExecution, '
    'when its lines are read, '
    'then both calls\' words are the command, code (S426).',
    () {
      final words = wordsOf(
        entriesOf(const CodexAdapter(), 'codex/turn.jsonl'),
      );

      expect(words, [('exec', 'ls', true), ('command', 'ls', true)]);
    },
  );

  test(
    'Given Codex\'s recorded session that called an MCP server\'s echo (progress_notes.jsonl), '
    'when its lines are read, '
    'then the echo\'s words, of a tool Codex\'s adapter doesn\'t know, are words (S426).',
    () {
      final words = wordsOf(
        entriesOf(const CodexAdapter(), 'codex/progress_notes.jsonl'),
      );

      expect(words.where((call) => call.$1 == 'probe · echo'), [
        ('probe · echo', 'hello', false),
      ]);
    },
  );

  test(
    'Given Grok\'s recorded turn that listed its folder (turn.jsonl), '
    'when its lines are read, '
    'then its shell call\'s words are the command, code (S426).',
    () {
      final words = wordsOf(entriesOf(const GrokAdapter(), 'grok/turn.jsonl'));

      expect(words, [('command', 'ls', true)]);
    },
  );

  test(
    'Given Grok\'s recorded search turn (search.jsonl), which found kiwi with its grep tool and plum.txt by name with its glob tool, '
    'when its lines are read, '
    'then its glob\'s pattern is code, as Claude\'s Glob\'s is, and its grep\'s pattern is words, as Claude\'s Grep\'s is (S426).',
    () {
      final words = wordsOf(
        entriesOf(const GrokAdapter(), 'grok/search.jsonl'),
      );

      expect(words, [('glob', '**/plum.txt', true), ('grep', 'kiwi', false)]);
    },
  );

  test(
    'Given Grok\'s recorded session that edited and deleted files (files.jsonl), its first call getMcpTools\'s, '
    'when its lines are read, '
    'then getMcpTools\'s words, of a tool Grok\'s adapter doesn\'t know, are words (S426).',
    () {
      final words = wordsOf(entriesOf(const GrokAdapter(), 'grok/files.jsonl'));

      expect(words.first, ('getMcpTools', 'cursor', false));
    },
  );

  group(
    'Given Antigravity\'s recorded session (probe.jsonl), with run_command calls, an invoke_subagent and a run_workflow,',
    () {
      group('when its lines are read,', () {
        late List<(String?, String?, bool?)> words;

        setUpAll(() {
          words = wordsOf(
            entriesOf(const AntigravityAdapter(), 'antigravity/probe.jsonl'),
          );
        });

        test(
          'then each run_command\'s words are its command, code (S426).',
          () {
            expect(words.where((call) => call.$1 == 'command'), [
              ('command', 'ls', true),
              ('command', 'ls', true),
              ('command', 'wc -l notes.txt', true),
              ('command', 'echo resumed', true),
              ('command', 'touch made.txt', true),
              ('command', 'touch denied.txt', true),
            ]);
          },
        );

        test(
          'then run_workflow\'s words, of a tool agy\'s adapter doesn\'t know, are words (S426).',
          () {
            expect(words.where((call) => call.$1 == 'run_workflow'), [
              (
                'run_workflow',
                'List files in current working directory',
                false,
              ),
            ]);
          },
        );
      });
    },
  );
}
