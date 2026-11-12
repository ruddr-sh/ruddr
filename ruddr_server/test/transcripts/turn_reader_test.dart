import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/page_lead.dart';
import 'package:test/test.dart';

/// Whose turn an item is in, read back from it to the chat's start as the
/// app reads turns (S74; thread.dart, entriesOf), for the rules the pages'
/// own tests don't reach (test/chats/page_lead_test.dart).
void main() {
  /// [kind]'s item [id] at [minute] past 10:00, with [toolCallId].
  ChatItem item(
    ChatItemKind kind,
    String id,
    int minute, {
    String? toolCallId,
  }) => ChatItem(
    id: id,
    kind: kind,
    toolCallId: toolCallId,
    truncated: false,
    running: false,
    queued: false,
    at: DateTime.utc(2026, 11, 11, 10, minute),
  );

  /// Whether the last of [items], oldest first, the whole chat, is in a
  /// turn of yours, read back from it, the chat made at [createdAt].
  bool turnOfLast(List<ChatItem> items, {DateTime? createdAt}) {
    final turn = TurnReader(createdAt: createdAt);
    for (final item in items.reversed) {
      if (turn.take(item) case final yours?) return yours;
    }
    return turn.atStart();
  }

  test(
    'Given your message, the agent\'s call of Bash, another agent\'s mail it read within that turn, then another call, '
    'when the last call\'s turn is read, '
    'then it is yours: the mail came with no words of the agent before it, and started none.',
    () {
      final yours = turnOfLast([
        item(ChatItemKind.userText, 'yours', 0),
        item(ChatItemKind.toolCall, 'call-1', 1, toolCallId: 'toolu_1'),
        item(ChatItemKind.fromAgent, 'mail', 2),
        item(ChatItemKind.toolCall, 'call-2', 3, toolCallId: 'toolu_2'),
      ]);

      expect(yours, isTrue);
    },
  );

  test(
    'Given another agent\'s mail, the agent\'s call toolu_suite in that turn, its words, then the notice of the job toolu_suite left running, then a call, '
    'when the last call\'s turn is read, '
    'then it is one you didn\'t start: the job\'s call was made in one.',
    () {
      final yours = turnOfLast([
        item(ChatItemKind.fromAgent, 'mail', 0),
        item(ChatItemKind.toolCall, 'suite', 1, toolCallId: 'toolu_suite'),
        item(ChatItemKind.assistantText, 'words', 2),
        item(ChatItemKind.notice, 'notice', 3, toolCallId: 'toolu_suite'),
        item(ChatItemKind.toolCall, 'call', 4, toolCallId: 'toolu_1'),
      ]);

      expect(yours, isFalse);
    },
  );

  test(
    'Given the agent\'s words, then the notice of a job whose call toolu_gone no item holds, then a call, '
    'when the last call\'s turn is read, '
    'then it is one you didn\'t start, as the app reads a notice whose call it doesn\'t hold.',
    () {
      final yours = turnOfLast([
        item(ChatItemKind.assistantText, 'words', 0),
        item(ChatItemKind.notice, 'notice', 1, toolCallId: 'toolu_gone'),
        item(ChatItemKind.toolCall, 'call', 2, toolCallId: 'toolu_1'),
      ]);

      expect(yours, isFalse);
    },
  );

  test(
    'Given a chat made at 10:30 from a session brought in, whose agent\'s words at 10:00 came before another agent\'s mail at 10:01 and a call, '
    'when the last call\'s turn is read, '
    'then it is yours: the turn started before the chat was made.',
    () {
      final yours = turnOfLast([
        item(ChatItemKind.assistantText, 'words', 0),
        item(ChatItemKind.fromAgent, 'mail', 1),
        item(ChatItemKind.toolCall, 'call', 2, toolCallId: 'toolu_1'),
      ], createdAt: DateTime.utc(2026, 11, 11, 10, 30));

      expect(yours, isTrue);
    },
  );

  test(
    'Given a chat whose first items are two calls of the agent\'s, '
    'when the last call\'s turn is read, '
    'then it is yours, as what comes before a chat\'s first turn is.',
    () {
      final yours = turnOfLast([
        item(ChatItemKind.toolCall, 'call-1', 0, toolCallId: 'toolu_1'),
        item(ChatItemKind.toolCall, 'call-2', 1, toolCallId: 'toolu_2'),
      ]);

      expect(yours, isTrue);
    },
  );
}
