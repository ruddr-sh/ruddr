import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/wire_fixtures.dart';

// The step the server's one machine decides for a chat's live line, as the
// app reads it from the chat's row (S336, A227; chat.md, *One machine
// decides it*, 3): the line draws it, and a row with none, or with a step
// of a kind the app doesn't know, leaves the line to the thread
// (startup.md, *The wire only grows*).

/// Retry fix's row at work, its step [step].
wire.ChatListRow atWorkWith(wire.ChatStep? step) => retryFixRow(
  kind: wire.AgentKind.codex,
  status: statusOf(wire.AgentState.working),
).copyWith(step: step);

void main() {
  test(
    "Given Retry fix's row at work, its step its call of dart test, which runs, "
    'when the app maps it, '
    'then its chat names that call, by its command, in its own thread.',
    () {
      final chat = chatOf(
        atWorkWith(
          wire.ChatStep(
            kind: wire.ChatStepKind.call,
            text: 'dart test',
            item: wire.ChatItem(
              id: 'call-dart-test',
              at: DateTime.utc(2026, 11, 6, 14, 30, 58),
              kind: wire.ChatItemKind.toolCall,
              toolName: 'exec_command',
              toolSummary: 'dart test',
              toolCallId: 'call-dart-test',
              running: true,
              truncated: false,
              queued: false,
            ),
          ),
        ),
      );

      expect(
        switch (chat.step) {
          StepCall(item: final ToolCall call, :final thread) => (
            summary: call.summary,
            running: call.running,
            thread: thread,
          ),
          _ => null,
        },
        (summary: 'dart test', running: true, thread: null),
      );
    },
  );

  test(
    "Given Retry fix's row at work, its step its words Renaming the files in its thread 4, "
    'when the app maps it, '
    'then its chat says those words in thread 4.',
    () {
      final chat = chatOf(
        atWorkWith(
          wire.ChatStep(
            kind: wire.ChatStepKind.words,
            text: 'Renaming the files',
            threadId: 4,
          ),
        ),
      );

      expect(
        chat.step,
        const StepWords('Renaming the files', thread: ChatThreadId(4)),
      );
    },
  );

  test(
    "Given Retry fix's row at work, its step its poll of sleep 10; echo waited, which its poll marks as code, "
    'when the app maps it, '
    'then its chat waits on sleep 10; echo waited, as code (S426).',
    () {
      final chat = chatOf(
        atWorkWith(
          wire.ChatStep(
            kind: wire.ChatStepKind.waits,
            text: 'sleep 10; echo waited',
            item: wire.ChatItem(
              id: 'call-poll',
              at: DateTime.utc(2026, 11, 6, 14, 30, 59),
              kind: wire.ChatItemKind.toolCall,
              toolName: 'exec',
              toolSummary:
                  'const r = await tools.write_stdin({session_id: 9292});',
              toolSummaryCode: true,
              toolCallId: 'call-poll',
              running: true,
              noStep: true,
              waitsOn: 'sleep 10; echo waited',
              waitsOnCode: true,
              truncated: false,
              queued: false,
            ),
          ),
        ),
      );

      expect(chat.step, const StepWaits('sleep 10; echo waited', code: true));
    },
  );

  test(
    "Given Retry fix's row at work, its step of a kind the app doesn't know, from a newer server, "
    'when the app maps it, '
    'then its chat has no step, its line read from its thread.',
    () {
      final chat = chatOf(
        atWorkWith(
          wire.ChatStep(kind: wire.ChatStepKind.unknown, text: 'Rewinding'),
        ),
      );

      expect(chat.step, isNull);
    },
  );

  test('Given a row at work on each kind of step, each since 14:30:55, '
      'when the app maps them, '
      'then each chat is on its step since then (S699).', () {
    final since = DateTime.utc(2026, 11, 6, 14, 30, 55);
    final call = wire.ChatItem(
      id: 'call-dart-test',
      at: DateTime.utc(2026, 11, 6, 14, 30, 50),
      kind: wire.ChatItemKind.toolCall,
      toolName: 'exec_command',
      toolSummary: 'dart test',
      toolCallId: 'call-dart-test',
      running: true,
      truncated: false,
      queued: false,
    );

    final steps = [
      for (final step in [
        wire.ChatStep(
          kind: wire.ChatStepKind.words,
          text: 'Renaming the files',
          since: since,
        ),
        wire.ChatStep(
          kind: wire.ChatStepKind.call,
          text: 'dart test',
          item: call,
          since: since,
        ),
        wire.ChatStep(
          kind: wire.ChatStepKind.waits,
          text: 'sleep 10; echo waited',
          since: since,
        ),
        wire.ChatStep(kind: wire.ChatStepKind.thinking, since: since),
        wire.ChatStep(kind: wire.ChatStepKind.working, since: since),
      ])
        chatOf(atWorkWith(step)).step,
    ];

    expect(
      [for (final step in steps) (step.runtimeType, step?.since)],
      [
        (StepWords, since),
        (StepCall, since),
        (StepWaits, since),
        (StepThinking, since),
        (StepWorking, since),
      ],
    );
  });
}
