import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

/// The agent's words as the server tells them, a message to you or not (S941).
void main() {
  /// The agent's words with [toYou] as the server tells it, as the thread holds
  /// them (mechanics only).
  ThreadItem? wordsTold({required bool? toYou}) => itemOf(
    wire.ChatItem(
      id: 'words-1',
      at: DateTime.utc(2026, 12, 29, 1, 5),
      kind: wire.ChatItemKind.assistantText,
      queued: false,
      truncated: false,
      running: false,
      text: 'Two drafts still have the old wording.',
      toYou: toYou,
    ),
  );

  test('Given words that end a turn your note began, '
      'when they come, '
      'then the thread has them as a message to you.', () {
    final item = wordsTold(toYou: true);

    expect(item, isA<AgentMessage>().having((it) => it.toYou, 'toYou', isTrue));
  });

  test(
    'Given words that say nothing of it, as a server from before tells them, '
    'when they come, '
    'then the thread has them as the agent\'s own.',
    () {
      final item = wordsTold(toYou: null);

      expect(
        item,
        isA<AgentMessage>().having((it) => it.toYou, 'toYou', isFalse),
      );
    },
  );
}
