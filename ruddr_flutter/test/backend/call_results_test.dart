import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/thread_races_test.dart' as races;
import '../support/fake_api.dart';

/// Claude's call of dart test in Search's transcript, with no result yet, as
/// the server brings it.
final dartTest = wire.ChatItem(
  id: 'i-dart-test',
  kind: wire.ChatItemKind.toolCall,
  toolName: 'Bash',
  toolSummary: 'dart test',
  toolCallId: 'toolu-dart-test',
  at: DateTime.utc(2026, 11, 6, 14, 20),
  truncated: false,
  running: true,
  queued: false,
);

/// What dart test printed: the call's result, by its id.
final dartTestResult = wire.ChatItem(
  id: 'i-dart-test-result',
  kind: wire.ChatItemKind.toolResult,
  toolCallId: 'toolu-dart-test',
  text: '00:04 +12: All tests passed!',
  at: DateTime.utc(2026, 11, 6, 14, 21),
  truncated: false,
  running: false,
  queued: false,
);

/// Search's call of dart test, as its thread over [container] holds it.
ToolCall dartTestIn(ProviderContainer container) => container
    .read(threadProvider(races.search))
    .items
    .whereType<ToolCall>()
    .single;

void main() {
  test("Given Search's thread open, "
      "when the stream brings Claude's call of dart test, "
      'then the call runs.', () async {
    final api = FakeApi();
    final container = await races.openSearch(api);

    await races.bring(api, [dartTest]);

    expect(dartTestIn(container).running, isTrue);
  });

  test("Given Search's thread with Claude's call of dart test from its "
      'stream, '
      'when the stream brings its result, '
      'then the call has ended.', () async {
    final api = FakeApi();
    final container = await races.openSearch(api);
    await races.bring(api, [dartTest]);

    await races.bring(api, [dartTestResult]);

    expect(dartTestIn(container).running, isFalse);
  });

  test("Given Search's thread opening, its newest page on its way, "
      "when the stream brings dart test's result before the page comes in "
      'with the call running on it, '
      'then the call has ended.', () async {
    final api = races.HeldPages()..hold = true;
    final container = await races.openSearch(api);

    await races.bring(api, [dartTestResult]);
    await api.letIn(0, wire.ChatPage(items: [dartTest]));

    expect(dartTestIn(container).running, isFalse);
  });
}
