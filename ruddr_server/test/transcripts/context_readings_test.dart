import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Each context reading among [entries], in order: an item's or a line's
/// of its own.
List<(int, String?, int?, DateTime)> readingsOf(
  Iterable<TranscriptEntry> entries,
) => [
  for (final entry in entries)
    if (switch (entry) {
          ItemEntry(:final context?) => context,
          ContextEntry(:final reading) => reading,
          _ => null,
        }
        case final reading?)
      (reading.tokens, reading.model, reading.window, reading.at),
];

void main() {
  group(
    'Given the compacted Claude probe transcript (fixtures/README.md),',
    () {
      group('when its lines are read,', () {
        late List<TranscriptEntry> entries;

        setUpAll(() {
          entries = entriesOf(const ClaudeAdapter(), 'claude/compacted.jsonl');
        });

        test(
          'then each reply\'s lines tell the context its request read, input, cache creation and cache read tokens together, and the model.',
          () {
            expect(readingsOf(entries), [
              (
                44362,
                'claude-haiku-5-5',
                null,
                DateTime.utc(2026, 11, 8, 7, 24, 3, 336),
              ),
              (
                44362,
                'claude-haiku-5-5',
                null,
                DateTime.utc(2026, 11, 8, 7, 24, 4, 924),
              ),
              (
                45718,
                'claude-haiku-5-5',
                null,
                DateTime.utc(2026, 11, 8, 7, 24, 42, 20),
              ),
              (
                45718,
                'claude-haiku-5-5',
                null,
                DateTime.utc(2026, 11, 8, 7, 24, 42, 89),
              ),
            ]);
          },
        );

        test(
          'then the compaction line says manual, with the context before and after it as Claude counted them.',
          () {
            expect(
              [
                for (final item in itemsOf(entries))
                  if (item.kind == ChatItemKind.compaction)
                    (item.id, item.text, item.contextBefore, item.contextAfter),
              ],
              [('7ed30a14-dc95-4130-abfd-a48f0765cc47', 'manual', 47224, 8033)],
            );
          },
        );
      });
    },
  );

  group(
    'Given a Claude error line Claude Code wrote itself, its usage counting no tokens,',
    () {
      late String line;

      setUp(() {
        line = jsonEncode({
          'type': 'assistant',
          'uuid': 'e1',
          'timestamp': '2026-11-08T07:00:00Z',
          'isApiErrorMessage': true,
          'message': {
            'model': '<synthetic>',
            'id': 'msg_e1',
            'content': [
              {'type': 'text', 'text': 'API Error'},
            ],
            'usage': {
              'input_tokens': 0,
              'cache_creation_input_tokens': 0,
              'cache_read_input_tokens': 0,
            },
          },
        });
      });

      test('when it is read, '
          'then it tells no context.', () {
        final entry = const ClaudeAdapter().parse(line);

        expect(readingsOf([entry]), isEmpty);
      });
    },
  );

  group('Given the compacted Codex probe transcript (fixtures/README.md),', () {
    group('when its lines are read,', () {
      late List<TranscriptEntry> entries;

      setUpAll(() {
        entries = entriesOf(const CodexAdapter(), 'codex/compacted.jsonl');
      });

      test(
        'then each token count tells its last request\'s input against the model\'s window, and the empty one after the compaction tells none.',
        () {
          expect(readingsOf(entries), [
            (23048, null, 258400, DateTime.utc(2026, 11, 8, 7, 25, 50, 746)),
            (23116, null, 258400, DateTime.utc(2026, 11, 8, 7, 25, 54, 147)),
          ]);
        },
      );

      test(
        'then the compaction line tells no context of its own.',
        () {
          expect(
            [
              for (final item in itemsOf(entries))
                if (item.kind == ChatItemKind.compaction)
                  (item.id, item.contextBefore, item.contextAfter),
            ],
            [('01a1ba0c-9c2d-7080-997b-8aee8665fdc0', null, null)],
          );
        },
      );
    });
  });
}
