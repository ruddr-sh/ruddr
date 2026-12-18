import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/wire_fixtures.dart';

// A model its plan leaves out, on the wire (S506, A348): a Grok turn on a
// model the plan doesn't include stops on Grok's screen, hc telling its
// agent in error, which the server reads as the chat's interruption, by
// the model as Grok names it, waiting for you at once, with no stop of the
// row's own; that screen is the plan's, never a dialog of the agent's. A server from before S506 tells no interruption, and the chat
// reads its plain stop at that screen, as it did.

void main() {
  test(
    "Given a Grok row whose turn stopped as GPT-6 Luna isn't in its plan, hc saying its agent is in error, waiting for you since 16:10, "
    'when the app maps it, '
    'then its chat stopped interrupted, as GPT-6 Luna is not in its plan.',
    () {
      final chat = chatOf(
        retryFixRow(
          kind: wire.AgentKind.grok,
          status: statusOf(wire.AgentState.error),
        ).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.notInPlan,
            model: 'GPT-6 Luna',
            since: DateTime(2026, 11, 12, 16, 10),
            waitsForYouSince: DateTime(2026, 11, 12, 16, 10),
          ),
        ),
      );

      expect(
        (
          chat.state,
          chat.stop,
          chat.interruption?.cause,
          chat.interruption?.model,
        ),
        (
          AgentState.stopped,
          AgentStop.interrupted,
          InterruptionCause.notInPlan,
          'GPT-6 Luna',
        ),
      );
    },
  );

  test(
    "Given a Grok row blocked at its plan's screen, its turn stopped as GPT-6 Luna isn't in its plan, waiting for you since 16:10, with its screen, "
    'when the app maps it, '
    'then its chat stopped interrupted, never at its own dialog.',
    () {
      final chat = chatOf(
        retryFixRow(
          kind: wire.AgentKind.grok,
          status: statusOf(wire.AgentState.blocked, blockKind: 'question'),
        ).copyWith(
          interruption: wire.Interruption(
            cause: wire.InterruptionCause.notInPlan,
            model: 'GPT-6 Luna',
            since: DateTime(2026, 11, 12, 16, 10),
            waitsForYouSince: DateTime(2026, 11, 12, 16, 10),
          ),
        ),
        screen: 'GPT-6 Luna is not included in your weekly usage.',
      );

      expect(
        (chat.state, chat.stop),
        (AgentState.stopped, AgentStop.interrupted),
      );
    },
  );

  test(
    "Given a Grok row blocked at its plan's screen from a server before S506, which tells no interruption, "
    'when the app maps it, '
    'then its chat stopped at its own dialog, as it did.',
    () {
      final chat = chatOf(
        retryFixRow(
          kind: wire.AgentKind.grok,
          status: statusOf(wire.AgentState.blocked, blockKind: 'question'),
        ),
        screen: 'GPT-6 Luna is not included in your weekly usage.',
      );

      expect(
        (chat.state, chat.stop, chat.interruption),
        (AgentState.stopped, AgentStop.ownDialog, null),
      );
    },
  );
}
