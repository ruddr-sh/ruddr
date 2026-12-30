import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

/// Where a turn starts and where it ends, as the server tells each that has no
/// line of its own in the chat (S966): what Ruddr typed in by itself, and the
/// agent's lone `·`.
void main() {
  /// The item [id] of [kind], as it comes (mechanics only).
  wire.ChatItem told(wire.ChatItemKind kind, {required String id}) =>
      wire.ChatItem(
        id: id,
        at: DateTime.utc(2026, 12, 29, 10),
        kind: kind,
        queued: false,
        truncated: false,
        running: false,
      );

  test('Given the item of an agent\'s lone `·`, '
      'when it comes, '
      'then the thread has it as the quiet end of its turn.', () {
    final item = itemOf(told(wire.ChatItemKind.quietEnd, id: 'dot-1'));

    expect(item, isA<QuietEnd>().having((it) => it.id, 'id', 'dot-1'));
  });

  test('Given the item of a unit\'s step that Ruddr typed in, '
      'when it comes, '
      'then the thread has it as the quiet start of its turn.', () {
    final item = itemOf(told(wire.ChatItemKind.quietStart, id: 'step-1'));

    expect(item, isA<QuietStart>().having((it) => it.id, 'id', 'step-1'));
  });

  test('Given an app from before such items, whose client knows no such kind, '
      'when one comes, '
      'then its thread leaves it out.', () {
    final item = itemOf(
      told(wire.ChatItemKind.fromJson('a kind from after it'), id: 'dot-1'),
    );

    expect(item, isNull);
  });
}
