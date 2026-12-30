import 'dart:convert';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import 'support/subagent_sessions.dart';

/// A subagent's own transcript, read as a chat's by its agent's adapter, made
/// for one (S976; chat.md, *What runs under its agent*): what it was asked is
/// its agent's message, and a chat's own adapter still leaves its lines out. On
/// S974's and S975's probes of Claude Code 2.1.358 and Codex 0.180.0.
void main() {
  List<ChatItem> itemsBy(TranscriptAdapter adapter, Iterable<String> lines) => [
    for (final line in lines)
      if (adapter.parse(line) case ItemEntry(:final item, :final after)) ...[
        item,
        ...after,
      ],
  ];

  List<String> claudeLines(String name, String id) => Kit.named(
    'claude',
  ).lines('transcripts/$name/subagents/agent-$id.jsonl');

  /// Those of [thread]'s rollout past the copy of its agent's history.
  Iterable<String> codexOwnLines(String thread) {
    final lines = Kit.named('codex').lines(codexRecordingOf(thread));
    final first = jsonDecode(lines.first) as Map<String, Object?>;
    final from =
        (first['payload']! as Map)['subagent_history_start_ordinal'] as int;
    return lines.where(
      (line) => ((jsonDecode(line) as Map)['ordinal'] as int) >= from,
    );
  }

  test(
    'Given the transcript of Claude\'s subagent "Count the notes", '
    'when a chat\'s own adapter reads it, '
    'then it draws none of it.',
    () {
      expect(
        itemsBy(const ClaudeAdapter(), claudeLines('subagents', claudeCounts)),
        isEmpty,
      );
    },
  );

  group(
    'Given the transcript of Claude\'s subagent "Count the notes", which started one of its own, ran `sleep 15` and answered,',
    () {
      group('when an adapter made for a subagent reads it,', () {
        late List<ChatItem> items;

        setUpAll(() {
          items = itemsBy(
            const ClaudeAdapter(ofSubagent: true),
            claudeLines('subagents', claudeCounts),
          );
        });

        test('then what it was asked comes first, from its agent.', () {
          expect(
            (items.first.kind, items.first.text!.split(' ').take(3).join(' ')),
            (ChatItemKind.fromAgent, 'First start one'),
          );
        });

        test('then its calls and its answer follow, in their order.', () {
          expect(
            [
              for (final item in items)
                if (item.kind == ChatItemKind.toolCall)
                  item.toolAsCalled
                else if (item.kind == ChatItemKind.assistantText)
                  'answer',
            ].join(', '),
            'Agent, Bash, answer',
          );
        });
      });
    },
  );

  test(
    'Given a message sent to Claude\'s subagent "Read one note" after it ended, in the words Claude Code puts around it, '
    'when an adapter made for a subagent reads its transcript, '
    'then that message is from its agent, in its own words alone.',
    () {
      final asked = itemsBy(
        const ClaudeAdapter(ofSubagent: true),
        claudeLines('subagent_again', 'aa56a5110ce0cde86'),
      ).where((item) => item.kind == ChatItemKind.fromAgent);

      expect(
        asked.last.text,
        'Run sleep 8 with the Bash tool, and reply with the word of two.txt.',
      );
    },
  );

  group(
    'Given the rollout of Codex\'s subagent count_txt, given a task, a second, then a message and a third,',
    () {
      group('when an adapter made for a subagent reads its own lines,', () {
        late List<ChatItem> asked;

        setUpAll(() {
          asked = [
            for (final item in itemsBy(
              const CodexAdapter(ofSubagent: true),
              codexOwnLines(codexCountsAgain),
            ))
              if (item.kind == ChatItemKind.fromAgent) item,
          ];
        });

        test('then each is from its agent, its words encrypted.', () {
          expect(
            [for (final item in asked) (item.text, item.encrypted)],
            [('', true), ('', true), ('', true), ('', true)],
          );
        });
      });
    },
  );

  test(
    'Given the rollout of Codex\'s subagent count_txt, whose lines before its ordinal 19 copy its agent\'s history, '
    'when an adapter told so reads it whole, '
    'then it draws what its own lines alone draw.',
    () {
      final whole = itemsBy(
        const CodexAdapter(ofSubagent: true, ownFrom: 19),
        Kit.named('codex').lines(codexRecordingOf(codexCounts)),
      );

      expect(
        [for (final item in whole) item.id],
        [
          for (final item in itemsBy(
            const CodexAdapter(ofSubagent: true),
            codexOwnLines(codexCounts),
          ))
            item.id,
        ],
      );
    },
  );

  test(
    'Given a task Codex wrote its subagent in plain text, "Count the .txt files.", '
    'when an adapter made for a subagent reads it, '
    'then it\'s drawn in those words, and starts its turn.',
    () {
      final entry = const CodexAdapter(ofSubagent: true).parse(
        jsonEncode({
          'timestamp': '2026-12-29T18:29:51.888Z',
          'ordinal': 25,
          'type': 'response_item',
          'payload': {
            'type': 'agent_message',
            'id': 'amsg_1',
            'content': [
              {
                'type': 'input_text',
                'text':
                    'Message Type: NEW_TASK\nTask name: /root/count_txt\n'
                    'Sender: /root\nPayload:\nCount the .txt files.',
              },
            ],
          },
        }),
      );

      expect(
        (
          (entry as ItemEntry).item.text,
          entry.item.encrypted,
          turnStartOf(entry),
        ),
        (
          'Count the .txt files.',
          null,
          DateTime.utc(2026, 12, 29, 18, 29, 51, 888),
        ),
      );
    },
  );
}
