import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudeReply;

/// A turn the owner didn't start ends with `·` alone, which Ruddr drops
/// (quiet.md, The lone `·`; S53): both adapters read an agent's message
/// whose whole text, trimmed, is `·` as no chat item. Anything else stays
/// the agent's words.
void main() {
  group('Given single Claude lines,', () {
    const adapter = ClaudeAdapter();
    final at = DateTime.utc(2026, 11, 10, 8);

    test(
      'when Claude\'s reply of `·` alone between line breaks is read, '
      'then it is no item, only its request\'s context.',
      () {
        final entry = adapter.parse(
          claudeReply('dot-1', '\n·\n', at, tokens: 40000),
        );

        expect(switch (entry) {
          ContextEntry(:final reading) => reading.tokens,
          _ => null,
        }, 40000);
      },
    );

    test(
      'when Claude\'s reply of `·` alone is read with its request\'s context, '
      'then it says that its agent has nothing more for you (S941).',
      () {
        final entry = adapter.parse(
          claudeReply('dot-1', '·', at, tokens: 40000),
        );

        expect(entry.saysNothing, isTrue);
      },
    );

    test(
      'when Claude\'s reply of `·` with other words is read, '
      'then it is the agent\'s words, as written.',
      () {
        final entry = adapter.parse(
          claudeReply('words-1', '· Tests pass.', at, tokens: 40000),
        );

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.text),
            _ => null,
          },
          (ChatItemKind.assistantText, '· Tests pass.'),
        );
      },
    );
  });

  group('Given single Codex lines,', () {
    const adapter = CodexAdapter();

    String agentMessage(String text) => jsonEncode({
      'timestamp': '2026-11-10T08:00:00.000Z',
      'type': 'event_msg',
      'payload': {
        'type': 'item_completed',
        'item': {
          'type': 'AgentMessage',
          'id': 'msg_1',
          'content': [
            {'text': text},
          ],
        },
      },
    });

    test(
      'when an agent message of `·` alone is read, '
      'then it is skipped.',
      () {
        expect(adapter.parse(agentMessage('·')), isA<Skipped>());
      },
    );

    test(
      'when an agent message of `·` with other words is read, '
      'then it is the agent\'s words, as written.',
      () {
        final entry = adapter.parse(agentMessage('· Tests pass.'));

        expect(
          switch (entry) {
            ItemEntry(:final item) => (item.kind, item.text),
            _ => null,
          },
          (ChatItemKind.assistantText, '· Tests pass.'),
        );
      },
    );
  });
}
