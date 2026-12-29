import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// An agent whose transcript tells nothing of its turns (S778): where its
/// file is nowhere to be read, hc's word that it rests ends them; and a usage
/// limit a switch got past closes once its agent worked on the other
/// subscription, whatever its transcript says. One whose file moved keeps
/// each place in it.
void main() {
  const second = Duration(seconds: 1);

  group(
    'Given a resting agent on "t1" whose transcript is nowhere, your message typed into it at 09:00:01, and hc saying it works,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..pass(second)
          ..ask(const YourMessage());
        run
          ..ask(Sending('t1', ask: run.lastAsk, form: 'your message'))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working))
          ..pass(second);
      });

      test(
        'when hc says it rests, with no line of its transcript to read, '
        'then it is Resting.',
        () {
          run
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(RestedUnread('t1', at: run.now));

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when hc says it rests, and it works again before that is told, as on a message it had queued, '
        'then that message\'s turn is still to come.',
        () {
          final restedAt = run.now;
          run
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(const Reported('t1', AgentState.working))
            ..ask(RestedUnread('t1', at: restedAt));

          expect(
            [
              run.phase,
              for (final ask in run.record.liveAsks) ask.form,
            ],
            [AgentPhase.working, 'your message'],
          );
        },
      );

      test(
        'when hc says it rests, and your next message goes in before that is told, '
        'then that message\'s turn is still to come.',
        () {
          final restedAt = run.now;
          run
            ..ask(const Reported('t1', AgentState.idle))
            ..pass(second)
            ..ask(const YourMessage());
          run
            ..ask(Sending('t1', ask: run.lastAsk, form: 'your next message'))
            ..ask(LaneAnswered('t1', ask: run.lastAsk))
            ..ask(RestedUnread('t1', at: restedAt));

          expect(
            [for (final ask in run.record.liveAsks) ask.form],
            ['your next message'],
          );
        },
      );

      test(
        'when hc says it rests with nothing to read, and your next message goes in and hc says it rests again, '
        'then it is Resting.',
        () {
          run
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(RestedUnread('t1', at: run.now))
            ..pass(second)
            ..ask(const YourMessage());
          run
            ..ask(Sending('t1', ask: run.lastAsk, form: 'your next message'))
            ..ask(LaneAnswered('t1', ask: run.lastAsk))
            ..ask(const Reported('t1', AgentState.working))
            ..pass(second)
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(RestedUnread('t1', at: run.now));

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given an agent whose turn stopped on its usage limit on "t1", switched to the "Second" subscription on "t2", "Continue where you stopped." typed into it there,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          Interruption(
            cause: InterruptionCause.usageLimit,
            since: machineEpoch,
            lastAt: machineEpoch,
            attempt: 0,
            switchingTo: 'Second',
          ),
        );
        run
          ..ask(const NextTry(restart: true))
          ..ask(const ProcessEnded('t1'));
        run
          ..ask(Launched(run.attempt, 't2'))
          ..ask(const Reported('t2', AgentState.idle));
        run
          ..ask(Sending('t2', ask: run.lastAsk, form: 'the note'))
          ..ask(LaneAnswered('t2', ask: run.lastAsk));
      });

      test(
        'when it hasn\'t worked there yet, '
        'then its limit stands.',
        () {
          expect(run.record.openInterruption, isNotNull);
        },
      );

      test(
        'when it works there, and rests, its transcript telling nothing, '
        'then its limit is closed.',
        () {
          run
            ..ask(const Reported('t2', AgentState.working))
            ..pass(second)
            ..ask(const Reported('t2', AgentState.idle));

          expect(run.record.openInterruption, isNull);
        },
      );

      test(
        'when it works there, and rests, its transcript reading that turn begun and not ended yet, '
        'then its limit stands until that end is told.',
        () {
          run
            ..ask(const Reported('t2', AgentState.working))
            ..ask(TurnBegan('t2', at: run.now))
            ..pass(second)
            ..ask(const Reported('t2', AgentState.idle));

          expect(run.record.openInterruption, isNotNull);
        },
      );

      test(
        'when it works there, rests, and works again, its transcript reading its first turn begun and never ended, '
        'then its limit is closed.',
        () {
          run
            ..ask(const Reported('t2', AgentState.working))
            ..ask(TurnBegan('t2', at: run.now))
            ..pass(second)
            ..ask(const Reported('t2', AgentState.idle))
            ..pass(second)
            ..ask(const Reported('t2', AgentState.working));

          expect(run.record.openInterruption, isNull);
        },
      );

      test(
        'when it works there, and that subscription\'s limit stops it too, '
        'then it is Interrupted by that limit.',
        () {
          final secondLimit = Interruption(
            cause: InterruptionCause.usageLimit,
            since: machineEpoch.add(second),
            lastAt: machineEpoch.add(second),
            attempt: 1,
          );
          run
            ..ask(const Reported('t2', AgentState.working))
            ..pass(second)
            ..ask(const Reported('t2', AgentState.error))
            ..ask(TurnFailed('t2', secondLimit));

          expect(
            [run.phase, run.record.openInterruption?.interruption.lastAt],
            [AgentPhase.interrupted, secondLimit.lastAt],
          );
        },
      );
    },
  );

  group(
    'Given an agent whose usage limit holds it for its reset, with no subscription to switch to,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.usageLimit, machineEpoch),
        );
      });

      test(
        'when hc says it works, and rests, with no turn of its transcript ended, '
        'then its limit stands.',
        () {
          run
            ..ask(const Reported('t1', AgentState.working))
            ..ask(const Reported('t1', AgentState.idle));

          expect(run.record.openInterruption, isNotNull);
        },
      );
    },
  );

  group(
    'Given an agent whose turn is open on "t1", its transcript read as far as the line that began it,',
    () {
      const elsewhere = '/scratch/worktree/atlas.jsonl';
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(TurnBegan('t1', at: machineEpoch));
      });

      test(
        'when its transcript moves to another file, '
        'then the line that began its turn stands there, in the one transcript it was on.',
        () {
          final begunIn = run.record.liveTerminal!.begunIn;
          run.ask(
            const TranscriptMoved(
              't1',
              from: AgentRun.transcript,
              to: elsewhere,
            ),
          );

          final terminal = run.record.liveTerminal!;
          expect(
            [
              terminal.transcripts,
              terminal.placeAt(terminal.begunIn)?.path,
              terminal.begunIn?.offset,
            ],
            [
              [elsewhere],
              elsewhere,
              begunIn?.offset,
            ],
          );
        },
      );
    },
  );
}
