import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart' show typingsOf;

/// What's held for an agent at rest, once hc is back with it (S938): what hc
/// refused goes in, as a `/compact` it refused does (S708), and what hc was
/// asked to type is never typed again.
void main() {
  /// "t1" as hc's snapshot has it, its agent at rest.
  HcTerminal atRest(AgentRun run) => HcTerminal(
    't1',
    createdAt: machineEpoch,
    attempt: run.attempt,
    status: AgentState.idle,
  );

  group(
    'Given a message held for a Claude that comes to rest on "t1", which hc refused to type,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..askAll([
            const Launched(1, 't1'),
            const SessionKnown('t1'),
            const YourMessage(),
            const Reported('t1', AgentState.idle),
          ]);
        run
          ..ask(NotTyped('t1', ask: run.lastAsk))
          ..effects.clear();
      });

      test(
        'when the server restarts, '
        'then it goes in once (S938).',
        () {
          run.restart([atRest(run)]);

          expect(typingsOf(run, 't1'), [Typing.held]);
        },
      );

      test(
        'when hc goes and comes back while the server runs, '
        'then it goes in once (S938).',
        () {
          run.hcBack([atRest(run)]);

          expect(typingsOf(run, 't1'), [Typing.held]);
        },
      );

      test(
        'when the server restarts, its agent waiting on you, '
        'then it stays held (S755).',
        () {
          run.restart([
            HcTerminal(
              't1',
              createdAt: machineEpoch,
              attempt: run.attempt,
              status: AgentState.blocked,
              asks: true,
            ),
          ]);

          expect([typingsOf(run, 't1'), run.record.held], [<Typing>[], 1]);
        },
      );
    },
  );

  group(
    'Given a message held for a Claude that comes to rest on "t1", hc asked to type it and yet to answer,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..askAll([
            const Launched(1, 't1'),
            const SessionKnown('t1'),
            const YourMessage(),
            const Reported('t1', AgentState.idle),
          ]);
        run
          ..ask(
            Sending('t1', ask: run.lastAsk, form: 'fix the parser', held: 1),
          )
          ..effects.clear();
      });

      test(
        'when the server restarts, '
        'then nothing is typed (S207).',
        () {
          run.restart([atRest(run)]);

          expect(typingsOf(run, 't1'), isEmpty);
        },
      );
    },
  );
}
