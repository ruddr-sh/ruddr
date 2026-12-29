import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

/// An ask you sent an agent with the words its box came with, as the server
/// tells it (S900).
void main() {
  /// The item [kind] tells, as the thread holds it (mechanics only).
  ThreadItem? itemOfKind(wire.ChatItemKind kind) => itemOf(
    wire.ChatItem(
      id: 'ask-1',
      at: DateTime.utc(2026, 12, 28, 14),
      kind: kind,
      queued: false,
      truncated: false,
      running: false,
      text: 'Work on #5: read it, then show me your plan.',
    ),
  );

  test('Given an ask sent as its box came, '
      'when it comes, '
      'then the thread has it as your ask.', () {
    final item = itemOfKind(wire.ChatItemKind.yourAsk);

    expect(item, isA<YourAsk>().having((it) => it.id, 'id', 'ask-1'));
  });

  test('Given an app from before such asks, which reads their kind as unknown, '
      'when one comes, '
      'then its thread leaves it out.', () {
    final item = itemOfKind(wire.ChatItemKind.unknown);

    expect(item, isNull);
  });
}
