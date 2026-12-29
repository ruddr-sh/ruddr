import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart' show stopReason;

import '../support/wire_fixtures.dart';

// A stop's line as the server's wire says it (S747; chat.md): why its agent
// stopped, which agent it was, and when; and when a stop that stands began,
// as its row says it.

/// [item]'s id, time and agent, whether it's the server's line of a stop
/// that's over, and its words, as said of [agent].
Object? lineOf(ThreadItem? item, AgentDescriptor agent) => switch (item) {
  Stopped(
    :final id,
    :final at,
    agent: final who,
    :final kept,
    :final went,
    :final stop,
    :final interruption,
    :final startLimit,
  ) =>
    (
      id,
      at,
      who,
      kept && went,
      stopReason(
        stop,
        agent,
        interruption: interruption,
        startLimit: startLimit,
      ),
    ),
  _ => item,
};

void main() {
  final stoppedAt = DateTime.utc(2026, 11, 6, 14, 30);

  test("Given the server's line of Codex's own dialog at 14:30, now over, "
      'when the app maps it, '
      "then the thread's item is that stop's line, Codex's.", () {
    final item = itemOf(
      itemOfKind(wire.ChatItemKind.stopped).copyWith(
        id: 'stop:1793975400000',
        at: stoppedAt,
        stop: wire.StopLine(
          kind: wire.AgentStop.ownDialog,
          agentKind: wire.AgentKind.codex,
        ),
        wentAt: DateTime.utc(2026, 11, 6, 14, 40),
      ),
    );

    expect(lineOf(item, FakeAgents.codex), (
      'stop:1793975400000',
      stoppedAt,
      AgentKind.codex,
      true,
      "Blocked at Codex's own dialog",
    ));
  });

  test("Given the server's line of a start given 300 s that told nothing, "
      'when the app maps it, '
      'then it reads It wasn\'t ready within 5 min.', () {
    final item = itemOf(
      itemOfKind(wire.ChatItemKind.stopped).copyWith(
        id: 'stop:1793975400000',
        at: stoppedAt,
        stop: wire.StopLine(
          kind: wire.AgentStop.noStatus,
          agentKind: wire.AgentKind.claude,
          startLimitSeconds: 300,
        ),
      ),
    );

    expect(lineOf(item, FakeAgents.claude), (
      'stop:1793975400000',
      stoppedAt,
      AgentKind.claude,
      true,
      "It wasn't ready within 5 min",
    ));
  });

  test(
    "Given the server's line of Grok's stop on GPT-6 Luna, which its plan leaves out, "
    'when the app maps it, '
    'then it reads as its card did.',
    () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.stopped).copyWith(
          id: 'stop:1793975400000',
          at: stoppedAt,
          stop: wire.StopLine(
            cause: wire.InterruptionCause.notInPlan,
            model: 'GPT-6 Luna',
            agentKind: wire.AgentKind.grok,
          ),
        ),
      );
      final card = chatOf(
        retryFixRow(kind: wire.AgentKind.grok).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.notInPlan,
            model: 'GPT-6 Luna',
            waitsForYouSince: stoppedAt,
          ),
        ),
      );

      expect(lineOf(item, FakeAgents.grok), (
        'stop:1793975400000',
        stoppedAt,
        const AgentKind('grok'),
        true,
        stopReason(
          card.stop!,
          FakeAgents.grok,
          interruption: card.interruption,
        ),
      ));
    },
  );

  test("Given Retry fix's row, stopped on an error since 14:30, "
      'when the app maps it, '
      'then its stop began at 14:30.', () {
    final chat = chatOf(
      retryFixRow(stopped: wire.AgentStop.error).copyWith(stoppedAt: stoppedAt),
    );

    expect(chat.stoppedAt, stoppedAt);
  });

  test("Given Retry fix's row, stopped on an error since 14:30, "
      'when the app names its card, '
      "then the card has the id of the server's line of that stop.", () {
    final chat = chatOf(
      retryFixRow(stopped: wire.AgentStop.error).copyWith(stoppedAt: stoppedAt),
    );

    expect(Stopped.idOf(chat.stoppedAt!), 'stop:1793975400000');
  });
}
