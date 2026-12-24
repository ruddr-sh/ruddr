import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// An agent's lines across its chat's transcripts (S674): those of one it
/// was on before stand before those of the next, whichever is read first,
/// and an earlier session's before all of its terminal's.
void main() {
  const second = Duration(seconds: 1);

  /// Puts [run], at rest on [terminal], at work on your message there, its
  /// line read (mechanics only).
  void worksOnYours(AgentRun run, String terminal) {
    run.ask(const YourMessage());
    run
      ..ask(Sending(terminal, ask: run.lastAsk, form: 'fix the parser'))
      ..ask(LaneAnswered(terminal, ask: run.lastAsk))
      ..ask(Reported(terminal, AgentState.working))
      ..pass(second)
      ..ask(Took(terminal, form: 'fix the parser', at: run.now, line: 'yours'))
      ..ask(TurnBegan(terminal, at: run.now));
  }

  group(
    'Given a chat started fresh, its new session on "t2", at work on your first message there,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const StartFresh(), const ProcessEnded('t1')]);
        run
          ..askAll([
            Launched(run.attempt, 't2'),
            const SessionKnown('t2'),
            const Reported('t2', AgentState.idle),
          ])
          ..transcripts.clear()
          ..transcripts.add('/scratch/fresh.jsonl');
        worksOnYours(run, 't2');
      });

      test(
        'when its session before\'s last end is read back, '
        'then it works still, its turn open.',
        () {
          run.ask(
            TurnEnded(
              't2',
              at: machineEpoch.subtract(const Duration(hours: 1)),
              place: const TranscriptPlace(AgentRun.transcript, 9000),
              read: true,
            ),
          );

          expect(
            (run.record.atWork, run.record.liveTurns.length),
            (true, 1),
          );
        },
      );

      test(
        'when its session before\'s last end is read back, and its own turn ends, '
        'then it is Resting.',
        () {
          run
            ..ask(
              TurnEnded(
                't2',
                at: machineEpoch.subtract(const Duration(hours: 1)),
                place: const TranscriptPlace(AgentRun.transcript, 9000),
                read: true,
              ),
            )
            ..pass(second)
            ..ask(TurnEnded('t2', at: run.now))
            ..ask(const Reported('t2', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given an agent at work on "t1" as the server stopped, '
    'and moved by a `/clear` to a second transcript and by another to a third while it was down,',
    () {
      const cleared = '/scratch/cleared.jsonl';
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1');
        worksOnYours(run, 't1');
        run
          ..transcripts.addAll([cleared, '/scratch/cleared-again.jsonl'])
          ..pass(second);
      });

      test(
        'when the second\'s last end is read back, '
        'then its turn is over.',
        () {
          run.ask(
            TurnEnded(
              't1',
              at: run.now,
              place: const TranscriptPlace(cleared, 300),
              read: true,
            ),
          );

          expect(
            (run.record.atWork, run.record.liveTurns.length),
            (false, 0),
          );
        },
      );

      test(
        'when a turn begins on the third, and the second\'s last end is read back after it, '
        'then it works still.',
        () {
          run
            ..ask(TurnBegan('t1', at: run.now))
            ..ask(
              TurnEnded(
                't1',
                at: run.now,
                place: const TranscriptPlace(cleared, 300),
                read: true,
              ),
            );

          expect(run.record.atWork, isTrue);
        },
      );
    },
  );
}
